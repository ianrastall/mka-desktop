//! Domain values to ABI messages.

use mka_player_core::RecentAlbum;
use mka_player_core::extras::AlbumExtras;
use mka_player_core::player::{ErrorCode, EventKind, PlayerEvent, Snapshot, State};

use crate::messages::{self, ErrorKind, EventType, PlaybackState};

pub fn state(state: State) -> PlaybackState {
    match state {
        State::Idle => PlaybackState::Idle,
        State::Loading => PlaybackState::Loading,
        State::Paused => PlaybackState::Paused,
        State::Playing => PlaybackState::Playing,
        State::Finished => PlaybackState::Finished,
        State::Missing => PlaybackState::Missing,
        State::Failed => PlaybackState::Failed,
    }
}

pub fn error_kind(code: ErrorCode) -> ErrorKind {
    match code {
        ErrorCode::None => ErrorKind::None,
        ErrorCode::InvalidArgument => ErrorKind::InvalidArgument,
        ErrorCode::InvalidState | ErrorCode::Timeout => ErrorKind::InvalidState,
        ErrorCode::NotFound => ErrorKind::NotFound,
        ErrorCode::Io => ErrorKind::Io,
        ErrorCode::Store => ErrorKind::Store,
        ErrorCode::Engine => ErrorKind::Engine,
        ErrorCode::Unsupported => ErrorKind::UnknownCommand,
        ErrorCode::ShuttingDown => ErrorKind::ShuttingDown,
        ErrorCode::Internal => ErrorKind::Internal,
    }
}

fn event_type(kind: EventKind) -> EventType {
    match kind {
        EventKind::StateChanged => EventType::StateChanged,
        EventKind::AlbumLoaded => EventType::AlbumLoaded,
        EventKind::LoadFailed => EventType::LoadFailed,
        EventKind::Position => EventType::Position,
        EventKind::ChapterChanged => EventType::ChapterChanged,
        EventKind::Finished => EventType::Finished,
        EventKind::SaveFailed => EventType::SaveFailed,
        EventKind::SaveRecovered => EventType::SaveRecovered,
        EventKind::VolumeChanged => EventType::VolumeChanged,
        EventKind::LyricChanged => EventType::LyricChanged,
        EventKind::AudioOutputChanged => EventType::AudioOutputChanged,
    }
}

pub fn event_to_message(e: &PlayerEvent) -> messages::Event {
    messages::Event {
        r#type: event_type(e.kind) as i32,
        generation: e.generation,
        request_id: e.request_id,
        state: state(e.state) as i32,
        error: error_kind(e.error) as i32,
        engine_error: e.engine_error,
        chapter: e.chapter,
        position: e.position,
        duration: e.duration,
        volume: e.volume,
        mute: e.mute,
        log_level: 0,
        message: String::new(),
    }
}

pub fn snapshot_to_message(s: &Snapshot, include_chapters: bool) -> messages::Snapshot {
    let album = s.album.as_deref();
    let text = |f: fn(&mka_player_core::player::AlbumInfo) -> &String| album.map(|b| f(b).clone()).unwrap_or_default();
    messages::Snapshot {
        state: state(s.state) as i32,
        generation: s.generation,
        error: error_kind(s.error) as i32,
        engine_error: s.engine_error,
        chapter: s.chapter,
        chapter_count: album.map_or(0, |b| b.chapters.len() as i32),
        position: s.position,
        duration: s.duration,
        volume: s.volume,
        mute: s.mute,
        save_failed: s.save_failed,
        was_finished: s.was_finished,
        file_size: album.map_or(0, |b| b.file_size),
        path: text(|b| &b.path),
        title: text(|b| &b.title),
        artist: text(|b| &b.artist),
        album_tag: text(|b| &b.album_tag),
        has_lyrics: album.is_some_and(|b| b.has_lyrics),
        lyric: s.lyric.to_string(),
        lyric_track: album.map_or(0, |b| b.lyric_track),
        audio_input_format: s.audio.input.clone(),
        audio_output_format: s.audio.output.clone(),
        audio_output_rate: s.audio.rate,
        audio_driver: s.audio.driver.clone(),
        audio_exclusive: s.audio.exclusive,
        date: text(|b| &b.date),
        genre: text(|b| &b.genre),
        comment: text(|b| &b.comment),
        codec: text(|b| &b.codec),
        sample_rate: album.map_or(0, |b| b.sample_rate),
        channels: album.map_or(0, |b| b.channels),
        last_album: s.last_album.clone(),
        chapters: match (include_chapters, album) {
            (true, Some(b)) => b
                .chapters
                .iter()
                .map(|c| messages::Chapter { title: c.title.clone(), start: c.start, end: c.end })
                .collect(),
            _ => Vec::new(),
        },
    }
}

pub fn recent_to_message(albums: &[RecentAlbum]) -> messages::RecentList {
    messages::RecentList {
        albums: albums
            .iter()
            .map(|b| messages::RecentAlbum {
                path: b.path.clone(),
                title: b.title.clone(),
                position_ms: b.position_ms,
                duration_ms: b.duration_ms,
                finished: b.finished,
                last_played_utc: b.last_played_utc,
                exists: b.exists,
            })
            .collect(),
    }
}

pub fn extras_to_message(path: String, extras: AlbumExtras) -> messages::Extras {
    let (cover_name, cover_mime, cover) = extras.cover;
    messages::Extras {
        path,
        cover,
        cover_name,
        cover_mime,
        notes: extras.notes.into_iter().map(|(name, text)| messages::Note { name, text }).collect(),
        attachment_count: extras.attachment_count as i32,
        lyrics: extras
            .cues
            .into_iter()
            .map(|cue| messages::LyricCue {
                start: cue.start,
                end: cue.end,
                text: cue.text,
                spans: cue
                    .spans
                    .into_iter()
                    .map(|span| messages::LyricSpan { text: span.text, start: span.start })
                    .collect(),
            })
            .collect(),
        plain_lyrics: extras.plain,
    }
}
