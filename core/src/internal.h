#pragma once
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <mkaplayer/core.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
typedef struct sqlite3 sqlite3;

typedef MkaBytes Bytes;
/* Album objects are immutable after validation. Only the worker touches the live player and its store. */
typedef struct Block Block;
typedef struct
{
    Block *head;
    size_t used;
} Pool;
void *take(Pool *, size_t);
void clear(Pool *);
Bytes str(const char *);
const char *ptr(Bytes);
Bytes copy(Pool *, Bytes);
Bytes join(Pool *, Bytes, const char *);
bool eq(Bytes, const char *);
wchar_t *wide(Pool *, Bytes);
Bytes utf8(Pool *, const wchar_t *);
bool exists(Bytes);
bool mkdirs(Bytes);
Bytes sidecar(Pool *, Bytes, const char *, size_t);
bool legal_c(const uint8_t *, size_t);
bool legal_asm(const uint8_t *, size_t);
bool legal(Bytes);
int fail(const char *);
typedef struct
{
    LONG refs;
    Pool pool;
    MkaPlayback meta;
    MkaChapter chapters[1000];
    Bytes project, cover, lyrics, cues;
    MkaNote notes[128];
    struct
    {
        Bytes name, mime;
        size_t size;
    } file[128];
    size_t files, notes_count;
    int64_t size;
} Album;
Album *read_album(Bytes, const char **);
Album *retain(Album *);
void release(Album *);
bool validate_project(Album *);
typedef struct
{
    MkaPlayback v;
    Album *album;
    bool position_changed;
    char input[64], output[64], driver[64];
} State;
struct MkaSnapshot
{
    State s;
    Pool pool;
};
typedef struct
{
    sqlite3 *db;
    Pool pool;
    Bytes path;
    const char *notice;
} Store;
void store_open(Store *, Bytes, State *);
void store_close(Store *);
bool store_save(Store *, State *);
void resume_album(Store *, State *);
typedef struct
{
    int type;
    uint64_t request, gen;
    int state, error, engine, chapter;
    double pos, dur, volume;
    bool mute;
    const char *message;
} Event;
int create_player(Bytes, Bytes, uint8_t, unsigned, MkaPlayer **);
int submit(const MkaPlayer *, int, double, Bytes, uint64_t);
bool next_event(const MkaPlayer *, Event *, DWORD, unsigned *);
bool stop_player(MkaPlayer *, DWORD);
bool settle(const MkaPlayer *, DWORD);
Bytes default_data(Pool *);
int recent_list(Bytes, MkaRecent **, size_t *, size_t);
