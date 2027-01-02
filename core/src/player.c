#include "internal.h"
#include <mpv/client.h>
#include <process.h>
#define QUEUE 256
typedef struct
{
    int action;
    double value;
    Bytes path;
    Pool pool;
    uint64_t id;
} Request;
struct MkaPlayer
{
    SRWLOCK lock;
    CONDITION_VARIABLE wake;
    HANDLE thread;
    bool stop, busy;
    size_t head, count, first, pending;
    unsigned dropped, interval;
    uint64_t rev, last_save;
    Request commands[QUEUE];
    Event events[QUEUE];
    State live, published;
    Store store;
    mpv_handle *mpv;
};
static void publish(MkaPlayer *p, int type, uint64_t request)
{
    State *s = &p->live;
    MkaPlayback *v = &s->v;
    int chapter = -1;
    while ((size_t)(chapter + 1) < v->chapter_count && s->album->chapters[chapter + 1].start <= v->position)
        chapter++;
    bool changed = chapter != v->chapter;
    v->chapter = chapter;
    AcquireSRWLockExclusive(&p->lock);
    Album *old = p->published.album;
    p->published = *s;
    retain(s->album);
    p->rev++;
    for (int i = 0; i < (changed && type != 5 ? 2 : 1); i++)
    {
        int kind = i ? 5 : type;
        if (kind == 4 && p->pending && p->events[(p->first + p->pending - 1) % QUEUE].type == 4)
            p->pending--;
        if (p->pending == QUEUE)
        {
            p->first = (p->first + 1) % QUEUE;
            p->pending--;
            p->dropped++;
        }
        p->events[(p->first + p->pending++) % QUEUE] = (Event){kind,
                                                               i ? 0 : request,
                                                               v->generation,
                                                               v->state,
                                                               kind == 3 ? (v->state == MKA_MISSING ? 3 : 6) : 0,
                                                               v->engine_error,
                                                               chapter,
                                                               v->position,
                                                               v->duration,
                                                               v->volume,
                                                               v->mute != 0,
                                                               kind == 3 ? ptr(v->rejection) : ""};
    }
    WakeAllConditionVariable(&p->wake);
    ReleaseSRWLockExclusive(&p->lock);
    release(old);
}
static void save(MkaPlayer *p)
{
    bool failed = !store_save(&p->store, &p->live);
    p->last_save = GetTickCount64();
    if (failed != p->live.v.save_failed)
    {
        p->live.v.save_failed = failed;
        publish(p, failed ? 7 : 8, 0);
    }
}
static void set_number(mpv_handle *m, const char *key, double n)
{
    char value[64];
    sprintf_s(value, sizeof value, "%.6f", n);
    mpv_set_property_string(m, key, value);
}
static void property(mpv_handle *m, const char *key, char buf[64])
{
    char *s = mpv_get_property_string(m, key);
    if (s)
    {
        strncpy_s(buf, 64, s, _TRUNCATE);
        mpv_free(s);
    }
}
static void formats(MkaPlayer *p)
{
    State *s = &p->live;
    int64_t hz = 0;
    property(p->mpv, "audio-params/format", s->input);
    property(p->mpv, "audio-out-params/format", s->output);
    property(p->mpv, "current-ao", s->driver);
    mpv_get_property(p->mpv, "audio-out-params/samplerate", MPV_FORMAT_INT64, &hz);
    s->v.output_rate = (int32_t)hz;
}
static void reset(MkaPlayer *p, Album *album)
{
    MkaPlayback old = p->live.v;
    Bytes last = old.last_album;
    if (p->live.album && !album)
        last = copy(&p->store.pool, last);
    release(p->live.album);
    p->live = (State){0};
    p->live.album = album;
    MkaPlayback *v = &p->live.v;
    if (album)
        *v = album->meta;
    v->generation = old.generation + 1;
    v->volume = old.volume;
    v->mute = old.mute;
    v->exclusive = old.exclusive;
    v->last_album = album ? v->path : last;
    v->chapter = -1;
}
static void load(MkaPlayer *p, Request req)
{
    const char *error;
    Album *a = read_album(req.path, &error);
    MkaPlayback *v = &p->live.v;
    if (!a)
    {
        if (!p->live.album)
        {
            reset(p, NULL);
            v->state = exists(req.path) ? MKA_FAILED : MKA_MISSING;
            v->path = copy(&p->store.pool, req.path);
        }
        v->engine_error = v->engine_error == -1 ? -2 : -1;
        v->rejection = str(error);
        publish(p, 3, req.id);
        return;
    }
    if (p->live.album)
        save(p);
    reset(p, a);
    resume_album(&p->store, &p->live);
    v->state = MKA_LOADING;
    publish(p, 1, 0);
    mpv_set_property_string(p->mpv, "pause", "yes");
    const char *cmd[] = {"loadfile", ptr(v->path), "replace", NULL};
    bool loaded = false, started = false;
    int rc = mpv_command(p->mpv, cmd);
    uint64_t begin = GetTickCount64();
    while (rc >= 0 && GetTickCount64() - begin < 15000)
    {
        mpv_event *ev = mpv_wait_event(p->mpv, .05);
        if (ev->event_id == MPV_EVENT_START_FILE)
            started = true;
        if (started && ev->event_id == MPV_EVENT_FILE_LOADED)
        {
            loaded = true;
            break;
        }
        if (started && ev->event_id == MPV_EVENT_END_FILE)
        {
            rc = ((mpv_event_end_file *)ev->data)->error;
            break;
        }
        AcquireSRWLockShared(&p->lock);
        bool stop = p->stop;
        ReleaseSRWLockShared(&p->lock);
        if (stop)
            break;
    }
    if (!loaded)
    {
        Bytes path = copy(&p->store.pool, v->path);
        reset(p, NULL);
        v->path = path;
        v->state = MKA_FAILED;
        v->engine_error = rc;
        v->rejection = str("The audio stream could not be decoded.");
        publish(p, 3, req.id);
        return;
    }
    if (v->position > 0)
        set_number(p->mpv, "time-pos", v->position);
    formats(p);
    v->state = MKA_PAUSED;
    save(p);
    publish(p, 2, req.id);
}
static void process(MkaPlayer *p, Request req)
{
    MkaPlayback *v = &p->live.v;
    mpv_handle *m = p->mpv;
    int action = req.action;
    double value = req.value;
    if (action < 0)
    {
        load(p, req);
        return;
    }
    if (action == MKA_CLOSE)
    {
        if (p->live.album)
            save(p);
        const char *stop[] = {"stop", NULL};
        mpv_command(m, stop);
        reset(p, NULL);
        publish(p, 1, 0);
        return;
    }
    if (action >= MKA_VOLUME)
    {
        if (action == MKA_VOLUME)
        {
            v->volume = fmin(100, fmax(0, value));
            set_number(m, "volume", v->volume);
        }
        if (action == MKA_MUTE)
        {
            v->mute = value != 0;
            mpv_set_property_string(m, "mute", v->mute ? "yes" : "no");
        }
        if (action == MKA_EXCLUSIVE)
        {
            v->exclusive = value != 0;
            mpv_set_property_string(m, "audio-exclusive", v->exclusive ? "yes" : "no");
        }
        save(p);
        publish(p, action == MKA_EXCLUSIVE ? 12 : 9, 0);
        return;
    }
    if (!p->live.album)
        return;
    if (action == MKA_PLAY || action == MKA_PAUSE)
    {
        if (action == MKA_PLAY)
        {
            if (v->state == MKA_FINISHED)
            {
                set_number(m, "time-pos", 0);
                v->position = 0;
            }
            v->was_finished = 0;
            p->live.position_changed = true;
            v->state = MKA_PLAYING;
            mpv_set_property_string(m, "pause", "no");
        }
        else if (v->state == MKA_PLAYING)
        {
            mpv_set_property_string(m, "pause", "yes");
            v->state = MKA_PAUSED;
            save(p);
        }
        publish(p, 1, 0);
        return;
    }
    if (action == MKA_SKIP)
        value += v->position;
    if (action >= MKA_TRACK)
    {
        int i = v->chapter;
        if (action == MKA_TRACK)
        {
            if (value < 0 || value >= (double)v->chapter_count || floor(value) != value)
                return;
            i = (int)value;
        }
        else if (action == MKA_NEXT)
            i++;
        else if (i > 0 && v->position - p->live.album->chapters[i].start <= 5)
            i--;
        if (i < 0)
            i = 0;
        if ((size_t)i >= v->chapter_count)
            return;
        value = p->live.album->chapters[i].start;
    }
    p->live.position_changed = true;
    v->position = fmin(v->duration, fmax(0, value));
    v->was_finished = 0;
    if (v->state == MKA_FINISHED)
        v->state = MKA_PAUSED;
    char target[64];
    sprintf_s(target, sizeof target, "%.6f", v->position);
    const char *seek[] = {"seek", target, "absolute+exact", NULL};
    mpv_command(m, seek);
    save(p);
    publish(p, 4, 0);
}
static void tick(MkaPlayer *p)
{
    MkaPlayback *v = &p->live.v;
    mpv_event *ev;
    while ((ev = mpv_wait_event(p->mpv, 0))->event_id != MPV_EVENT_NONE)
    {
        if (ev->event_id == MPV_EVENT_AUDIO_RECONFIG && p->live.album)
        {
            formats(p);
            publish(p, 12, 0);
        }
    }
    if (v->state != MKA_PLAYING)
        return;
    double pos = 0;
    int eof = 0, seeking = 0;
    mpv_get_property(p->mpv, "seeking", MPV_FORMAT_FLAG, &seeking);
    if (seeking)
        return;
    mpv_get_property(p->mpv, "eof-reached", MPV_FORMAT_FLAG, &eof);
    if (eof)
    {
        p->live.position_changed = true;
        v->state = MKA_FINISHED;
        v->position = v->duration;
        v->was_finished = 1;
        mpv_set_property_string(p->mpv, "pause", "yes");
        save(p);
        publish(p, 6, 0);
        return;
    }
    if (!mpv_get_property(p->mpv, "time-pos", MPV_FORMAT_DOUBLE, &pos) && pos >= 0 && pos <= v->duration &&
        pos != v->position)
    {
        v->position = pos;
        p->live.position_changed = true;
        publish(p, 4, 0);
    }
    if (GetTickCount64() - p->last_save >= p->interval)
        save(p);
}
static unsigned __stdcall worker(void *ctx)
{
    MkaPlayer *p = ctx;
    for (;;)
    {
        AcquireSRWLockExclusive(&p->lock);
        if (!p->stop && !p->count)
            SleepConditionVariableSRW(&p->wake, &p->lock, 20, 0);
        if (p->stop && !p->count)
        {
            ReleaseSRWLockExclusive(&p->lock);
            break;
        }
        Request req = {0};
        bool work = p->busy = p->count != 0;
        if (work)
        {
            req = p->commands[p->head];
            p->head = (p->head + 1) % QUEUE;
            p->count--;
        }
        ReleaseSRWLockExclusive(&p->lock);
        if (work)
        {
            process(p, req);
            clear(&req.pool);
        }
        tick(p);
        if (work)
        {
            AcquireSRWLockExclusive(&p->lock);
            p->busy = false;
            WakeAllConditionVariable(&p->wake);
            ReleaseSRWLockExclusive(&p->lock);
        }
    }
    if (p->live.album && p->live.v.state != MKA_LOADING)
        save(p);
    mpv_terminate_destroy(p->mpv);
    p->mpv = NULL;
    return 0;
}
int create_player(Bytes data, Bytes ao, uint8_t exclusive, unsigned interval, MkaPlayer **out)
{
    if (!out)
        return 1;
    *out = NULL;
    MkaPlayer *p = calloc(1, sizeof *p);
    if (!p)
        return fail("Out of memory.");
    p->live.v.volume = 100;
    p->live.v.chapter = -1;
    p->live.v.exclusive = exclusive;
    p->interval = interval ? interval : 5000;
    store_open(&p->store, data, &p->live);
    p->published = p->live;
    p->rev = 1;
    mpv_handle *m = p->mpv = mpv_create();
    if (!m)
        goto failed;
    const char *const opts[][2] = {{"config", "no"},
                                   {"vid", "no"},
                                   {"audio-display", "no"},
                                   {"sid", "no"},
                                   {"idle", "yes"},
                                   {"load-scripts", "no"},
                                   {"ytdl", "no"},
                                   {"keep-open", "yes"},
                                   {"pause", "yes"},
                                   {"terminal", "no"},
                                   {"audio-client-name", "Sophia"},
                                   {"audio-exclusive", exclusive ? "yes" : "no"},
                                   {"mute", p->live.v.mute ? "yes" : "no"}};
    for (size_t i = 0; i < sizeof opts / sizeof *opts; i++)
        mpv_set_option_string(m, opts[i][0], opts[i][1]);
    if (ao.size)
        mpv_set_option_string(m, "ao", ptr(copy(&p->store.pool, ao)));
    if (mpv_initialize(m) < 0)
        goto failed;
    set_number(m, "volume", p->live.v.volume);
    p->thread = (HANDLE)_beginthreadex(NULL, 0, worker, p, 0, NULL);
    if (!p->thread)
        goto failed;
    *out = p;
    return 0;
failed:
    mka_destroy(p);
    return fail("Could not start Sophia audio.");
}
int mka_create(Bytes d, Bytes ao, uint8_t ex, MkaPlayer **out)
{
    return create_player(d, ao, ex, 0, out);
}
bool stop_player(MkaPlayer *p, DWORD timeout)
{
    AcquireSRWLockExclusive(&p->lock);
    p->stop = true;
    WakeAllConditionVariable(&p->wake);
    ReleaseSRWLockExclusive(&p->lock);
    return WaitForSingleObject(p->thread, timeout) == WAIT_OBJECT_0;
}
int mka_destroy(MkaPlayer *p)
{
    if (!p)
        return 0;
    if (p->thread)
    {
        stop_player(p, INFINITE);
        CloseHandle(p->thread);
    }
    if (p->mpv)
        mpv_terminate_destroy(p->mpv);
    release(p->live.album);
    release(p->published.album);
    store_close(&p->store);
    free(p);
    return 0;
}
int submit(const MkaPlayer *player, int action, double value, Bytes path, uint64_t id)
{
    MkaPlayer *p = (MkaPlayer *)player;
    if (!p || !isfinite(value) || action < -1 || action > MKA_EXCLUSIVE)
        return fail("Invalid command.");
    Request r = {.action = action, .value = value, .id = id};
    if (action < 0)
    {
        if (!path.data || path.size <= 5 || path.size > 131072 || memchr(path.data, 0, path.size) ||
            _strnicmp(ptr(path) + path.size - 5, ".sofi", 5))
            return fail("Choose a .sofi file.");
        r.path = copy(&r.pool, path);
        if (!r.path.data)
            return 1;
    }
    AcquireSRWLockExclusive(&p->lock);
    bool ok = !p->stop && p->count < QUEUE;
    if (ok)
    {
        p->commands[(p->head + p->count++) % QUEUE] = r;
        WakeAllConditionVariable(&p->wake);
    }
    ReleaseSRWLockExclusive(&p->lock);
    if (!ok)
    {
        clear(&r.pool);
        return fail("The playback queue is full.");
    }
    return 0;
}
int mka_open(const MkaPlayer *p, Bytes path)
{
    return submit(p, -1, 0, path, 0);
}
int mka_action(const MkaPlayer *p, int action, double v)
{
    return action < 0 ? 1 : submit(p, action, v, (Bytes){0}, 0);
}
bool settle(const MkaPlayer *player, DWORD ms)
{
    MkaPlayer *p = (MkaPlayer *)player;
    uint64_t start = GetTickCount64();
    AcquireSRWLockExclusive(&p->lock);
    while (p->busy || p->count)
    {
        uint64_t elapsed = GetTickCount64() - start;
        if (elapsed >= ms || !SleepConditionVariableSRW(&p->wake, &p->lock, ms - (DWORD)elapsed, 0))
            break;
    }
    bool ok = !p->busy && !p->count;
    ReleaseSRWLockExclusive(&p->lock);
    return ok;
}
bool next_event(const MkaPlayer *player, Event *e, DWORD ms, unsigned *lost)
{
    MkaPlayer *p = (MkaPlayer *)player;
    AcquireSRWLockExclusive(&p->lock);
    uint64_t start = GetTickCount64();
    while (!p->pending && !p->stop)
    {
        uint64_t elapsed = GetTickCount64() - start;
        if (elapsed >= ms || !SleepConditionVariableSRW(&p->wake, &p->lock, ms - (DWORD)elapsed, 0))
            break;
    }
    bool ok = p->pending != 0;
    if (ok)
    {
        *e = p->events[p->first];
        p->first = (p->first + 1) % QUEUE;
        p->pending--;
        *lost += p->dropped;
        p->dropped = 0;
    }
    ReleaseSRWLockExclusive(&p->lock);
    return ok;
}
int mka_revision(const MkaPlayer *p, uint64_t *out)
{
    if (!p || !out)
        return 1;
    AcquireSRWLockShared((SRWLOCK *)&p->lock);
    *out = p->rev;
    ReleaseSRWLockShared((SRWLOCK *)&p->lock);
    return 0;
}
int mka_notice(const MkaPlayer *p, uint8_t *buf, size_t cap, size_t *size)
{
    if (!p || !size)
        return 1;
    Bytes b = str(p->store.notice);
    *size = b.size;
    if (buf && b.size)
    {
        if (cap < b.size)
            return 1;
        memcpy(buf, b.data, b.size);
    }
    return 0;
}
int mka_snapshot(const MkaPlayer *p, const MkaSnapshot **out, MkaPlayback *view)
{
    if (!p || !out || !view)
        return 1;
    MkaSnapshot *snap = calloc(1, sizeof *snap);
    if (!snap)
        return 1;
    AcquireSRWLockShared((SRWLOCK *)&p->lock);
    snap->s = p->published;
    retain(snap->s.album);
    MkaPlayback *v = &snap->s.v;
    v->last_album = copy(&snap->pool, v->last_album);
    if (!snap->s.album)
        v->path = copy(&snap->pool, v->path);
    ReleaseSRWLockShared((SRWLOCK *)&p->lock);
    v->input_format = str(snap->s.input);
    v->output_format = str(snap->s.output);
    v->driver = str(snap->s.driver);
    *out = snap;
    *view = *v;
    return 0;
}
int mka_snapshot_free(const MkaSnapshot *s)
{
    if (s)
    {
        release(s->s.album);
        clear((Pool *)&s->pool);
        free((void *)s);
    }
    return 0;
}
int mka_chapter(const MkaSnapshot *s, size_t i, MkaChapter *out)
{
    if (!s || !out || i >= s->s.v.chapter_count)
        return 1;
    *out = s->s.album->chapters[i];
    return 0;
}
int mka_clock(const MkaPlayer *p, MkaClock *out)
{
    if (!p || !out)
        return 1;
    AcquireSRWLockShared((SRWLOCK *)&p->lock);
    *out = (MkaClock){p->published.v.position, p->published.v.state == MKA_PLAYING};
    ReleaseSRWLockShared((SRWLOCK *)&p->lock);
    return 0;
}
