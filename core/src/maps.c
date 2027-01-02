#include "internal.h"
#include <yyjson.h>
#include <ctype.h>
typedef yyjson_val Val;
#define get yyjson_obj_get
#define at yyjson_arr_get
struct MkaMaps
{
    Pool pool;
    size_t count;
    MkaMap list[1000];
};
static double num(Val *v)
{
    return yyjson_is_num(v) ? yyjson_get_num(v) : NAN;
}
static bool range(Val *v, double a, double b)
{
    double n = num(v);
    return n >= a && n <= b;
}
static bool word(Val *v, size_t maxlen)
{
    return yyjson_is_str(v) && yyjson_get_len(v) <= maxlen;
}
static bool sane(Val *v, int depth)
{
    if (depth > 12)
        return false;
    size_t i, n;
    Val *k, *item;
    if (yyjson_is_arr(v))
    {
        if (yyjson_arr_size(v) > 200000)
            return false;
        yyjson_arr_foreach(v, i, n, item) if (!sane(item, depth + 1)) return false;
    }
    else if (yyjson_is_obj(v))
    {
        if (yyjson_obj_size(v) > 512)
            return false;
        yyjson_obj_foreach(v, i, n, k, item) if (!word(k, 64) || !sane(item, depth + 1)) return false;
    }
    else if (yyjson_is_str(v))
        return word(v, 24 * 1024 * 1024);
    else if (yyjson_is_num(v))
        return range(v, -1e8, 1e8);
    return true;
}
static bool rows(Val *v, int rate, int lanes, int width)
{
    if (!v)
        return true;
    if (num(get(v, rate == 8 ? "per_beat" : "rate")) != rate)
        return false;
    if (lanes && num(get(v, rate == 8 ? "wide" : "lanes")) != lanes)
        return false;
    Val *data = get(v, "rows");
    if (!yyjson_is_str(data))
        return false;
    const char *s = yyjson_get_str(data);
    size_t n = yyjson_get_len(data), end = n;
    if (n % 4)
        return false;
    while (end && n - end < 2 && s[end - 1] == '=')
        end--;
    for (size_t i = 0; i < end; i++)
        if (!isalnum((unsigned char)s[i]) && s[i] != '+' && s[i] != '/')
            return false;
    return (n / 4 * 3 - (n - end)) % (size_t)width == 0;
}
static bool color(Val *v)
{
    return yyjson_arr_size(v) == 3 && range(at(v, 0), 0, 1) && range(at(v, 1), 0, 1) && range(at(v, 2), 0, 1);
}
static bool design(Val *map, double len)
{
    Val *city = get(map, "city"), *show = get(map, "show"), *v, *item;
    if ((city && !yyjson_is_obj(city)) || (show && !yyjson_is_obj(show)))
        return false;
    Val *looks = get(city, "looks");
    size_t i, n, j, m;
    if (yyjson_arr_size(looks) > 4)
        return false;
    const char *const options[] = {"depth", "turn", "low"};
    for (i = 0; i < 3; i++)
        if (get(city, options[i]) && !range(get(city, options[i]), .1, 4))
            return false;
    const char *const groups[] = {"looks", "when", "tints", "speed", "floods", "spin", "calm"};
    for (int g = 0; g < 7; g++)
    {
        Val *list = get(city, groups[g]);
        if (!list)
            continue;
        if (!yyjson_is_arr(list))
            return false;
        double prev = -2;
        yyjson_arr_foreach(list, i, n, v)
        {
            if (g == 0)
            {
                Val *tones = get(v, "tones");
                if (yyjson_arr_size(tones) != 10)
                    return false;
                yyjson_arr_foreach(tones, j, m, item) if (!color(item)) return false;
            }
            else if (g == 2)
            {
                if (!color(v))
                    return false;
            }
            else if (g == 4)
            {
                if (!yyjson_is_uint(v) || num(v) >= 10)
                    return false;
            }
            else
            {
                if (!range(at(v, 0), -1, len + 1))
                    return false;
                double time = num(at(v, 0));
                if (g == 1 || g == 3)
                {
                    if (time <= prev)
                        return false;
                    prev = time;
                    if (g == 1 &&
                        (!yyjson_is_uint(at(v, 1)) || yyjson_get_uint(at(v, 1)) >= yyjson_arr_size(looks)))
                        return false;
                    if (g == 3 && !range(at(v, 1), 1, 4))
                        return false;
                }
                else if (!range(at(v, 1), time, len + 1) || !range(at(v, 2), 0, g == 5 ? 45 : 1))
                    return false;
            }
        }
    }
    Val *words = get(show, "words"), *fade = get(show, "fade");
    if (fade && (!range(at(fade, 0), 0, 600) || !range(at(fade, 1), 0, 600)))
        return false;
    if (words && !yyjson_is_arr(words))
        return false;
    yyjson_arr_foreach(words, i, n, v)
    {
        if (!word(get(v, "text"), 1000) || !range(get(v, "from"), -1, len + 1) ||
            !range(get(v, "to"), num(get(v, "from")), len + 1))
            return false;
    }
    const char *const palette[] = {"line", "bass", "kick", "snare", "hat", "high"};
    yyjson_arr_foreach(get(map, "looks"), i, n, v) for (j = 0; j < 6;
                                                        j++) if (!color(get(v, palette[j]))) return false;
    return true;
}

static bool valid(Val *map, double length)
{
    if (!yyjson_is_obj(map) || !sane(map, 0) || !design(map, length))
        return false;
    Val *title = get(map, "title"), *canvas = get(map, "canvas");
    if ((title && !word(title, 4096)) || (canvas && !word(canvas, 64)))
        return false;
    const char *const names[] = {"measures", "beats", "sections", "drums", "notes",
                                 "voice",    "big",   "route",    "looks"};
    for (size_t j = 0; j < sizeof names / sizeof *names; j++)
    {
        Val *values = get(map, names[j]), *v;
        if (!values)
            continue;
        if (!yyjson_is_arr(values))
            return false;
        double last = -INFINITY;
        size_t i, n;
        yyjson_arr_foreach(values, i, n, v)
        {
            if (j < 2)
            {
                if (!yyjson_is_num(v) || (j == 1 && num(v) <= last))
                    return false;
                last = num(v);
            }
            else if (j == 2)
            {
                if (!range(get(v, "start"), -1, length + 1) || !range(get(v, "end"), -1, length + 1) ||
                    num(get(v, "end")) <= num(get(v, "start")) || !range(get(v, "intensity"), 0, 1))
                    return false;
            }
            else if (j <= 6)
            {
                if (!yyjson_is_num(at(v, 0)))
                    return false;
                if (j == 3 && (!word(at(v, 1), 64) || !range(at(v, 2), 0, 1)))
                    return false;
                if (j == 4 && (!range(at(v, 1), 0, 36000) || !range(at(v, 2), -10000, 10000) ||
                               !range(at(v, 3), 0, 1) || !word(at(v, 4), 64)))
                    return false;
                if (j == 5 && (!range(at(v, 0), -1, length + 1) || !range(at(v, 1), num(at(v, 0)), length + 1)))
                    return false;
                if (j == 6 && !range(at(v, 1), 0, 1))
                    return false;
            }
            else if (j == 7)
            {
                if (!range(get(v, "at"), -1, length + 1) ||
                    (!word(get(v, "body"), 64) && !yyjson_is_true(get(v, "float")) &&
                     !yyjson_is_true(get(v, "sun"))))
                    return false;
                if (get(v, "to") && !range(get(v, "to"), num(get(v, "at")), length + 1))
                    return false;
            }
            else if (!yyjson_is_obj(v))
                return false;
        }
    }
    return rows(get(map, "sound"), 60, 16, 16) && rows(get(map, "bass"), 100, 0, 2) &&
           rows(get(map, "rise"), 8, 64, 64) && rows(get(map, "bars"), 30, 96, 96);
}
typedef struct
{
    double t;
    size_t index;
    Val *v;
} Point;
static int order(const void *a, const void *b)
{
    const Point *x = a, *y = b;
    return x->t == y->t ? (x->index > y->index) - (x->index < y->index) : (x->t > y->t ? 1 : -1);
}
static double clamp(double x, double len)
{
    return fmax(0, fmin(x, len));
}
static bool normalize(yyjson_mut_doc *doc, yyjson_mut_val *dest, Val *map, double len)
{
    const char *const keys[] = {"measures", "beats", "sections", "drums", "notes", "big", "voice"};
    Val *looks = get(map, "looks");
    size_t count = yyjson_arr_size(looks);
    if (count && count != yyjson_arr_size(get(map, "sections")))
        return false;
    for (int k = 0; k < 7; k++)
    {
        Val *src = get(map, keys[k]), *v;
        size_t i, n = yyjson_arr_size(src);
        if (!n)
            continue;
        Point *points = calloc(n, sizeof *points);
        if (!points)
            return false;
        yyjson_arr_foreach(src, i, n, v)
        {
            double t = k < 2 ? num(v) : k == 2 ? num(get(v, "start")) : num(at(v, 0));
            points[i] = (Point){t, i, v};
        }
        if (k <= 2)
            qsort(points, n, sizeof *points, order);
        yyjson_mut_val *array = yyjson_mut_arr(doc), *colors = yyjson_mut_arr(doc);
        bool ok = yyjson_mut_obj_put(dest, yyjson_mut_str(doc, keys[k]), array);
        if (k == 2 && count)
            ok = ok && yyjson_mut_obj_put(dest, yyjson_mut_str(doc, "looks"), colors);
        double last = -1;
        for (i = 0; ok && i < n; i++)
        {
            Point item = points[i];
            double t = clamp(item.t, len);
            if (k < 2)
            {
                if (item.t < -.05 || item.t > len || t - last < .05)
                    continue;
                ok = yyjson_mut_arr_add_real(doc, array, t);
                last = t;
                continue;
            }
            if (k > 2 && (item.t < -1 || item.t > len + 1))
                continue;
            yyjson_mut_val *row = yyjson_val_mut_copy(doc, item.v);
            if (k == 2)
            {
                double end = clamp(num(get(item.v, "end")), len);
                t = fmax(t, last);
                if (end - t < .2)
                    continue;
                ok = yyjson_mut_set_real(yyjson_mut_obj_get(row, "start"), t) &&
                     yyjson_mut_set_real(yyjson_mut_obj_get(row, "end"), end);
                if (count)
                    ok = ok && yyjson_mut_arr_add_val(colors, yyjson_val_mut_copy(doc, at(looks, item.index)));
                last = end;
            }
            else
            {
                ok = yyjson_mut_set_real(yyjson_mut_arr_get(row, 0), t);
                if (k == 6)
                    ok = ok && yyjson_mut_set_real(yyjson_mut_arr_get(row, 1), clamp(num(at(item.v, 1)), len));
            }
            ok = ok && yyjson_mut_arr_add_val(array, row);
        }
        free(points);
        if (!ok)
            return false;
    }
    return true;
}
static char *checked_json(Val *map, double len, size_t *n)
{
    yyjson_mut_doc *doc = yyjson_mut_doc_new(NULL);
    if (!doc)
        return NULL;
    yyjson_mut_val *out = yyjson_mut_obj(doc);
    const char *const keys[] = {"title", "length", "canvas", "route", "sound", "bass",
                                "rise",  "looks",  "show",   "bars",  "city"};
    bool ok = true;
    for (size_t i = 0; i < sizeof keys / sizeof *keys && ok; i++)
    {
        Val *v = get(map, keys[i]);
        if (v)
            ok = yyjson_mut_obj_add_val(doc, out, keys[i], yyjson_val_mut_copy(doc, v));
    }
    yyjson_mut_val *city = yyjson_mut_obj_get(out, "city");
    const char *const lists[] = {"looks", "tints", "floods", "when", "calm", "speed", "spin"};
    for (size_t j = 0; city && j < sizeof lists / sizeof *lists; j++)
        if (!yyjson_mut_arr_size(yyjson_mut_obj_get(city, lists[j])))
            yyjson_mut_obj_remove_key(city, lists[j]);
    char *json = ok && normalize(doc, out, map, len) ? yyjson_mut_val_write(out, 0, n) : NULL;
    yyjson_mut_doc_free(doc);
    return json;
}

static bool write_map(MkaMaps *m, Val *map, Bytes dir, double start, double len)
{
    if (len < 5)
        return true;
    char tail[32];
    sprintf_s(tail, sizeof tail, "\\%zu", m->count);
    Bytes folder = join(&m->pool, dir, tail);
    if (!folder.data || !mkdirs(folder))
        return false;
    wchar_t *path = wide(&m->pool, join(&m->pool, folder, "\\map.json"));
    FILE *f = NULL;
    if (!path || _wfopen_s(&f, path, L"wb"))
        return false;
    size_t n = 0;
    char *json = checked_json(map, len, &n);
    bool ok = json && fwrite(json, 1, n, f) == n;
    free(json);
    if (fclose(f) || !ok)
        return false;
    Bytes title = copy(&m->pool, str(yyjson_get_str(get(map, "title"))));
    m->list[m->count++] = (MkaMap){title, folder, start, len};
    return true;
}
static bool parse(MkaMaps *m, Val *root, Bytes dir, double duration)
{
    Val *songs = get(root, "songs");
    size_t n = songs ? yyjson_arr_size(songs) : 1;
    if (!n || n > 1000)
        return false;
    if (songs && (!yyjson_equals_str(get(root, "format"), "mka-cues") ||
                  !(num(get(root, "version")) == 0 || num(get(root, "version")) == 1)))
        return false;
    if (get(root, "duration") && !range(get(root, "duration"), duration - .5, duration + .5))
        return false;
    double previous = -1, until = 0;
    for (size_t i = 0; i < n; i++)
    {
        Val *song = songs ? at(songs, i) : NULL, *map = songs ? get(song, "map") : root;
        double start = get(song, "start") ? num(get(song, "start")) : 0, len = num(get(map, "length"));
        if (!(len > 0 && len <= 36000 && start >= 0 && start > previous && start >= until - 1 &&
              start + len <= duration + .5) ||
            !valid(map, len))
            return false;
        previous = start;
        until = start + len;
        if (!write_map(m, map, dir, start, len))
            return false;
    }
    return m->count > 0;
}
int mka_read_maps(const MkaSnapshot *s, Bytes dir, MkaMaps **out, size_t *count)
{
    if (!s || !s->s.album || !dir.size || !out || !count)
        return fail("Open a Sophia album first.");
    MkaMaps *m = calloc(1, sizeof *m);
    if (!m)
        return 1;
    Pool pool = {0};
    Album *a = s->s.album;
    Bytes stem = a->meta.path;
    stem.size -= 5;
    bool external = exists(join(&pool, stem, ".cues.json"));
    Bytes data = external ? sidecar(&pool, a->meta.path, ".cues.json", 192 * 1024 * 1024) : a->cues;
    bool ok = !external && !data.size;
    if (data.size)
    {
        yyjson_doc *doc = yyjson_read(ptr(data), data.size, YYJSON_READ_ALLOW_BOM);
        ok = doc && parse(m, yyjson_doc_get_root(doc), dir, a->meta.duration);
        yyjson_doc_free(doc);
    }
    clear(&pool);
    if (!ok)
    {
        mka_maps_free(m);
        return fail("Invalid album cue data or unwritable map folder.");
    }
    *out = m;
    *count = m->count;
    return 0;
}
int mka_map(const MkaMaps *m, size_t i, MkaMap *out)
{
    if (!m || !out || i >= m->count)
        return 1;
    *out = m->list[i];
    return 0;
}
int mka_maps_free(MkaMaps *m)
{
    if (m)
    {
        clear(&m->pool);
        free(m);
    }
    return 0;
}
