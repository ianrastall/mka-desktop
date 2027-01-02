#include "internal.h"
#include <process.h>
static SRWLOCK output = SRWLOCK_INIT;
static LONG quitting;
static uint64_t start;
static const char *const states[] = {"idle", "loading", "paused", "playing", "finished", "missing", "failed"};
static const char *const names[] = {"",        "state",    "album_loaded", "load_failed",    "position",
                                    "chapter", "finished", "save_failed",  "save_recovered", "volume",
                                    "log",     "lyric",    "audio_output"};
static void quote(Bytes b)
{
    putchar('"');
    for (size_t i = 0; i < b.size; i++)
    {
        uint8_t c = b.data[i];
        if (c == '"' || c == '\\')
            putchar('\\');
        if (c < 32)
            printf("\\u%04x", (unsigned)c);
        else
            putchar(c);
    }
    putchar('"');
}
static void field(const char *name, Bytes v)
{
    printf(",\"%s\":", name);
    quote(v);
}
static void begin(const char *name)
{
    AcquireSRWLockExclusive(&output);
    printf("{\"t\":%llu,\"ev\":\"%s\"", GetTickCount64() - start, name);
}
static void end(void)
{
    puts("}");
    fflush(stdout);
    ReleaseSRWLockExclusive(&output);
}
static void reply(const char *cmd, int status)
{
    begin("reply");
    field("command", str(cmd));
    printf(",\"status\":%d", status);
    end();
}
static void state(uint64_t gen, int mode, double pos, double dur, int ch, int error, int engine, double volume,
                  int mute)
{
    printf(",\"gen\":%llu,\"state\":\"%s\",\"pos\":%.6f,\"dur\":%.6f,\"chapter\":%d,\"error\":%d,\"engine_error\":"
           "%d,\"volume\":%.2f,\"mute\":%d",
           gen, states[mode], pos, dur, ch, error, engine, volume, mute);
}
static unsigned __stdcall events(void *ctx)
{
    Event e = {0};
    unsigned lost = 0;
    while (next_event(ctx, &e, 25, &lost) || !InterlockedCompareExchange(&quitting, 0, 0))
    {
        if (!e.type)
            continue;
        begin(names[e.type]);
        state(e.gen, e.state, e.pos, e.dur, e.chapter, e.error, e.engine, e.volume, e.mute);
        printf(",\"request\":%llu", e.request);
        if (*e.message)
            field("message", str(e.message));
        end();
        e.type = 0;
    }
    return 0;
}
static void display(MkaPlayer *p, const char *cmd, Bytes arg)
{
    const MkaSnapshot *s;
    MkaPlayback v;
    MkaChapter ch = {0};
    if (mka_snapshot(p, &s, &v))
    {
        reply(cmd, -2);
        return;
    }
    if (!strcmp(cmd, "status"))
    {
        begin(cmd);
        state(v.generation, v.state, v.position, v.duration, v.chapter, v.rejection.size ? 6 : 0, v.engine_error,
              v.volume, v.mute);
        if (v.chapter >= 0)
            mka_chapter(s, (size_t)v.chapter, &ch);
        printf(",\"chapter_count\":%zu,\"chapter_start\":%.6f,\"save_failed\":%d,\"was_finished\":%d,\"file_"
               "size\":%lld,\"sample_rate\":%d,\"channels\":%d,\"audio_output_rate\":%d,\"audio_exclusive\":%d,"
               "\"has_lyrics\":%d",
               v.chapter_count, ch.start, v.save_failed, v.was_finished, v.file_size, v.sample_rate, v.channels,
               v.output_rate, v.exclusive, v.embedded_lyrics);
        field("chapter_title", ch.title);
        field("path", v.path);
        field("title", v.title);
        field("artist", v.artist);
        field("date", v.date);
        field("genre", v.genre);
        field("comment", v.comment);
        field("codec", v.codec);
        field("album_tag", v.album_tag);
        field("lyric", v.lyric);
        field("message", v.rejection);
        field("audio_input_format", v.input_format);
        field("audio_output_format", v.output_format);
        field("audio_driver", v.driver);
        end();
    }
    else if (!strcmp(cmd, "chapters"))
    {
        begin(cmd);
        printf(",\"gen\":%llu,\"list\":[", v.generation);
        for (size_t i = 0; i < v.chapter_count; i++)
        {
            mka_chapter(s, i, &ch);
            printf("%s{\"start\":%.6f,\"end\":%.6f", i ? "," : "", ch.start, ch.end);
            field("title", ch.title);
            putchar('}');
        }
        putchar(']');
        end();
    }
    else if (!s->s.album)
        reply(cmd, -2);
    else if (!strcmp(cmd, "maps"))
    {
        MkaMaps *maps = NULL;
        size_t n = 0;
        uint64_t t = GetTickCount64();
        int rc = mka_read_maps(s, arg, &maps, &n);
        begin(cmd);
        if (rc)
        {
            Bytes err;
            mka_last_error(&err);
            field("error", err);
        }
        else
        {
            printf(",\"ms\":%llu,\"list\":[", GetTickCount64() - t);
            for (size_t i = 0; i < n; i++)
            {
                MkaMap m;
                mka_map(maps, i, &m);
                printf("%s{\"start\":%.6f,\"length\":%.6f", i ? "," : "", m.start, m.length);
                field("title", m.title);
                field("folder", m.folder);
                putchar('}');
            }
            putchar(']');
            mka_maps_free(maps);
        }
        end();
    }
    else
    {
        MkaExtras *extra = NULL;
        MkaExtraInfo info = {0};
        mka_read_extras(s, &extra, &info);
        begin(cmd);
        printf(",\"cover_bytes\":%zu,\"notes\":%zu,\"cues\":%zu,\"plain_lyrics_bytes\":%zu", info.cover.size,
               info.notes, info.cues, info.plain.size);
        end();
        mka_extras_free(extra);
    }
    mka_snapshot_free(s);
}
static void attachments(Bytes path)
{
    const char *error;
    Album *a = read_album(path, &error);
    begin("attachments");
    if (!a)
        field("error", str(error));
    else
    {
        printf(",\"list\":[");
        for (size_t i = 0; i < a->files; i++)
        {
            printf("%s{\"name\":", i ? "," : "");
            quote(a->file[i].name);
            field("mime", a->file[i].mime);
            printf(",\"size\":%zu,\"text\":%d,\"cover\":%d}", a->file[i].size, eq(a->file[i].mime, "text/plain"),
                   eq(a->file[i].mime, "image/png"));
        }
        putchar(']');
        release(a);
    }
    end();
}
int wmain(int argc, wchar_t **argv)
{
    Pool pool = {0};
    Bytes dir = {0}, ao = {0};
    unsigned interval = 0;
    start = GetTickCount64();
    if (argc == 2 && !wcscmp(argv[1], L"--version"))
    {
        puts("sophia-cli " SOPHIA_VERSION);
        return 0;
    }
    for (int i = 1; i < argc; i += 2)
    {
        if (i + 1 >= argc)
            return 1;
        Bytes arg = utf8(&pool, argv[i + 1]);
        if (!wcscmp(argv[i], L"--data"))
            dir = arg;
        else if (!wcscmp(argv[i], L"--ao"))
            ao = arg;
        else if (!wcscmp(argv[i], L"--interval"))
            interval = strtoul(ptr(arg), NULL, 10);
        else if (wcscmp(argv[i], L"--engine"))
            return 1;
    }
    MkaPlayer *p = NULL;
    int rc = create_player(dir, ao, 0, interval, &p);
    clear(&pool);
    reply("create", rc);
    if (rc)
        return 1;
    HANDLE thread = (HANDLE)_beginthreadex(NULL, 0, events, p, 0, NULL);
    uint64_t request = 0;
    static const char *const cmds[] = {"close", "play", "pause", "seek", "rel",      "chapter",
                                       "next",  "prev", "vol",   "mute", "exclusive"};
    static char line[131100];
    while (fgets(line, sizeof line, stdin))
    {
        line[strcspn(line, "\r\n")] = 0;
        char *arg = line + strcspn(line, " \t");
        if (*arg)
        {
            *arg++ = 0;
            arg += strspn(arg, " \t");
        }
        if (!strcmp(line, "quit"))
            break;
        if (!strcmp(line, "settle"))
        {
            reply(line, settle(p, 30000) ? 0 : -2);
            continue;
        }
        if (!strcmp(line, "status") || !strcmp(line, "chapters") || !strcmp(line, "maps") ||
            !strcmp(line, "extras"))
        {
            display(p, line, str(arg));
            continue;
        }
        if (!strcmp(line, "attachments"))
        {
            attachments(str(arg));
            continue;
        }
        if (!strcmp(line, "clock"))
        {
            MkaClock c;
            mka_clock(p, &c);
            begin(line);
            printf(",\"pos\":%.6f,\"running\":%s", c.position, c.running ? "true" : "false");
            end();
            continue;
        }
        if (!strcmp(line, "open"))
        {
            reply(line, submit(p, -1, 0, str(arg), ++request) ? -7 : 0);
            continue;
        }
        char *tail;
        double x = strtod(arg, &tail);
        bool ok = tail != arg && !*tail && isfinite(x);
        if (!strcmp(line, "sleep"))
        {
            if (ok && x >= 0 && x <= INT_MAX && floor(x) == x)
                Sleep((DWORD)x);
            else
                reply(line, -1);
            continue;
        }
        int action = 0;
        while (action <= MKA_EXCLUSIVE && strcmp(cmds[action], line))
            action++;
        bool need = action == MKA_SEEK || action == MKA_SKIP || action == MKA_TRACK || action >= MKA_VOLUME;
        bool integer = action == MKA_TRACK || action >= MKA_MUTE;
        if (action > MKA_EXCLUSIVE)
            reply(line, -7);
        else if ((need && !ok) || (integer && (floor(x) != x || fabs(x) > INT_MAX)))
            reply(line, -1);
        else
            reply(line, mka_action(p, action, x) ? -1 : 0);
    }
    settle(p, 30000);
    InterlockedExchange(&quitting, 1);
    if (thread)
    {
        WaitForSingleObject(thread, INFINITE);
        CloseHandle(thread);
    }
    reply("shutdown", mka_destroy(p));
    return 0;
}
