//! Cue data: what is in the music, for a canvas to draw.
//!
//! The file is a draft, JSON, version 0. MKA Studio will define the real one.
//! It is either one song's map, or a list of songs with the second of the
//! recording at which each begins:
//!
//! ```json
//! {"format": "mka-cues", "version": 0, "duration": 2834.2,
//!  "songs": [{"start": 0.0, "map": {"title": "…", "length": 259.9, "measures": [], …}}]}
//! ```
//!
//! It is found beside the album as `<album>.cues.json`, or attached to it.
//! Such files come from strangers. Everything is checked here, and the canvas
//! is given a fresh copy holding only what was understood.

use std::path::{Path, PathBuf};

use serde::{Deserialize, Serialize};

use crate::matroska;

const MAX_BYTES: u64 = 32 * 1024 * 1024;
const MAX_ENTRIES: usize = 200_000;
const MAX_SONGS: usize = 1_000;
const MAX_WORD: usize = 64;
const MAX_LENGTH: f64 = 36_000.0;
/// Cues fit one recording only. Another edition is off by more than this.
const SAME_RECORDING: f64 = 0.5;

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
struct Section {
    start: f64,
    end: f64,
    intensity: f64,
    #[serde(default)]
    voice: bool,
    #[serde(default)]
    alike: String,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
struct Map {
    #[serde(default)]
    title: String,
    length: f64,
    #[serde(default)]
    measures: Vec<f64>,
    #[serde(default)]
    sections: Vec<Section>,
    /// Time, kind, strength.
    #[serde(default)]
    drums: Vec<(f64, String, f64)>,
    /// Time, length, pitch, strength, instrument.
    #[serde(default)]
    notes: Vec<(f64, f64, f64, f64, String)>,
    /// From, to.
    #[serde(default)]
    voice: Vec<(f64, f64)>,
    /// Time, strength.
    #[serde(default)]
    big: Vec<(f64, f64)>,
}

#[derive(Deserialize)]
struct Song {
    #[serde(default)]
    start: f64,
    map: Map,
}

#[derive(Deserialize)]
struct Album {
    format: String,
    version: u32,
    #[serde(default)]
    duration: Option<f64>,
    songs: Vec<Song>,
}

/// A song that has a map, and the folder with the copy made for the canvas.
#[derive(Debug, Clone, PartialEq)]
pub struct MappedSong {
    pub title: String,
    /// Seconds into the recording.
    pub start: f64,
    pub length: f64,
    pub folder: PathBuf,
}

impl Map {
    /// Leaves out what falls outside the song, such as measures counted past its end.
    fn trim(&mut self) {
        let end = self.length + 1.0;
        let inside = |t: f64| (-1.0..=end).contains(&t);
        self.measures.retain(|t| inside(*t));
        self.drums.retain(|d| inside(d.0));
        self.notes.retain(|n| inside(n.0));
        self.big.retain(|b| inside(b.0));
    }

    fn check(&self) -> Result<(), String> {
        if !(self.length > 0.0 && self.length <= MAX_LENGTH) {
            return Err("a song has no usable length".into());
        }
        let lists = [
            self.measures.len(),
            self.sections.len(),
            self.drums.len(),
            self.notes.len(),
            self.voice.len(),
            self.big.len(),
        ];
        if lists.iter().any(|n| *n > MAX_ENTRIES) {
            return Err("a song has too many cues".into());
        }
        let time = |t: f64| (-1.0..=self.length + 1.0).contains(&t);
        let share = |s: f64| (0.0..=1.0).contains(&s);
        let word = |w: &str| w.len() <= MAX_WORD;
        let good = self
            .sections
            .iter()
            .all(|s| time(s.start) && time(s.end) && s.end > s.start && share(s.intensity) && word(&s.alike))
            && self.drums.iter().all(|(_, kind, s)| word(kind) && share(*s))
            && self.notes.iter().all(|(_, long, pitch, s, instrument)| {
                (0.0..=MAX_LENGTH).contains(long) && pitch.abs() <= 1e4 && share(*s) && word(instrument)
            })
            && self.voice.iter().all(|(a, b)| time(*a) && time(*b) && b >= a)
            && self.big.iter().all(|(_, s)| share(*s));
        good.then_some(()).ok_or_else(|| "a cue is out of range".into())
    }
}

fn parse(text: &str, duration: f64) -> Result<Vec<Song>, String> {
    #[derive(Deserialize)]
    struct Kind {
        format: Option<String>,
    }
    let kind: Kind = serde_json::from_str(text).map_err(|e| e.to_string())?;
    let mut songs = if kind.format.is_some() {
        let album: Album = serde_json::from_str(text).map_err(|e| e.to_string())?;
        if album.format != "mka-cues" || album.version != 0 {
            return Err("it was made for another version of MKA Desktop".into());
        }
        if album.duration.is_some_and(|d| duration > 0.0 && (d - duration).abs() > SAME_RECORDING) {
            return Err("it was made for another recording".into());
        }
        album.songs
    } else {
        vec![Song { start: 0.0, map: serde_json::from_str(text).map_err(|e| e.to_string())? }]
    };
    if songs.is_empty() || songs.len() > MAX_SONGS {
        return Err("it holds no usable songs".into());
    }
    songs.sort_by(|a, b| a.start.total_cmp(&b.start));
    for song in &mut songs {
        song.map.check()?;
        song.map.trim();
        if !(0.0..=1e6).contains(&song.start) {
            return Err("a song starts outside the recording".into());
        }
    }
    if songs.windows(2).any(|w| w[0].start + w[0].map.length > w[1].start + 1.0) {
        return Err("two songs overlap".into());
    }
    Ok(songs)
}

fn find(album: &Path) -> Result<Option<String>, String> {
    let beside = album.with_extension("cues.json");
    if let Ok(info) = std::fs::metadata(&beside)
        && info.is_file()
    {
        if info.len() > MAX_BYTES {
            return Err("it is too large".into());
        }
        return std::fs::read_to_string(&beside).map(Some).map_err(|e| e.to_string());
    }
    // A file that is not Matroska has no attachments, which is no error.
    let attached = matroska::read_attachments(album).unwrap_or_default();
    attached
        .into_iter()
        .find(|a| {
            let name = a.name.to_ascii_lowercase();
            name == "cues.json" || name.ends_with(".cues.json")
        })
        .map(|a| String::from_utf8(a.data).map_err(|_| "it is not text".to_owned()))
        .transpose()
}

/// The album's mapped songs in order, each copied to a folder of its own under
/// `out`. An empty list means the album has no cue data.
pub fn prepare(album: &Path, duration: f64, out: &Path) -> Result<Vec<MappedSong>, String> {
    let Some(text) = find(album)? else { return Ok(Vec::new()) };
    let mut result = Vec::new();
    for (i, song) in parse(&text, duration)?.into_iter().enumerate() {
        let folder = out.join(i.to_string());
        std::fs::create_dir_all(&folder).map_err(|e| e.to_string())?;
        let copy = serde_json::to_vec(&song.map).map_err(|e| e.to_string())?;
        std::fs::write(folder.join("map.json"), copy).map_err(|e| e.to_string())?;
        result.push(MappedSong { title: song.map.title, start: song.start, length: song.map.length, folder });
    }
    Ok(result)
}

#[cfg(test)]
mod tests {
    use super::*;

    const MAP: &str = r#"{"title":"One","length":10.0,"measures":[0,2],"beats":[0,1],"extra":{"a":1},
        "sections":[{"start":0,"end":10,"intensity":0.5,"voice":true,"alike":"verse","name":"verse"}],
        "drums":[[1.0,"kick",0.9]],"notes":[[1.5,0.5,64,0.7,"synth"]],"voice":[[2,3]],"big":[[4,1]]}"#;

    fn album(songs: &str) -> String {
        format!(r#"{{"format":"mka-cues","version":0,"duration":100.0,"songs":[{songs}]}}"#)
    }

    #[test]
    fn reads_one_map_beside_the_album_and_copies_only_what_it_knows() {
        let dir = tempfile::tempdir().unwrap();
        let music = dir.path().join("Side v1.2.mka");
        assert_eq!(prepare(&music, 10.0, dir.path()).unwrap(), []);
        std::fs::write(dir.path().join("Side v1.2.cues.json"), MAP).unwrap();
        let songs = prepare(&music, 10.0, &dir.path().join("out")).unwrap();
        assert_eq!((songs.len(), songs[0].start, songs[0].length), (1, 0.0, 10.0));
        let copy = std::fs::read_to_string(songs[0].folder.join("map.json")).unwrap();
        assert!(!copy.contains("extra"));
        let again: Map = serde_json::from_str(&copy).unwrap();
        assert_eq!(again, serde_json::from_str::<Map>(MAP).unwrap());
    }

    #[test]
    fn puts_songs_in_order() {
        let text = album(&format!(r#"{{"start":20,"map":{MAP}}},{{"start":5,"map":{MAP}}}"#));
        let songs = parse(&text, 100.2).unwrap();
        assert_eq!(songs.iter().map(|s| s.start).collect::<Vec<_>>(), [5.0, 20.0]);
    }

    #[test]
    fn leaves_out_what_falls_outside_the_song() {
        let text =
            MAP.replace("[0,2]", "[0,2,12]").replace(r#"[1.0,"kick",0.9]"#, r#"[1.0,"kick",0.9],[99,"kick",0.9]"#);
        let song = parse(&text, 10.0).unwrap().remove(0);
        assert_eq!((song.map.measures.len(), song.map.drums.len()), (2, 1));
    }

    #[test]
    fn refuses_what_does_not_fit() {
        let one = album(&format!(r#"{{"start":0,"map":{MAP}}}"#));
        assert!(parse(&one, 100.0).is_ok());
        assert!(parse(&one, 104.0).is_err_and(|e| e.contains("another recording")));
        assert!(parse(&one.replace(r#""version":0"#, r#""version":1"#), 100.0).is_err());
        assert!(parse(&album(""), 100.0).is_err());
        assert!(parse(&album(&format!(r#"{{"start":0,"map":{MAP}}},{{"start":5,"map":{MAP}}}"#)), 100.0).is_err());
        for (from, to) in [
            (r#""length":10.0"#, r#""length":0"#),
            (r#""length":10.0"#, r#""length":1e300"#),
            (r#"[1.0,"kick",0.9]"#, r#"[1.0,"kick",9]"#),
            (r#"[2,3]"#, r#"[3,2]"#),
            (r#"[4,1]"#, r#"[4,"loud"]"#),
        ] {
            assert!(parse(&MAP.replace(from, to), 10.0).is_err(), "{to}");
        }
        assert!(parse("not json", 10.0).is_err());
        assert!(parse(&MAP.replace("kick", &"k".repeat(65)), 10.0).is_err());
    }
}
