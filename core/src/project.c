#include "internal.h"
#include <expat.h>

static int64_t number(Bytes *b, int64_t maxval)
{
    int64_t n = 0;
    for (size_t i = 0; i < b->size && i <= 12; i++)
    {
        unsigned c = b->data[i];
        if (c == '\n' && i)
        {
            b->data += i + 1;
            b->size -= i + 1;
            return n;
        }
        if (c < '0' || c > '9' || (n = n * 10 + c - '0') > maxval)
            break;
    }
    return -1;
}
static bool block(Bytes *b, Bytes *out, int limit)
{
    int64_t len = number(b, limit);
    if (len < 0 || (uint64_t)len >= b->size || b->data[len] != '\n')
        return false;
    *out = (Bytes){b->data, (size_t)len};
    b->data += len + 1;
    b->size -= (size_t)len + 1;
    return true;
}
typedef struct
{
    XML_Parser parser;
    int depth;
} Song;
static void XMLCALL start(void *ctx, const char *name, const char **attrs)
{
    Song *s = ctx;
    (void)attrs;
    if ((!s->depth && _stricmp(name, "song")) || ++s->depth > 64)
        XML_StopParser(s->parser, XML_FALSE);
}
static void XMLCALL end(void *ctx, const char *name)
{
    (void)name;
    ((Song *)ctx)->depth--;
}
static void XMLCALL dtd(void *ctx, const char *a, const char *b, const char *c, int d)
{
    (void)a;
    (void)b;
    (void)c;
    (void)d;
    XML_StopParser(((Song *)ctx)->parser, XML_FALSE);
}
static bool xml(Bytes x)
{
    if (!x.size || x.data[0] != '<')
        return false;
    Song s = {XML_ParserCreate("UTF-8"), 0};
    if (!s.parser)
        return false;
    XML_SetUserData(s.parser, &s);
    XML_SetElementHandler(s.parser, start, end);
    XML_SetStartDoctypeDeclHandler(s.parser, dtd);
    bool ok = XML_Parse(s.parser, ptr(x), (int)x.size, XML_TRUE) == XML_STATUS_OK;
    XML_ParserFree(s.parser);
    return ok;
}
bool validate_project(Album *a)
{
    const char magic[] = "Sophia Studio project 1\n";
    Bytes b = a->project, temp = {0};
    size_t prefix = sizeof magic - 1;
    if (b.size <= prefix || b.size > 33554432 || memcmp(b.data, magic, prefix) || !legal(b) ||
        !MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, ptr(b), (int)b.size, NULL, 0))
        return false;
    b.data += prefix;
    b.size -= prefix;
    int64_t count = number(&b, 1000);
    if (count < 1 || (size_t)count != a->meta.chapter_count || number(&b, count - 1) < 0 || number(&b, 1) < 0 ||
        !block(&b, &temp, 65536) || !block(&b, &temp, 65536) || !block(&b, &temp, 0) || !block(&b, &temp, 0))
        return false;
    int64_t prev = 0;
    for (int64_t i = 0; i < count; i++)
    {
        MkaChapter *ch = &a->chapters[i];
        int64_t from = number(&b, 36001000000), to = number(&b, 36001000000), len = number(&b, 36001000000);
        if (from < 0 || to <= from || len < 0 || llabs(from - prev) > 100000 || llabs(to - from - len) > 100000 ||
            fabs(ch->start - (double)from / 1e6) > .1 || fabs(ch->end - (double)to / 1e6) > .1 ||
            number(&b, 36001000) < 0 || !block(&b, &temp, 65536) || !block(&b, &temp, 4194304) || !xml(temp))
            return false;
        prev = to;
    }
    return !b.size && fabs(a->meta.duration - (double)prev / 1e6) <= .1;
}
