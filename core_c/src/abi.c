#include <mka_player_c.h>
#include "internal.h"
// Protobuf wire codec for proto/mka_player.proto. Child buffers are moved into their parent.
struct MpCore
{
    Pool pool;
    Bytes dir;
    MkaPlayer *player;
    LONG closed;
};
struct MpResult
{
    uint8_t *data;
    size_t n, cap;
    bool failed;
};
typedef struct
{
    unsigned key, wire;
    uint64_t n;
    Bytes b;
} Field;
static bool varint(Bytes *b, uint64_t *n)
{
    *n = 0;
    for (unsigned k = 0; k < 64 && b->size; k += 7)
    {
        unsigned x = *b->data++;
        b->size--;
        if (k == 63 && x > 1)
            return false;
        *n |= (uint64_t)(x & 127) << k;
        if (!(x & 128))
            return true;
    }
    return false;
}
static bool read_field(Bytes *b, Field *f)
{
    uint64_t tag, n = 0;
    if (!varint(b, &tag) || tag < 8 || tag > UINT32_MAX)
        return false;
    *f = (Field){.key = (unsigned)(tag >> 3), .wire = (unsigned)(tag & 7)};
    if (!f->wire)
        return varint(b, &f->n);
    if (f->wire == 1)
        n = 8;
    else if (f->wire == 5)
        n = 4;
    else if (f->wire != 2 || !varint(b, &n))
        return false;
    if (n > b->size)
        return false;
    if (f->wire == 2)
        f->b = (Bytes){b->data, (size_t)n};
    else
        memcpy(&f->n, b->data, (size_t)n);
    b->data += n;
    b->size -= (size_t)n;
    return true;
}
static bool text_field(Field f)
{
    return f.wire == 2 && (!f.b.size || (!memchr(f.b.data, 0, f.b.size) &&
                                         MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, ptr(f.b),
                                                             (int)f.b.size, NULL, 0) > 0));
}
static void put(MpResult *r, const void *p, size_t n)
{
    if (r->failed || !n)
        return;
    if (n > 128 * 1024 * 1024 - r->n)
    {
        r->failed = true;
        return;
    }
    if (r->n + n > r->cap)
    {
        size_t cap = (r->n + n) * 2 + 64;
        void *v = realloc(r->data, cap);
        if (!v)
        {
            r->failed = true;
            return;
        }
        r->data = v;
        r->cap = cap;
    }
    memcpy(r->data + r->n, p, n);
    r->n += n;
}
static void var(MpResult *r, uint64_t v)
{
    do
    {
        uint8_t x = (uint8_t)((v & 127) | (v >= 128 ? 128 : 0));
        put(r, &x, 1);
        v >>= 7;
    } while (v);
}
static void integer(MpResult *r, unsigned key, uint64_t v)
{
    var(r, key * 8);
    var(r, v);
}
static void real(MpResult *r, unsigned key, double v)
{
    var(r, key * 8 + 1);
    put(r, &v, 8);
}
static void bytes(MpResult *r, unsigned key, Bytes b)
{
    var(r, key * 8 + 2);
    var(r, b.size);
    put(r, b.data, b.size);
}
static void child(MpResult *r, unsigned key, MpResult *msg)
{
    if (msg->failed)
        r->failed = true;
    bytes(r, key, (Bytes){msg->data, msg->n});
    free(msg->data);
    *msg = (MpResult){0};
}
static int finish(MpResult **out, MpResult r)
{
    if (r.failed || !(*out = malloc(sizeof r)))
    {
        free(r.data);
        return MP_UNUSABLE;
    }
    **out = r;
    return MP_OK;
}
static void error(MpResult *r, int kind, const char *message)
{
    MpResult sub = {0};
    integer(&sub, 1, (uint64_t)kind);
    bytes(&sub, 2, str(message));
    child(r, 3, &sub);
}
uint32_t mp_abi_version(void)
{
    return 1;
}
int32_t mp_create(const uint8_t *data, size_t n, MpCore **out, MpResult **err)
{
    if (err)
        *err = NULL;
    if (!out)
        return MP_INVALID_ARGUMENT;
    *out = NULL;
    if ((n && !data) || n > 1048576)
        return MP_INVALID_ARGUMENT;
    Bytes b = {data, n}, dir = {0}, ao = {0};
    unsigned interval = 0;
    bool exclusive = false;
    while (b.size)
    {
        Field f;
        if (!read_field(&b, &f) || (f.key <= 3 && !text_field(f)) || ((f.key == 4 || f.key == 5) && f.wire))
            return MP_MALFORMED_REQUEST;
        if (f.key == 1)
            dir = f.b;
        if (f.key == 3)
            ao = f.b;
        if (f.key == 4)
            interval = (unsigned)f.n;
        if (f.key == 5)
            exclusive = f.n != 0;
    }
    MpCore *c = calloc(1, sizeof *c);
    if (!c)
        return MP_CREATE_FAILED;
    c->dir = copy(&c->pool, dir);
    if (create_player(dir, ao, exclusive, interval, &c->player))
    {
        if (err)
        {
            MpResult r = {0};
            Bytes msg;
            mka_last_error(&msg);
            integer(&r, 1, 6);
            bytes(&r, 2, msg);
            finish(err, r);
        }
        mp_destroy(c);
        return MP_CREATE_FAILED;
    }
    *out = c;
    return MP_OK;
}
static void snapshot(MpResult *r, MkaPlayer *p, bool chapters)
{
    const MkaSnapshot *s;
    MkaPlayback v;
    if (mka_snapshot(p, &s, &v))
    {
        r->failed = true;
        return;
    }
    integer(r, 1, v.state);
    integer(r, 2, v.generation);
    integer(r, 3, v.rejection.size ? 6 : 0);
    integer(r, 4, v.engine_error);
    integer(r, 5, v.chapter);
    integer(r, 6, v.chapter_count);
    real(r, 7, v.position);
    real(r, 8, v.duration);
    real(r, 9, v.volume);
    integer(r, 10, v.mute);
    integer(r, 11, v.save_failed);
    integer(r, 12, v.was_finished);
    integer(r, 13, v.file_size);
    bytes(r, 14, v.path);
    bytes(r, 15, v.title);
    bytes(r, 16, v.artist);
    bytes(r, 17, v.date);
    bytes(r, 18, v.genre);
    bytes(r, 19, v.comment);
    bytes(r, 20, v.codec);
    integer(r, 21, v.sample_rate);
    integer(r, 22, v.channels);
    bytes(r, 23, v.last_album);
    if (chapters)
        for (size_t i = 0; i < v.chapter_count; i++)
        {
            MkaChapter ch;
            MpResult sub = {0};
            mka_chapter(s, i, &ch);
            bytes(&sub, 1, ch.title);
            real(&sub, 2, ch.start);
            real(&sub, 3, ch.end);
            child(r, 24, &sub);
        }
    bytes(r, 25, v.album_tag);
    integer(r, 26, v.embedded_lyrics);
    bytes(r, 27, v.lyric);
    integer(r, 28, v.lyric_track);
    bytes(r, 29, v.input_format);
    bytes(r, 30, v.output_format);
    integer(r, 31, v.output_rate);
    bytes(r, 32, v.driver);
    integer(r, 33, v.exclusive);
    mka_snapshot_free(s);
}
static void recent(MpResult *r, Bytes dir, uint64_t limit)
{
    MkaRecent *items;
    size_t n;
    if (recent_list(dir, &items, &n, limit ? min(limit, 1000) : 10))
    {
        r->failed = true;
        return;
    }
    for (size_t i = 0; i < n; i++)
    {
        MkaRecentAlbum v;
        MpResult sub = {0};
        mka_recent_album(items, i, &v);
        bytes(&sub, 1, v.path);
        bytes(&sub, 2, v.title);
        integer(&sub, 3, v.position_ms);
        integer(&sub, 4, v.duration_ms);
        integer(&sub, 5, v.finished);
        integer(&sub, 6, v.played);
        integer(&sub, 7, v.exists);
        child(r, 1, &sub);
    }
    mka_recent_free(items);
}
static bool extras(MpResult *r, Bytes path)
{
    const char *why;
    Album *a = read_album(path, &why);
    if (!a)
        return false;
    MkaSnapshot s = {.s.album = a};
    MkaExtras *e;
    MkaExtraInfo info;
    if (mka_read_extras(&s, &e, &info))
    {
        release(a);
        return false;
    }
    bytes(r, 1, path);
    bytes(r, 2, info.cover);
    if (info.cover.size)
    {
        bytes(r, 3, str("cover.png"));
        bytes(r, 4, str("image/png"));
    }
    for (size_t i = 0; i < info.notes; i++)
    {
        MkaNote note;
        MpResult sub = {0};
        mka_note(e, i, &note);
        bytes(&sub, 1, note.name);
        bytes(&sub, 2, note.text);
        child(r, 5, &sub);
    }
    integer(r, 6, a->files);
    for (size_t i = 0; i < info.cues && !r->failed; i++)
    {
        MkaCue cue;
        MpResult sub = {0};
        mka_cue(e, i, &cue);
        real(&sub, 1, cue.start);
        real(&sub, 2, cue.end);
        bytes(&sub, 3, cue.text);
        for (size_t j = 0; j < cue.spans; j++)
        {
            MkaSpan span;
            MpResult word = {0};
            mka_span(e, i, j, &span);
            bytes(&word, 1, span.text);
            if (span.timed)
                real(&word, 2, span.start);
            child(&sub, 4, &word);
        }
        child(r, 7, &sub);
    }
    bytes(r, 8, info.plain);
    mka_extras_free(e);
    release(a);
    return true;
}
int32_t mp_call(const MpCore *c, const uint8_t *data, size_t n, MpResult **out)
{
    if (!out)
        return MP_INVALID_ARGUMENT;
    *out = NULL;
    if (!c || (!data && n) || n > 1048576)
        return MP_INVALID_ARGUMENT;
    if (InterlockedCompareExchange((LONG *)&c->closed, 0, 0))
        return MP_SHUT_DOWN;
    Bytes b = {data, n}, path = {0};
    uint64_t id = 0, x = 0;
    unsigned cmd = 0;
    while (b.size)
    {
        Field f;
        if (!read_field(&b, &f))
            return MP_MALFORMED_REQUEST;
        if (f.key == 1)
        {
            if (f.wire)
                return MP_MALFORMED_REQUEST;
            id = f.n;
            continue;
        }
        if (f.key > 16)
            continue;
        if (f.wire != 2)
            return MP_MALFORMED_REQUEST;
        cmd = f.key;
        x = 0;
        path = (Bytes){0};
        while (f.b.size)
        {
            Field sub;
            if (!read_field(&f.b, &sub))
                return MP_MALFORMED_REQUEST;
            if (sub.key != 1)
                continue;
            if (cmd == 2 || cmd == 15)
            {
                if (!text_field(sub))
                    return MP_MALFORMED_REQUEST;
                path = sub.b;
            }
            else if (cmd == 6 || cmd == 7 || cmd == 11)
            {
                if (sub.wire != 1)
                    return MP_MALFORMED_REQUEST;
                x = sub.n;
            }
            else if (cmd == 8 || cmd >= 12)
            {
                if (sub.wire)
                    return MP_MALFORMED_REQUEST;
                x = sub.n;
            }
        }
    }
    MpResult r = {0}, msg = {0};
    integer(&r, 1, id);
    if (cmd == 13)
    {
        snapshot(&msg, c->player, x != 0);
        child(&r, 4, &msg);
    }
    else if (cmd == 14)
    {
        recent(&msg, c->dir, x);
        child(&r, 5, &msg);
    }
    else if (cmd == 15)
    {
        if (extras(&msg, path))
            child(&r, 6, &msg);
        else
            error(&r, 4, "Cannot read Sophia album.");
    }
    else if (!cmd)
        error(&r, 7, "Unknown command.");
    else
    {
        double value = (double)(int32_t)x;
        if (cmd == 6 || cmd == 7 || cmd == 11)
            memcpy(&value, &x, 8);
        int action = cmd == 16 ? MKA_EXCLUSIVE : (int)cmd - 3;
        if (submit(c->player, action, value, path, id))
            error(&r, 1, "Invalid command.");
        else
            child(&r, 2, &msg);
    }
    return finish(out, r);
}
int32_t mp_wait_events(const MpCore *c, uint32_t ms, MpResult **out)
{
    if (!c || !out)
        return MP_INVALID_ARGUMENT;
    *out = NULL;
    MpResult r = {0};
    unsigned lost = 0;
    Event e;
    for (unsigned i = 0; i < 256 && next_event(c->player, &e, i ? 0 : ms, &lost); i++)
    {
        MpResult sub = {0};
        integer(&sub, 1, e.type);
        integer(&sub, 2, e.gen);
        integer(&sub, 3, e.request);
        integer(&sub, 4, e.state);
        integer(&sub, 5, e.error);
        integer(&sub, 6, e.engine);
        integer(&sub, 7, e.chapter);
        real(&sub, 8, e.pos);
        real(&sub, 9, e.dur);
        real(&sub, 10, e.volume);
        integer(&sub, 11, e.mute);
        bytes(&sub, 13, str(e.message));
        child(&r, 1, &sub);
    }
    if (!r.n && InterlockedCompareExchange((LONG *)&c->closed, 0, 0) == 2)
        return MP_SHUT_DOWN;
    if (lost)
        integer(&r, 2, lost);
    return finish(out, r);
}
int32_t mp_shutdown(const MpCore *c, int32_t timeout)
{
    if (!c)
        return MP_INVALID_ARGUMENT;
    if (InterlockedCompareExchange((LONG *)&c->closed, 1, 0) == 2)
        return MP_OK;
    if (!stop_player(c->player, timeout < 0 ? INFINITE : (DWORD)timeout))
        return MP_TIMEOUT;
    InterlockedExchange((LONG *)&c->closed, 2);
    return MP_OK;
}
int32_t mp_result_bytes(const MpResult *r, const uint8_t **data, size_t *size)
{
    if (!r || !data || !size)
        return MP_INVALID_ARGUMENT;
    *data = r->data;
    *size = r->n;
    return MP_OK;
}
void mp_result_free(MpResult *r)
{
    if (r)
    {
        free(r->data);
        free(r);
    }
}
void mp_destroy(MpCore *c)
{
    if (c)
    {
        mka_destroy(c->player);
        clear(&c->pool);
        free(c);
    }
}
