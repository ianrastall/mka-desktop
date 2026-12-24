//! Internal, unversioned interface. The C header defines the borrow and ownership rules.

use std::cell::RefCell;
use std::panic::{AssertUnwindSafe, catch_unwind};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::{Arc, Mutex};

use mka_player_core::extras::{self, AlbumExtras};
use mka_player_core::maps::{self, MappedSong};
use mka_player_core::player::{
    DEFAULT_SAVE_INTERVAL, EventSink, LogLevel, Player, PlayerConfig, PlayerEvent, Snapshot,
};
use mka_player_core::store::{self, Reader};
use mka_player_core::{RecentAlbum, default_engine_path, recent};

#[repr(C)]
#[derive(Clone, Copy)]
struct Bytes {
    data: *const u8,
    size: usize,
}

impl Bytes {
    fn from_slice(value: &[u8]) -> Self {
        Self { data: value.as_ptr(), size: value.len() }
    }

    fn text(value: &str) -> Self {
        Self::from_slice(value.as_bytes())
    }

    fn input(&self) -> Result<&str, String> {
        if self.size == 0 {
            return Ok("");
        }
        if self.data.is_null() || self.size > isize::MAX as usize {
            return Err("Invalid byte view.".into());
        }
        // The internal caller owns the readable input bytes for this call.
        let bytes = unsafe { std::slice::from_raw_parts(self.data, self.size) };
        std::str::from_utf8(bytes).map_err(|e| e.to_string())
    }
}

#[repr(C)]
struct PlaybackView {
    generation: u64,
    lyric_track: u64,
    state: i32,
    chapter: i32,
    sample_rate: i32,
    channels: i32,
    output_rate: i32,
    engine_error: i32,
    mute: u8,
    save_failed: u8,
    embedded_lyrics: u8,
    exclusive: u8,
    position: f64,
    duration: f64,
    volume: f64,
    chapter_count: usize,
    path: Bytes,
    title: Bytes,
    artist: Bytes,
    date: Bytes,
    genre: Bytes,
    comment: Bytes,
    codec: Bytes,
    last_album: Bytes,
    lyric: Bytes,
    input_format: Bytes,
    output_format: Bytes,
    driver: Bytes,
}

#[repr(C)]
struct ChapterView {
    bpm: f64,
    title: Bytes,
    start: f64,
    end: f64,
}

#[repr(C)]
struct RecentView {
    path: Bytes,
    title: Bytes,
    exists: u8,
}

#[repr(C)]
struct ExtraView {
    cover: Bytes,
    plain: Bytes,
    notes: usize,
    cues: usize,
}

#[repr(C)]
struct NoteView {
    name: Bytes,
    text: Bytes,
}

#[repr(C)]
struct CueView {
    text: Bytes,
    start: f64,
    end: f64,
    spans: usize,
}

#[repr(C)]
struct SpanView {
    text: Bytes,
    start: f64,
    timed: u8,
}

#[repr(C)]
struct ClockView {
    position: f64,
    running: u8,
}

#[repr(C)]
struct MapView {
    title: Bytes,
    folder: Bytes,
    start: f64,
    length: f64,
}

struct Maps {
    songs: Vec<MappedSong>,
    folders: Vec<String>,
}

#[derive(Default)]
struct Updates {
    revision: AtomicU64,
    notice: Mutex<String>,
}

struct Sink(Arc<Updates>);
impl EventSink for Sink {
    fn event(&mut self, _: &PlayerEvent) {
        self.0.revision.fetch_add(1, Ordering::Release);
    }

    fn log(&mut self, level: LogLevel, message: &str) {
        if matches!(level, LogLevel::Warning) && message.starts_with("The saved positions") {
            *self.0.notice.lock().unwrap_or_else(|e| e.into_inner()) = message.into();
            self.0.revision.fetch_add(1, Ordering::Release);
        }
    }
}

struct NativePlayer {
    player: Player,
    updates: Arc<Updates>,
}

struct Recent(Vec<RecentAlbum>);

thread_local! { static ERROR: RefCell<String> = const { RefCell::new(String::new()) }; }

fn guard(operation: impl FnOnce() -> Result<(), String>) -> i32 {
    let (status, message) = match catch_unwind(AssertUnwindSafe(operation)) {
        Ok(Ok(())) => return 0,
        Ok(Err(message)) => (1, message),
        Err(_) => (2, "An internal playback error occurred.".into()),
    };
    ERROR.with(|error| *error.borrow_mut() = message);
    status
}

fn missing() -> String {
    "Invalid argument to the playback core.".into()
}

// All pointers in this module come from the internal C header. The caller
// guarantees a live handle or writable output for the duration of each call.
#[unsafe(no_mangle)]
extern "C" fn mka_last_error(out: *mut Bytes) -> i32 {
    guard(|| {
        let out = unsafe { out.as_mut() }.ok_or_else(missing)?;
        ERROR.with(|error| *out = Bytes::text(&error.borrow()));
        Ok(())
    })
}

#[unsafe(no_mangle)]
extern "C" fn mka_create(data: Bytes, audio_output: Bytes, exclusive: u8, out: *mut *mut NativePlayer) -> i32 {
    guard(|| {
        let out = unsafe { out.as_mut() }.ok_or_else(missing)?;
        let audio_output = audio_output.input()?;
        let updates = Arc::new(Updates::default());
        let player = Player::start(
            PlayerConfig {
                data_dir: PathBuf::from(data.input()?),
                engine_path: default_engine_path().ok_or_else(|| "Cannot locate libmpv-2.dll.".to_owned())?,
                audio_output: (!audio_output.is_empty()).then(|| audio_output.to_owned()),
                audio_exclusive: exclusive != 0,
                save_interval: DEFAULT_SAVE_INTERVAL,
            },
            Box::new(Sink(Arc::clone(&updates))),
        )
        .map_err(|e| e.message)?;
        *out = Box::into_raw(Box::new(NativePlayer { player, updates }));
        Ok(())
    })
}

#[unsafe(no_mangle)]
extern "C" fn mka_destroy(player: *mut NativePlayer) -> i32 {
    guard(|| {
        if !player.is_null() {
            drop(unsafe { Box::from_raw(player) });
        }
        Ok(())
    })
}

#[unsafe(no_mangle)]
extern "C" fn mka_migrate_store(from: Bytes, to: Bytes) -> i32 {
    guard(|| store::import_legacy(Path::new(from.input()?), Path::new(to.input()?)))
}

#[unsafe(no_mangle)]
extern "C" fn mka_revision(player: *const NativePlayer, out: *mut u64) -> i32 {
    guard(|| {
        let player = unsafe { player.as_ref() }.ok_or_else(missing)?;
        *unsafe { out.as_mut() }.ok_or_else(missing)? = player.updates.revision.load(Ordering::Acquire);
        Ok(())
    })
}

#[unsafe(no_mangle)]
extern "C" fn mka_notice(player: *const NativePlayer, buffer: *mut u8, capacity: usize, size: *mut usize) -> i32 {
    guard(|| {
        let player = unsafe { player.as_ref() }.ok_or_else(missing)?;
        let notice = player.updates.notice.lock().unwrap_or_else(|e| e.into_inner());
        *unsafe { size.as_mut() }.ok_or_else(missing)? = notice.len();
        if !buffer.is_null() && capacity >= notice.len() {
            unsafe { std::ptr::copy_nonoverlapping(notice.as_ptr(), buffer, notice.len()) };
        }
        Ok(())
    })
}

#[unsafe(no_mangle)]
extern "C" fn mka_open(player: *const NativePlayer, path: Bytes) -> i32 {
    guard(|| {
        let player = &unsafe { player.as_ref() }.ok_or_else(missing)?.player;
        player.open(path.input()?, 0).map_err(|e| format!("Cannot open the album ({e:?})."))
    })
}

#[unsafe(no_mangle)]
extern "C" fn mka_action(player: *const NativePlayer, action: i32, value: f64) -> i32 {
    guard(|| {
        let player = &unsafe { player.as_ref() }.ok_or_else(missing)?.player;
        match action {
            0 => player.close_album(),
            1 => player.play(),
            2 => player.pause(),
            3 => player.seek_absolute(value),
            4 => player.seek_relative(value),
            5 => player.select_chapter(value as i32),
            6 => player.next_chapter(),
            7 => player.previous_chapter(),
            8 => player.set_volume(value),
            9 => player.set_mute(value != 0.0),
            10 => player.set_audio_exclusive(value != 0.0),
            _ => return Err(missing()),
        }
        .map_err(|e| format!("The playback command failed ({e:?})."))
    })
}

#[unsafe(no_mangle)]
extern "C" fn mka_snapshot(player: *const NativePlayer, out: *mut *const Snapshot, view: *mut PlaybackView) -> i32 {
    guard(|| {
        let snapshot = unsafe { player.as_ref() }.ok_or_else(missing)?.player.snapshot();
        let out = unsafe { out.as_mut() }.ok_or_else(missing)?;
        let view = unsafe { view.as_mut() }.ok_or_else(missing)?;
        let album = snapshot.album.as_deref();
        let text = |field: fn(&mka_player_core::player::AlbumInfo) -> &String| {
            Bytes::text(album.map_or("", |info| field(info).as_str()))
        };
        *view = PlaybackView {
            generation: snapshot.generation,
            lyric_track: album.map_or(0, |info| info.lyric_track),
            state: snapshot.state as i32,
            chapter: snapshot.chapter,
            sample_rate: album.map_or(0, |info| info.sample_rate),
            channels: album.map_or(0, |info| info.channels),
            output_rate: snapshot.audio.rate,
            engine_error: snapshot.engine_error,
            mute: u8::from(snapshot.mute),
            save_failed: u8::from(snapshot.save_failed),
            embedded_lyrics: u8::from(album.is_some_and(|info| info.has_lyrics)),
            exclusive: u8::from(snapshot.audio.exclusive),
            position: snapshot.position,
            duration: snapshot.duration,
            volume: snapshot.volume,
            chapter_count: album.map_or(0, |info| info.chapters.len()),
            path: text(|info| &info.path),
            title: text(|info| &info.title),
            artist: text(|info| &info.artist),
            date: text(|info| &info.date),
            genre: text(|info| &info.genre),
            comment: text(|info| &info.comment),
            codec: text(|info| &info.codec),
            last_album: Bytes::text(&snapshot.last_album),
            lyric: Bytes::text(&snapshot.lyric),
            input_format: Bytes::text(&snapshot.audio.input),
            output_format: Bytes::text(&snapshot.audio.output),
            driver: Bytes::text(&snapshot.audio.driver),
        };
        *out = Arc::into_raw(snapshot);
        Ok(())
    })
}

#[unsafe(no_mangle)]
extern "C" fn mka_snapshot_free(snapshot: *const Snapshot) -> i32 {
    guard(|| {
        if !snapshot.is_null() {
            drop(unsafe { Arc::from_raw(snapshot) });
        }
        Ok(())
    })
}

#[unsafe(no_mangle)]
extern "C" fn mka_chapter(snapshot: *const Snapshot, index: usize, out: *mut ChapterView) -> i32 {
    guard(|| {
        let snapshot = unsafe { snapshot.as_ref() }.ok_or_else(missing)?;
        let chapter = snapshot.album.as_ref().and_then(|info| info.chapters.get(index)).ok_or_else(missing)?;
        *unsafe { out.as_mut() }.ok_or_else(missing)? = ChapterView {
            bpm: chapter.bpm,
            title: Bytes::text(&chapter.title),
            start: chapter.start,
            end: chapter.end,
        };
        Ok(())
    })
}

#[unsafe(no_mangle)]
extern "C" fn mka_read_recent(data: Bytes, out: *mut *mut Recent, count: *mut usize) -> i32 {
    guard(|| {
        let out = unsafe { out.as_mut() }.ok_or_else(missing)?;
        let count = unsafe { count.as_mut() }.ok_or_else(missing)?;
        let result = recent(&mut Reader::new(Path::new(data.input()?)), 10)?;
        *count = result.len();
        *out = Box::into_raw(Box::new(Recent(result)));
        Ok(())
    })
}

#[unsafe(no_mangle)]
extern "C" fn mka_recent_album(recent: *const Recent, index: usize, out: *mut RecentView) -> i32 {
    guard(|| {
        let album = unsafe { recent.as_ref() }.and_then(|recent| recent.0.get(index)).ok_or_else(missing)?;
        *unsafe { out.as_mut() }.ok_or_else(missing)? = RecentView {
            path: Bytes::text(&album.path),
            title: Bytes::text(&album.title),
            exists: u8::from(album.exists),
        };
        Ok(())
    })
}

#[unsafe(no_mangle)]
extern "C" fn mka_recent_free(recent: *mut Recent) -> i32 {
    guard(|| {
        if !recent.is_null() {
            drop(unsafe { Box::from_raw(recent) });
        }
        Ok(())
    })
}

#[unsafe(no_mangle)]
extern "C" fn mka_read_extras(snapshot: *const Snapshot, out: *mut *mut AlbumExtras, view: *mut ExtraView) -> i32 {
    guard(|| {
        let album = unsafe { snapshot.as_ref() }.and_then(|snapshot| snapshot.album.as_ref()).ok_or_else(missing)?;
        let out = unsafe { out.as_mut() }.ok_or_else(missing)?;
        let view = unsafe { view.as_mut() }.ok_or_else(missing)?;
        let extras = Box::new(extras::read_album(Path::new(&album.path), album.lyric_track, &album.lyrics_tag)?);
        *view = ExtraView {
            cover: Bytes::from_slice(&extras.cover.2),
            plain: Bytes::text(&extras.plain),
            notes: extras.notes.len(),
            cues: extras.cues.len(),
        };
        *out = Box::into_raw(extras);
        Ok(())
    })
}

#[unsafe(no_mangle)]
extern "C" fn mka_note(extras: *const AlbumExtras, index: usize, out: *mut NoteView) -> i32 {
    guard(|| {
        let (name, text) = unsafe { extras.as_ref() }.and_then(|extras| extras.notes.get(index)).ok_or_else(missing)?;
        *unsafe { out.as_mut() }.ok_or_else(missing)? = NoteView { name: Bytes::text(name), text: Bytes::text(text) };
        Ok(())
    })
}

#[unsafe(no_mangle)]
extern "C" fn mka_cue(extras: *const AlbumExtras, index: usize, out: *mut CueView) -> i32 {
    guard(|| {
        let cue = unsafe { extras.as_ref() }.and_then(|extras| extras.cues.get(index)).ok_or_else(missing)?;
        *unsafe { out.as_mut() }.ok_or_else(missing)? =
            CueView { text: Bytes::text(&cue.text), start: cue.start, end: cue.end, spans: cue.spans.len() };
        Ok(())
    })
}

#[unsafe(no_mangle)]
extern "C" fn mka_span(extras: *const AlbumExtras, cue: usize, index: usize, out: *mut SpanView) -> i32 {
    guard(|| {
        let span = unsafe { extras.as_ref() }
            .and_then(|extras| extras.cues.get(cue))
            .and_then(|cue| cue.spans.get(index))
            .ok_or_else(missing)?;
        *unsafe { out.as_mut() }.ok_or_else(missing)? = SpanView {
            text: Bytes::text(&span.text),
            start: span.start.unwrap_or(0.0),
            timed: u8::from(span.start.is_some()),
        };
        Ok(())
    })
}

#[unsafe(no_mangle)]
extern "C" fn mka_extras_free(extras: *mut AlbumExtras) -> i32 {
    guard(|| {
        if !extras.is_null() {
            drop(unsafe { Box::from_raw(extras) });
        }
        Ok(())
    })
}

#[unsafe(no_mangle)]
extern "C" fn mka_clock(player: *const NativePlayer, out: *mut ClockView) -> i32 {
    guard(|| {
        let (position, running) = unsafe { player.as_ref() }.ok_or_else(missing)?.player.clock();
        *unsafe { out.as_mut() }.ok_or_else(missing)? = ClockView { position, running: u8::from(running) };
        Ok(())
    })
}

#[unsafe(no_mangle)]
extern "C" fn mka_read_maps(snapshot: *const Snapshot, folder: Bytes, out: *mut *mut Maps, count: *mut usize) -> i32 {
    guard(|| {
        let snapshot = unsafe { snapshot.as_ref() }.ok_or_else(missing)?;
        let album = snapshot.album.as_ref().ok_or_else(missing)?;
        let out = unsafe { out.as_mut() }.ok_or_else(missing)?;
        let count = unsafe { count.as_mut() }.ok_or_else(missing)?;
        let songs = maps::prepare(Path::new(&album.path), snapshot.duration, Path::new(folder.input()?))?;
        *count = songs.len();
        let folders = songs.iter().map(|song| song.folder.to_string_lossy().into_owned()).collect();
        *out = Box::into_raw(Box::new(Maps { songs, folders }));
        Ok(())
    })
}

#[unsafe(no_mangle)]
extern "C" fn mka_map(maps: *const Maps, index: usize, out: *mut MapView) -> i32 {
    guard(|| {
        let maps = unsafe { maps.as_ref() }.ok_or_else(missing)?;
        let (song, folder) = maps.songs.get(index).zip(maps.folders.get(index)).ok_or_else(missing)?;
        *unsafe { out.as_mut() }.ok_or_else(missing)? = MapView {
            title: Bytes::text(&song.title),
            folder: Bytes::text(folder),
            start: song.start,
            length: song.length,
        };
        Ok(())
    })
}

#[unsafe(no_mangle)]
extern "C" fn mka_maps_free(maps: *mut Maps) -> i32 {
    guard(|| {
        if !maps.is_null() {
            drop(unsafe { Box::from_raw(maps) });
        }
        Ok(())
    })
}
