#ifndef MKA_PLAYER_CORE_H
#define MKA_PLAYER_CORE_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Internal interface. Strings are UTF-8. Views borrow their owning handle,
   except the error view, which lasts until the next failing call on this thread. */
typedef struct MkaPlayer MkaPlayer;
typedef struct MkaSnapshot MkaSnapshot;
typedef struct MkaExtras MkaExtras;
typedef struct MkaRecent MkaRecent;
typedef struct { const uint8_t* data; size_t size; } MkaBytes;

enum MkaState {
    MKA_IDLE, MKA_LOADING, MKA_PAUSED, MKA_PLAYING, MKA_FINISHED, MKA_MISSING, MKA_FAILED
};
enum MkaAction {
    MKA_CLOSE, MKA_PLAY, MKA_PAUSE, MKA_SEEK, MKA_SKIP, MKA_TRACK,
    MKA_NEXT, MKA_PREVIOUS, MKA_VOLUME, MKA_MUTE, MKA_EXCLUSIVE
};

typedef struct {
    uint64_t generation;
    uint64_t lyric_track;
    int32_t state, chapter, sample_rate, channels, output_rate, engine_error;
    uint8_t mute, save_failed, embedded_lyrics, exclusive;
    double position, duration, volume;
    size_t chapter_count;
    MkaBytes path, title, artist, date, genre, comment, codec, last_album, lyric;
    MkaBytes input_format, output_format, driver;
} MkaPlayback;

typedef struct { double bpm; MkaBytes title; double start, end; } MkaChapter;
typedef struct { MkaBytes path, title; uint8_t exists; } MkaRecentAlbum;
typedef struct { MkaBytes cover, plain; size_t notes, cues; } MkaExtraInfo;
typedef struct { MkaBytes name, text; } MkaNote;
typedef struct { MkaBytes text; double start, end; size_t spans; } MkaCue;
typedef struct { MkaBytes text; double start; uint8_t timed; } MkaSpan;

typedef struct { double period, offset, transition, payoff; } MkaTempo;
/* Times are chapter-relative seconds. Strengths are bass, snare, fill,
   shimmer and chord, in that order. Includes tails across block boundaries. */
typedef struct { double time; float strength[5]; uint32_t plate; } MkaAccent;
typedef struct { MkaTempo grids[8]; MkaAccent accents[256]; size_t count; } MkaAnalysis;
/* Blocking worker call. A zero period means no stable beat was found. */
int32_t mka_landing(MkaBytes path, double from, double to, double* out);
int32_t mka_analyze(MkaBytes path, double start, double duration, double block, MkaAnalysis* out);

int32_t mka_last_error(MkaBytes* out);
int32_t mka_create(MkaBytes data, MkaBytes audio_output, uint8_t exclusive, MkaPlayer** out);
int32_t mka_destroy(MkaPlayer* player);
int32_t mka_migrate_store(MkaBytes from, MkaBytes to);
int32_t mka_revision(const MkaPlayer* player, uint64_t* out);
int32_t mka_notice(const MkaPlayer* player, uint8_t* buffer, size_t capacity, size_t* size);
int32_t mka_open(const MkaPlayer* player, MkaBytes path);
int32_t mka_action(const MkaPlayer* player, int32_t action, double value);
int32_t mka_snapshot(const MkaPlayer* player, const MkaSnapshot** out, MkaPlayback* view);
int32_t mka_snapshot_free(const MkaSnapshot* snapshot);
int32_t mka_chapter(const MkaSnapshot* snapshot, size_t index, MkaChapter* out);
int32_t mka_read_recent(MkaBytes data, MkaRecent** out, size_t* count);
int32_t mka_recent_album(const MkaRecent* recent, size_t index, MkaRecentAlbum* out);
int32_t mka_recent_free(MkaRecent* recent);
int32_t mka_read_extras(const MkaSnapshot* snapshot, MkaExtras** out, MkaExtraInfo* view);
int32_t mka_note(const MkaExtras* extras, size_t index, MkaNote* out);
int32_t mka_cue(const MkaExtras* extras, size_t index, MkaCue* out);
int32_t mka_span(const MkaExtras* extras, size_t cue, size_t index, MkaSpan* out);
int32_t mka_extras_free(MkaExtras* extras);

#ifdef __cplusplus
}
#endif
#endif
