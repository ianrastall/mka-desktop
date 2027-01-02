#include "internal.h"
#include <ctype.h>
#include <png.h>
#define MB (1024u * 1024u)
typedef struct
{
    int64_t pos, end;
    uint32_t id;
} Element;
typedef struct
{
    FILE *file;
    Album *a;
    unsigned budget;
    const char *error;
    uint64_t scale;
    double ticks;
    bool audio, cluster, doc;
} Reader;
Album *retain(Album *a)
{
    if (a)
        InterlockedIncrement(&a->refs);
    return a;
}
void release(Album *a)
{
    if (a && !InterlockedDecrement(&a->refs))
    {
        clear(&a->pool);
        free(a);
    }
}
static uint64_t big(const uint8_t *p, size_t n)
{
    uint64_t v = 0;
    for (size_t i = 0; i < n; i++)
        v = v * 256 + p[i];
    return v;
}
static int64_t vint(FILE *f, bool id)
{
    int c = fgetc(f), mask = 128, n = 1;
    if (c <= 0)
        return -1;
    while (!(c & mask))
    {
        mask >>= 1;
        n++;
    }
    if (id && n > 4)
        return -1;
    int64_t v = id ? c : c - mask;
    for (int i = 1; i < n; i++)
    {
        c = fgetc(f);
        if (c < 0)
            return -1;
        v = v * 256 + c;
    }
    return !id && v == ((INT64_C(1) << (7 * n)) - 1) ? -1 : v;
}
// The parent cursor advances past the entire child, including skipped audio packets.
static bool next(Reader *r, Element *parent, Element *e)
{
    if (r->error || parent->pos == parent->end)
        return false;
    if (r->budget && !_fseeki64(r->file, parent->pos, SEEK_SET))
    {
        r->budget--;
        int64_t id = vint(r->file, true), n = vint(r->file, false), pos = _ftelli64(r->file);
        if (id > 0 && n >= 0 && pos >= 0 && n <= parent->end - pos)
        {
            *e = (Element){pos, pos + n, (uint32_t)id};
            parent->pos = pos + n;
            return true;
        }
    }
    r->error = "Damaged Matroska element.";
    return false;
}
static Bytes blob(Reader *r, Element e, size_t limit)
{
    size_t n = (size_t)(e.end - e.pos);
    uint8_t *p = n <= limit ? take(&r->a->pool, n + 1) : NULL;
    if (!p || _fseeki64(r->file, e.pos, SEEK_SET) || fread(p, 1, n, r->file) != n)
    {
        r->error = "Damaged or oversized album metadata.";
        return (Bytes){0};
    }
    return (Bytes){p, n};
}
static Bytes string(Reader *r, Element e)
{
    Bytes b = blob(r, e, 65536);
    // Matroska strings may be padded with zeroes.
    while (b.size && !b.data[b.size - 1])
        b.size--;
    if (!legal(b) || (b.size && !MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, ptr(b), (int)b.size, NULL, 0)))
        r->error = "Invalid UTF-8 album metadata.";
    return b;
}
static uint64_t integer(Reader *r, Element e)
{
    uint8_t bytes[8];
    size_t n = (size_t)(e.end - e.pos);
    if (n > 8 || !n || fread(bytes, 1, n, r->file) != n)
    {
        r->error = "Invalid album number.";
        return 0;
    }
    return big(bytes, n);
}
static double real(Reader *r, Element e)
{
    uint64_t raw = integer(r, e);
    if (e.end - e.pos == 4)
    {
        float f;
        memcpy(&f, &raw, 4);
        return f;
    }
    if (e.end - e.pos == 8)
    {
        double d;
        memcpy(&d, &raw, 8);
        return d;
    }
    return -1;
}
static bool audio(Reader *r, Element track)
{
    Element e, f;
    unsigned fields = 0;
    while (next(r, &track, &e))
    {
        unsigned bit = 0;
        switch (e.id)
        {
        case 0x83:
            if (integer(r, e) != 2)
                return false;
            bit = 1;
            break;
        case 0x86:
            if (strcmp(ptr(string(r, e)), "A_FLAC"))
                return false;
            bit = 2;
            break;
        case 0x63a2:
        {
            Bytes b = blob(r, e, MB);
            if (b.size < 42 || memcmp(b.data, "fLaC", 4) || (b.data[4] & 127) || big(b.data + 5, 3) != 34)
                return false;
            uint64_t v = big(b.data + 18, 8);
            if ((v >> 44) != 96000 || ((v >> 41) & 7) != 1 || ((v >> 36) & 31) != 23)
                return false;
            bit = 4;
            break;
        }
        case 0xe1:
            while (next(r, &e, &f))
            {
                unsigned flag = 0;
                if (f.id == 0x9f)
                {
                    if (integer(r, f) != 2)
                        return false;
                    flag = 8;
                }
                if (f.id == 0xb5)
                {
                    if (real(r, f) != 96000)
                        return false;
                    flag = 16;
                }
                if (f.id == 0x6264)
                {
                    if (integer(r, f) != 24)
                        return false;
                    flag = 32;
                }
                if (f.id == 0x78b5 && real(r, f) != 96000)
                    return false;
                if (fields & flag)
                    return false;
                fields |= flag;
            }
            break;
        default:
            break;
        }
        if (fields & bit)
            return false;
        fields |= bit;
    }
    return fields == 63;
}
static bool cover(Bytes data)
{
    png_image im = {0};
    im.version = PNG_IMAGE_VERSION;
    bool ok = false;
    if (png_image_begin_read_from_memory(&im, data.data, data.size) && im.width == 1000 && im.height == 1000)
    {
        im.format = PNG_FORMAT_RGBA;
        void *pixels = malloc(PNG_IMAGE_SIZE(im));
        ok = pixels && png_image_finish_read(&im, NULL, pixels, 0, NULL) && !im.warning_or_error;
        free(pixels);
    }
    png_image_free(&im);
    return ok;
}
static void attached(Reader *r, Element file)
{
    Album *a = r->a;
    Element e, data = {0};
    Bytes name = {0}, mime = {0};
    while (next(r, &file, &e))
    {
        if (e.id == 0x466e && !name.data)
            name = string(r, e);
        else if (e.id == 0x4660 && !mime.data)
            mime = string(r, e);
        else if (e.id == 0x465c && !data.id)
            data = e;
        else if (e.id == 0x466e || e.id == 0x4660 || e.id == 0x465c)
            r->error = "Duplicate attachment field.";
    }
    if (!name.size || !mime.size || data.end <= data.pos || ++a->files > 128)
    {
        r->error = "Invalid attachment.";
        return;
    }
    a->file[a->files - 1].name = name;
    a->file[a->files - 1].mime = mime;
    a->file[a->files - 1].size = (size_t)(data.end - data.pos);
    if (eq(name, "studio.sofi"))
    {
        if (a->project.data || !eq(mime, "application/octet-stream"))
            r->error = "Invalid Studio project attachment.";
        else
            a->project = blob(r, data, 32 * MB);
    }
    else if (eq(name, "cover.png"))
    {
        if (a->cover.data || !eq(mime, "image/png") || !cover(a->cover = blob(r, data, 16 * MB)))
            r->error = "Cover art must be a valid 1000 x 1000 PNG.";
    }
    else if (eq(name, "cues.json") && eq(mime, "application/json") && !a->cues.data)
        a->cues = blob(r, data, 192 * MB);
    else if (eq(name, "lyrics.lrc") && eq(mime, "text/plain") && !a->lyrics.data)
        a->lyrics = blob(r, data, 16 * MB);
    else if (name.size > 4 && eq((Bytes){name.data + name.size - 4, 4}, ".txt") && eq(mime, "text/plain"))
        a->notes[a->notes_count++] = (MkaNote){name, blob(r, data, 4 * MB)};
    else
        r->error = "Unexpected attachment. Use Sophia Studio to save this album.";
}
static bool vinyl(const char *s)
{
    static const char *const words[] = {"vinyl",       "lp", "needledrop", "needle drop",
                                        "needle-drop", "33", "45",         "78"};
    for (const char *p = s; *p; p++)
    {
        if (p != s && (isalnum((unsigned char)p[-1]) || p[-1] == '_'))
            continue;
        for (size_t i = 0; i < sizeof words / sizeof *words; i++)
        {
            size_t n = strlen(words[i]);
            if (_strnicmp(p, words[i], n))
                continue;
            const char *q = p + n;
            if (i >= 5)
            {
                while (isspace((unsigned char)*q))
                    q++;
                if (_strnicmp(q, "rpm", 3))
                    continue;
                q += 3;
            }
            if (!isalnum((unsigned char)*q) && *q != '_')
                return true;
        }
    }
    return false;
}
static void tag(Reader *r, Element t, int depth)
{
    Element e;
    Bytes k = {0}, v = {0};
    if (depth > 8)
    {
        r->error = "Tags nested too deeply.";
        return;
    }
    while (next(r, &t, &e))
    {
        if (e.id == 0x45a3)
            k = string(r, e);
        if (e.id == 0x4487)
            v = string(r, e);
        if (e.id == 0x67c8)
            tag(r, e, depth + 1);
    }
    MkaPlayback *m = &r->a->meta;
    if (eq(k, "artist") || eq(k, "album_artist"))
        m->artist = v;
    if (eq(k, "date") || eq(k, "date_released"))
        m->date = v;
    if (eq(k, "genre"))
        m->genre = v;
    if (eq(k, "comment"))
        m->comment = v;
    if (eq(k, "album"))
        m->album_tag = v;
    char key[32] = {0};
    size_t j = 0;
    for (size_t i = 0; i < k.size && j < sizeof key - 1; i++)
        if (!strchr(" _-", k.data[i]))
            key[j++] = (char)k.data[i];
    const char *const keys[] = {"source",    "media",        "originalmedia", "sourcemedia", "ripsource",
                                "mediatype", "sourcemedium", "medium",        "tmed"};
    for (size_t i = 0; i < sizeof keys / sizeof *keys; i++)
        if (!_stricmp(key, keys[i]) && vinyl(ptr(v)))
            r->error = "Source tags identify a vinyl transfer.";
}
static void chapter(Reader *r, Element c)
{
    Album *a = r->a;
    Element e, f;
    if (a->meta.chapter_count >= 1000)
    {
        r->error = "Too many chapters.";
        return;
    }
    MkaChapter *ch = &a->chapters[a->meta.chapter_count++];
    ch->start = -1;
    while (next(r, &c, &e))
    {
        if (e.id == 0x91)
            ch->start = (double)integer(r, e) / 1e9;
        if (e.id == 0x92)
            ch->end = (double)integer(r, e) / 1e9;
        if (e.id == 0x80)
            while (next(r, &e, &f))
                if (f.id == 0x85)
                    ch->title = string(r, f);
    }
    if (ch->start < 0 || ch->end <= ch->start)
        r->error = "Missing or invalid chapter times.";
}
static void segment(Reader *r, Element seg)
{
    Element e, f, g;
    Album *a = r->a;
    while (next(r, &seg, &e))
    {
        switch (e.id)
        {
        case 0x1549a966:
            while (next(r, &e, &f))
            {
                if (f.id == 0x7ba9)
                    a->meta.title = string(r, f);
                if (f.id == 0x2ad7b1)
                    r->scale = integer(r, f);
                if (f.id == 0x4489)
                    r->ticks = real(r, f);
            }
            break;
        case 0x1654ae6b:
            while (next(r, &e, &f))
                if (f.id == 0xae)
                {
                    if (r->audio || !audio(r, f))
                        r->error = "Sophia requires one stereo FLAC stream at 24-bit, 96 kHz.";
                    r->audio = true;
                }
            break;
        case 0x1043a770:
            while (next(r, &e, &f))
                if (f.id == 0x45b9)
                    while (next(r, &f, &g))
                        if (g.id == 0xb6)
                            chapter(r, g);
            break;
        case 0x1254c367:
            while (next(r, &e, &f))
                if (f.id == 0x7373)
                    tag(r, f, 0);
            break;
        case 0x1941a469:
            while (next(r, &e, &f))
                if (f.id == 0x61a7)
                    attached(r, f);
            break;
        case 0x1f43b675:
            if (!r->cluster)
                while (next(r, &e, &f))
                    if ((f.id == 0xa3 || f.id == 0xa0) && f.end - f.pos > 8)
                    {
                        r->cluster = true;
                        break;
                    }
            break;
        default:
            break;
        }
    }
}
Album *read_album(Bytes path, const char **error)
{
    *error = "Choose a Sophia .sofi album.";
    if (path.size <= 5 || path.size > 131072 || !path.data || _strnicmp(ptr(path) + path.size - 5, ".sofi", 5))
        return NULL;
    Album *a = calloc(1, sizeof *a);
    if (!a)
        return NULL;
    a->refs = 1;
    a->meta.path = copy(&a->pool, path);
    Reader r = {.a = a, .budget = 1000000, .scale = 1000000};
    wchar_t *w = wide(&a->pool, path);
    if (!w || !a->meta.path.data || _wfopen_s(&r.file, w, L"rb"))
    {
        *error = "This album is unavailable.";
        release(a);
        return NULL;
    }
    a->size = _fseeki64(r.file, 0, SEEK_END) ? 0 : _ftelli64(r.file);
    rewind(r.file);
    char magic[25] = {0};
    Element root = {0, a->size, 0}, h, e;
    if (fread(magic, 1, 24, r.file) == 24 && !memcmp(magic, "Sophia Studio project 1\n", 24))
        r.error = "This project has no audio. Add tracks in Sophia Studio.";
    else if (next(&r, &root, &h) && h.id == 0x1a45dfa3)
    {
        while (next(&r, &h, &e))
            if (e.id == 0x4282)
                r.doc = eq(string(&r, e), "matroska");
        if (next(&r, &root, &e) && e.id == 0x18538067 && root.pos == root.end)
            segment(&r, e);
    }
    fclose(r.file);
    a->meta.duration = r.ticks * (double)r.scale / 1e9;
    if (!r.error && (!r.doc || !r.audio || !r.cluster || !(a->meta.duration > 0 && a->meta.duration <= 36001)))
        r.error = "Expected a Matroska album with stereo 24-bit, 96 kHz FLAC audio.";
    if (!r.error && !validate_project(a))
        r.error = "A valid embedded studio.sofi project matching the album chapters is required.";
    if (r.error)
    {
        *error = r.error;
        release(a);
        return NULL;
    }
    a->meta.channels = 2;
    a->meta.sample_rate = 96000;
    a->meta.codec = str("flac");
    a->meta.file_size = a->size;
    *error = NULL;
    return a;
}
