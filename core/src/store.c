#include "internal.h"
#include <sqlite3.h>
#define DATABASE "\\mka-player.db"
static sqlite3_stmt *stmt(sqlite3 *db, const char *sql)
{
    sqlite3_stmt *q = NULL;
    if (db)
        sqlite3_prepare_v2(db, sql, -1, &q, NULL);
    return q;
}
static Bytes col(sqlite3_stmt *q, int i)
{
    return str((const char *)sqlite3_column_text(q, i));
}
static void bind_text(sqlite3_stmt *q, int i, Bytes b)
{
    sqlite3_bind_text(q, i, ptr(b), (int)b.size, SQLITE_TRANSIENT);
}
static bool vacuum(sqlite3 *db, Bytes dest, bool replace)
{
    Pool pool = {0};
    char tail[80];
    sprintf_s(tail, sizeof tail, ".%lu.%lu.tmp", GetCurrentProcessId(), GetCurrentThreadId());
    Bytes tmp = join(&pool, dest, tail);
    wchar_t *src = wide(&pool, tmp), *dst = wide(&pool, dest);
    sqlite3_stmt *q = stmt(db, "VACUUM INTO ?");
    bool ok = false;
    if (q && src && dst && !exists(tmp))
    {
        bind_text(q, 1, tmp);
        ok = sqlite3_step(q) == SQLITE_DONE;
        sqlite3_finalize(q);
        q = NULL;
        ok = ok && MoveFileExW(src, dst, MOVEFILE_WRITE_THROUGH | (replace ? MOVEFILE_REPLACE_EXISTING : 0));
        if (!ok)
            DeleteFileW(src);
    }
    sqlite3_finalize(q);
    clear(&pool);
    return ok;
}
int mka_migrate_store(Bytes from, Bytes to)
{
    Pool p = {0};
    sqlite3 *db = NULL;
    Bytes a = join(&p, from, DATABASE), b = join(&p, to, DATABASE);
    bool ok = true;
    if (from.size && to.size && exists(a) && !exists(b))
        ok = mkdirs(to) && sqlite3_open_v2(ptr(a), &db, SQLITE_OPEN_READONLY, NULL) == SQLITE_OK &&
             vacuum(db, b, false);
    sqlite3_close(db);
    clear(&p);
    return ok ? 0 : fail("Could not migrate playback history.");
}
static const char schema[] =
    "PRAGMA journal_mode=WAL;PRAGMA synchronous=FULL;"
    "BEGIN IMMEDIATE;"
    "CREATE TABLE IF NOT EXISTS album(id INTEGER PRIMARY KEY,path TEXT NOT NULL UNIQUE COLLATE NOCASE,"
    "file_size INTEGER NOT NULL DEFAULT 0,duration_ms INTEGER NOT NULL DEFAULT 0,position_ms INTEGER NOT NULL "
    "DEFAULT 0,"
    "finished INTEGER NOT NULL DEFAULT 0,last_played_utc INTEGER,missing_since_utc INTEGER,save_seq INTEGER NOT "
    "NULL DEFAULT 0,title TEXT NOT NULL DEFAULT '');"
    "CREATE TABLE IF NOT EXISTS setting(key TEXT PRIMARY KEY,value TEXT NOT NULL);"
    "PRAGMA user_version=1;COMMIT;";
void store_open(Store *s, Bytes dir, State *state)
{
    s->notice = "Playback history is unavailable. Positions will not be saved.";
    if (!dir.size)
        dir = default_data(&s->pool);
    if (!dir.size)
        return;
    if (!eq(dir, ".") && !mkdirs(dir))
        return;
    s->path = join(&s->pool, dir, DATABASE);
    sqlite3 *db = NULL;
    bool known = exists(s->path);
    if (!s->path.data || sqlite3_open(ptr(s->path), &db) != SQLITE_OK)
    {
        sqlite3_close(db);
        return;
    }
    sqlite3_busy_timeout(db, 1000);
    sqlite3_stmt *q = stmt(db, "PRAGMA user_version");
    int v = q && sqlite3_step(q) == SQLITE_ROW ? sqlite3_column_int(q, 0) : -1;
    sqlite3_finalize(q);
    if (v != 0 && v != 1)
    {
        s->notice = v > 1 ? "Playback history belongs to a newer Sophia."
                          : "Cannot read history. The original database was preserved.";
        sqlite3_close(db);
        return;
    }
    q = stmt(db, "PRAGMA quick_check");
    bool ok = q && sqlite3_step(q) == SQLITE_ROW && eq(col(q, 0), "ok");
    sqlite3_finalize(q);
    if (!ok || sqlite3_exec(db, schema, NULL, NULL, NULL) != SQLITE_OK)
    {
        sqlite3_close(db);
        return;
    }
    s->db = db;
    s->notice = NULL;
    if (known)
        vacuum(db, join(&s->pool, s->path, ".bak"), true);
    q = stmt(db, "SELECT key,value FROM setting");
    while (q && sqlite3_step(q) == SQLITE_ROW)
    {
        Bytes key = col(q, 0), val = col(q, 1);
        if (eq(key, "volume"))
            state->v.volume = fmin(100, fmax(0, sqlite3_column_double(q, 1)));
        if (eq(key, "mute"))
            state->v.mute = eq(val, "1");
        if (eq(key, "last_album") && val.size > 5 && !_stricmp(ptr(val) + val.size - 5, ".sofi"))
            state->v.last_album = copy(&s->pool, val);
    }
    sqlite3_finalize(q);
}
void store_close(Store *s)
{
    sqlite3_close(s->db);
    clear(&s->pool);
}
void resume_album(Store *s, State *state)
{
    MkaPlayback *v = &state->v;
    sqlite3_stmt *q = stmt(s->db, "SELECT position_ms,finished FROM album WHERE path=?");
    if (q)
    {
        bind_text(q, 1, v->path);
        if (sqlite3_step(q) == SQLITE_ROW)
        {
            v->was_finished = sqlite3_column_int(q, 1) != 0;
            double pos = sqlite3_column_double(q, 0) / 1000;
            if (!v->was_finished && pos > 0 && pos < v->duration)
                v->position = pos;
        }
    }
    sqlite3_finalize(q);
}
static bool done(sqlite3_stmt *q)
{
    bool ok = q && sqlite3_step(q) == SQLITE_DONE;
    sqlite3_finalize(q);
    return ok;
}
bool store_save(Store *s, State *state)
{
    MkaPlayback *v = &state->v;
    sqlite3 *db = s->db;
    if (!db || sqlite3_exec(db, "BEGIN IMMEDIATE", NULL, NULL, NULL))
        return false;
    sqlite3_stmt *q = stmt(db, "INSERT OR REPLACE INTO setting VALUES('volume',?),('mute',?)");
    if (q)
    {
        sqlite3_bind_double(q, 1, v->volume);
        sqlite3_bind_int(q, 2, v->mute);
    }
    bool ok = done(q);
    if (ok && state->album)
    {
        // Opening a paused record or changing volume must not rewrite its resume point.
        q = stmt(
            db,
            "INSERT INTO album(path,title,file_size,position_ms,duration_ms,finished,last_played_utc,save_seq) "
            "VALUES(?,?,?,?,?,?,unixepoch(),1) ON CONFLICT(path) DO UPDATE SET "
            "title=excluded.title,file_size=excluded.file_size,"
            "position_ms=excluded.position_ms,duration_ms=excluded.duration_ms,finished=excluded.finished,"
            "last_played_utc=excluded.last_played_utc,missing_since_utc=NULL,save_seq=save_seq+1 WHERE ?7");
        if (q)
        {
            bind_text(q, 1, v->path);
            bind_text(q, 2, v->title);
            sqlite3_bind_int64(q, 3, v->file_size);
            sqlite3_bind_int64(q, 4, (int64_t)(v->position * 1000));
            sqlite3_bind_int64(q, 5, llround(v->duration * 1000));
            sqlite3_bind_int(q, 6, v->state == MKA_FINISHED || v->was_finished);
            sqlite3_bind_int(q, 7, state->position_changed);
        }
        ok = done(q);
        if (ok)
        {
            q = stmt(db, "INSERT OR REPLACE INTO setting VALUES('last_album',?)");
            if (q)
                bind_text(q, 1, v->path);
            ok = done(q);
        }
    }
    if (ok && !sqlite3_exec(db, "COMMIT", NULL, NULL, NULL))
    {
        state->position_changed = false;
        return true;
    }
    sqlite3_exec(db, "ROLLBACK", NULL, NULL, NULL);
    return false;
}
struct MkaRecent
{
    Pool pool;
    size_t count;
    MkaRecentAlbum rows[];
};
int recent_list(Bytes dir, MkaRecent **out, size_t *count, size_t n)
{
    if (!out || !count || n > 1000)
        return 1;
    *count = 0;
    MkaRecent *r = *out = calloc(1, sizeof *r + n * sizeof(MkaRecentAlbum));
    if (!r)
        return 1;
    if (!dir.size)
        dir = default_data(&r->pool);
    Bytes file = join(&r->pool, dir, DATABASE);
    sqlite3 *db = NULL;
    if (exists(file) && sqlite3_open_v2(ptr(file), &db, SQLITE_OPEN_READONLY, NULL) == SQLITE_OK)
    {
        sqlite3_stmt *q = stmt(
            db,
            "SELECT path,title,position_ms,duration_ms,finished,last_played_utc FROM album WHERE last_played_utc "
            "IS NOT NULL AND path LIKE '%.sofi' ORDER BY last_played_utc DESC,id DESC LIMIT ?");
        if (q)
            sqlite3_bind_int(q, 1, (int)n);
        while (q && r->count < n && sqlite3_step(q) == SQLITE_ROW)
        {
            MkaRecentAlbum *item = &r->rows[r->count++];
            item->path = copy(&r->pool, col(q, 0));
            item->title = copy(&r->pool, col(q, 1));
            item->exists = exists(item->path);
            item->position_ms = sqlite3_column_int64(q, 2);
            item->duration_ms = sqlite3_column_int64(q, 3);
            item->finished = sqlite3_column_int(q, 4) != 0;
            item->played = sqlite3_column_int64(q, 5);
        }
        sqlite3_finalize(q);
    }
    sqlite3_close(db);
    *count = r->count;
    return 0;
}
int mka_read_recent(Bytes d, MkaRecent **r, size_t *n)
{
    return recent_list(d, r, n, 10);
}
int mka_recent_album(const MkaRecent *r, size_t i, MkaRecentAlbum *v)
{
    if (!r || !v || i >= r->count)
        return 1;
    *v = r->rows[i];
    return 0;
}
int mka_recent_free(MkaRecent *r)
{
    if (r)
    {
        clear(&r->pool);
        free(r);
    }
    return 0;
}
