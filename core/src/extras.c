#include "internal.h"
#include <ctype.h>
typedef struct
{
    MkaCue cue;
    MkaSpan *words;
    size_t order;
} Line;
struct MkaExtras
{
    Pool pool;
    Album *a;
    MkaExtraInfo info;
    Line *lines;
    size_t cap;
};
static const char *stamp(const char *p, double *time)
{
    if ((*p != '[' && *p != '<') || !isdigit((unsigned char)p[1]))
        return NULL;
    char close = *p == '[' ? ']' : '>';
    char *end;
    long m = strtol(p + 1, &end, 10);
    if (m > 600 || *end != ':' || !isdigit((unsigned char)end[1]))
        return NULL;
    long s = strtol(end + 1, &end, 10);
    if (s > 59)
        return NULL;
    double v = m * 60.0 + s;
    if (*end == '.' || *end == ':')
    {
        double step = .1;
        end++;
        while (isdigit((unsigned char)*end))
        {
            v += (*end++ - '0') * step;
            step *= .1;
        }
    }
    if (*end != close)
        return NULL;
    *time = v;
    return end + 1;
}
static int compare(const void *x, const void *y)
{
    const Line *a = x, *b = y;
    if (a->cue.start != b->cue.start)
        return a->cue.start < b->cue.start ? -1 : 1;
    return (a->order > b->order) - (a->order < b->order);
}
static bool add(MkaExtras *e, double time, const char *p)
{
    size_t i = e->info.cues;
    if (i >= 100000)
        return false;
    if (i == e->cap)
    {
        size_t cap = e->cap ? e->cap * 2 : 128;
        Line *v = realloc(e->lines, cap * sizeof *v);
        if (!v)
            return false;
        e->lines = v;
        e->cap = cap;
    }
    Line *l = e->lines + i;
    *l = (Line){.order = i};
    l->cue.start = time;
    size_t n = strlen(p), count = 1;
    if (n > 65536)
        return false;
    for (size_t j = 0; j < n; j++)
        if (p[j] == '<')
            count++;
    char *text = take(&e->pool, n + 1);
    if (!text)
        return false;
    if (count == 1)
        memcpy(text, p, n);
    else
    {
        l->words = take(&e->pool, count * sizeof *l->words);
        if (!l->words)
            return false;
        size_t used = 0, from = 0;
        double t = 0;
        bool timed = false;
        for (;;)
        {
            double at = 0;
            const char *q = *p == '<' ? stamp(p, &at) : NULL;
            if (!*p || q)
            {
                if (used > from)
                    l->words[l->cue.spans++] = (MkaSpan){{(uint8_t *)text + from, used - from}, t, timed};
                if (!*p)
                    break;
                p = q;
                from = used;
                timed = true;
                t = fmax(0, at - time);
            }
            else
                text[used++] = *p++;
        }
    }
    l->cue.text = str(text);
    e->info.cues++;
    return true;
}
static bool parse(MkaExtras *e, Bytes b)
{
    if (!b.size)
        return true;
    if (!legal(b) || !MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, ptr(b), (int)b.size, NULL, 0))
        return false;
    if (b.size >= 3 && !memcmp(b.data, "\xef\xbb\xbf", 3))
    {
        b.data += 3;
        b.size -= 3;
    }
    char *s = (char *)copy(&e->pool, b).data, *ctx = NULL;
    if (!s)
        return false;
    double offset = 0;
    for (char *line = strtok_s(s, "\r\n", &ctx); line; line = strtok_s(NULL, "\r\n", &ctx))
    {
        if (!_strnicmp(line, "[offset:", 8))
            offset = strtol(line + 8, NULL, 10) / 1000.0;
        const char *p = line, *q;
        double times[64];
        int num = 0;
        while (num < 64 && *p == '[' && (q = stamp(p, &times[num])) != NULL)
        {
            num++;
            p = q;
        }
        while (*p == ' ' || *p == '\t')
            p++;
        for (int i = 0; i < num; i++)
            if (!add(e, times[i], p))
                return false;
    }
    size_t n = e->info.cues;
    if (!n)
    {
        e->info.plain = b;
        return true;
    }
    qsort(e->lines, n, sizeof(Line), compare);
    double until = e->a->meta.duration;
    for (size_t i = n; i > 0; i--)
    {
        MkaCue *c = &e->lines[i - 1].cue;
        c->start = fmax(0, c->start - offset);
        c->end = fmax(c->start, until);
        until = c->start;
    }
    return true;
}
int mka_read_extras(const MkaSnapshot *s, MkaExtras **out, MkaExtraInfo *info)
{
    if (!s || !s->s.album || !out || !info)
        return 1;
    MkaExtras *e = calloc(1, sizeof *e);
    if (!e)
        return 1;
    Album *a = e->a = retain(s->s.album);
    e->info.cover = a->cover;
    e->info.notes = a->notes_count;
    Bytes b = sidecar(&e->pool, a->meta.path, ".lrc", 16 * 1024 * 1024);
    if (!b.size)
        b = a->lyrics;
    if (!b.size)
        b = sidecar(&e->pool, a->meta.path, ".txt", 4 * 1024 * 1024);
    if (!parse(e, b))
    {
        e->info.cues = 0;
        e->info.plain = (Bytes){0};
    }
    *out = e;
    *info = e->info;
    return 0;
}
int mka_note(const MkaExtras *e, size_t i, MkaNote *out)
{
    if (!e || !out || i >= e->info.notes)
        return 1;
    *out = e->a->notes[i];
    return 0;
}
int mka_cue(const MkaExtras *e, size_t i, MkaCue *out)
{
    if (!e || !out || i >= e->info.cues)
        return 1;
    *out = e->lines[i].cue;
    return 0;
}
int mka_span(const MkaExtras *e, size_t i, size_t j, MkaSpan *out)
{
    if (!e || !out || i >= e->info.cues || j >= e->lines[i].cue.spans)
        return 1;
    *out = e->lines[i].words[j];
    return 0;
}
int mka_extras_free(MkaExtras *e)
{
    if (e)
    {
        free(e->lines);
        release(e->a);
        clear(&e->pool);
        free(e);
    }
    return 0;
}
