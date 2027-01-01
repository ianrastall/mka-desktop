//! Domain core for Sophia: the playback state machine over libmpv, the
//! resume store, the cue data and the Matroska reader for titles, cover art
//! and notes. It has no dependency on any shell; the C ABI facade (`mka_player_ffi`) and
//! the console harness are its front ends.

pub mod extras;
pub mod maps;
pub mod matroska;
pub mod mpv;
pub mod player;
pub mod store;
pub mod text;

use std::path::{Path, PathBuf};

use store::Reader;

/// `%LOCALAPPDATA%\Titania\MKA Desktop`.
pub fn default_data_dir() -> Option<PathBuf> {
    std::env::var_os("LOCALAPPDATA")
        .filter(|v| !v.is_empty())
        .map(|v| PathBuf::from(v).join("Titania").join("MKA Desktop"))
}

/// `libmpv-2.dll` beside the running executable.
pub fn default_engine_path() -> Option<PathBuf> {
    std::env::current_exe().ok()?.parent().map(|dir| dir.join("libmpv-2.dll"))
}

/// Sophia albums are identified by their final filename extension.
pub fn is_album(path: &str) -> bool {
    Path::new(path).extension().is_some_and(|ext| ext.eq_ignore_ascii_case("sofi"))
}

/// An album played before, for the Open recent menu.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RecentAlbum {
    pub path: String,
    pub title: String,
    pub position_ms: i64,
    pub duration_ms: i64,
    pub finished: bool,
    /// Seconds since 1970 (UTC).
    pub last_played_utc: i64,
    /// The file is present.
    pub exists: bool,
}

/// Albums played most recently first. A title never read from the engine
/// falls back to the file's Matroska title, then its name.
pub fn recent(reader: &mut Reader, limit: usize) -> Result<Vec<RecentAlbum>, String> {
    Ok(reader
        .recent(limit)?
        .into_iter()
        .map(|row| {
            let exists = Path::new(&row.path).is_file();
            let title = Some(row.title)
                .filter(|t| !t.is_empty())
                .or_else(|| matroska::read_title(Path::new(&row.path)))
                .unwrap_or_else(|| {
                    Path::new(&row.path)
                        .file_stem()
                        .map_or_else(|| row.path.clone(), |s| s.to_string_lossy().into_owned())
                });
            RecentAlbum {
                path: row.path,
                title,
                position_ms: row.position_ms,
                duration_ms: row.duration_ms,
                finished: row.finished,
                last_played_utc: row.last_played_utc,
                exists,
            }
        })
        .collect())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::store::Store;

    #[test]
    fn requires_a_final_sofi_extension() {
        for file in ["album.sofi", "My Album.SoFi", "D:/music/album.2.SOFI"] {
            assert!(is_album(file));
        }
        for file in ["", ".sofi", "album", "track.mka", "track.strophe", "album.sofi.mp3", "album.sofi/track"] {
            assert!(!is_album(file));
        }
    }

    #[test]
    fn lists_recent_albums_with_a_title() {
        let data = tempfile::tempdir().unwrap();
        let music = tempfile::tempdir().unwrap();
        let named = music.path().join("named.SOFI").to_str().unwrap().to_owned();
        let plain = music.path().join("plain-file.sofi").to_str().unwrap().to_owned();
        std::fs::write(&named, b"").unwrap();
        {
            let (store, _) = Store::open(data.path()).unwrap();
            let a = store.find_or_create(&named, 0).unwrap();
            store.save_position(a.id, 60_000, 120_000, false).unwrap();
            store.set_title(a.id, "Live at the Palladium").unwrap();
            let b = store.find_or_create(&plain, 0).unwrap();
            store.save_position(b.id, 0, 1000, false).unwrap();
            for old in ["old.mka", "old.strophe", "wrong.sofi.wav"] {
                let row = store.find_or_create(old, 0).unwrap();
                store.save_position(row.id, 0, 1000, false).unwrap();
            }
        }
        let mut reader = Reader::new(data.path());
        let list = recent(&mut reader, 2).unwrap();
        assert_eq!(list.len(), 2);
        let titles: Vec<&str> = list.iter().map(|a| a.title.as_str()).collect();
        assert!(titles.contains(&"Live at the Palladium"));
        assert!(titles.contains(&"plain-file"));
        let missing = list.iter().find(|a| a.title == "plain-file").unwrap();
        assert!(!missing.exists);
    }
}
