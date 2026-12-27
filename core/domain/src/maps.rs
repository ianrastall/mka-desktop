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

use std::collections::BTreeMap;
use std::path::{Path, PathBuf};

use serde::{Deserialize, Serialize};

use crate::matroska;

const MAX_BYTES: u64 = 32 * 1024 * 1024;
const MAX_ENTRIES: usize = 200_000;
const MAX_SONGS: usize = 1_000;
const MAX_WORD: usize = 64;
const MAX_LENGTH: f64 = 36_000.0;
const MAX_LINE: usize = 1_000;
const MAX_ROWS: usize = 24 * 1024 * 1024;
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

/// A place on the way that the map asks for: see `canvases/space_time/flight.gd`.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
struct Stop {
    at: f64,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    to: Option<f64>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    body: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    moon: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    turn: Option<f64>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    rings: Option<bool>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    gap: Option<f64>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    float: Option<bool>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    sun: Option<bool>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    fall: Option<f64>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    out: Option<BTreeMap<String, f64>>,
}

/// How strong each part of the sound is, a byte each, as base64.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
struct Sound {
    rate: u32,
    lanes: u32,
    rows: String,
}

/// The line of the bass: its pitch and how loud it is, a byte each, as base64.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
struct Bass {
    rate: u32,
    rows: String,
}

/// How far the music lifts the ground, a byte for each place, as base64.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
struct Rise {
    per_beat: u32,
    wide: u32,
    rows: String,
}

type Color = [f64; 3];

/// The colors of one section.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
struct Look {
    line: Color,
    bass: Color,
    kick: Color,
    snare: Color,
    hat: Color,
    high: Color,
    #[serde(default)]
    few: bool,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
struct Words {
    text: String,
    from: f64,
    to: f64,
}

/// What is written over the picture.
#[derive(Debug, Clone, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
struct Show {
    names: bool,
    speed: bool,
    running: bool,
    #[serde(skip_serializing_if = "String::is_empty")]
    frame: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    fade: Option<[f64; 2]>,
    words: Vec<Words>,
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
    #[serde(default)]
    beats: Vec<f64>,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    route: Vec<Stop>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    sound: Option<Sound>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    bass: Option<Bass>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    rise: Option<Rise>,
    /// One for each section, or none.
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    looks: Vec<Look>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    show: Option<Show>,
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

/// Base64 of whole rows of so many bytes.
fn rows(text: &str, long: usize) -> bool {
    let bytes = text.as_bytes();
    let end = bytes.iter().rev().take(2).take_while(|b| **b == b'=').count();
    let body = &bytes[..bytes.len() - end];
    bytes.len() <= MAX_ROWS
        && bytes.len().is_multiple_of(4)
        && (bytes.len() / 4 * 3 - end).is_multiple_of(long)
        && body.iter().all(|b| b.is_ascii_alphanumeric() || matches!(b, b'+' | b'/'))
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
        self.beats.retain(|t| inside(*t));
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
            self.beats.len(),
            self.route.len(),
            self.looks.len(),
            self.show.as_ref().map_or(0, |s| s.words.len()),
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
            && self.big.iter().all(|(_, s)| share(*s))
            && self.beats.iter().all(|t| t.is_finite())
            && self.beats.windows(2).all(|w| w[1] > w[0])
            && self.route.iter().all(|r| {
                let name = |n: &Option<String>| n.as_deref().is_none_or(word);
                time(r.at)
                    && r.to.is_none_or(|t| time(t) && t >= r.at)
                    && [r.gap, r.fall].into_iter().flatten().all(time)
                    && r.turn.is_none_or(|t| t.abs() == 1.0)
                    && ![r.rings, r.float, r.sun].contains(&Some(false)) // That it is there says yes.
                    && (r.float.is_none() || r.to.is_some())
                    && (r.body.is_some() || r.float.is_some() || r.sun.is_some())
                    && name(&r.body)
                    && name(&r.moon)
                    && r.out.iter().flatten().all(|(n, t)| word(n) && time(*t))
            })
            && self.sound.as_ref().is_none_or(|s| s.rate == 60 && s.lanes == 16 && rows(&s.rows, 16))
            && self.bass.as_ref().is_none_or(|b| b.rate == 100 && rows(&b.rows, 2))
            && self.rise.as_ref().is_none_or(|r| r.per_beat == 8 && r.wide == 64 && rows(&r.rows, 64))
            && (self.looks.is_empty() || self.looks.len() == self.sections.len())
            && self
                .looks
                .iter()
                .all(|l| [l.line, l.bass, l.kick, l.snare, l.hat, l.high].iter().flatten().all(|c| share(*c)))
            && self.show.as_ref().is_none_or(|s| {
                word(&s.frame)
                    && s.fade.iter().flatten().all(|f| (0.0..=600.0).contains(f))
                    && s.words.iter().all(|w| w.text.len() <= MAX_LINE && time(w.from) && time(w.to) && w.to >= w.from)
            });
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

    /// What the painted ride adds: a route, the sound, the bass, the ground, colors and words.
    fn painted() -> String {
        let color = "[1,0.5,0]";
        let look = ["line", "bass", "kick", "snare", "hat", "high"].map(|k| format!(r#""{k}":{color}"#)).join(",");
        MAP.replace(
            r#""big":[[4,1]]"#,
            &format!(
                r#""big":[[4,1]],"route":[{{"at":2,"to":4,"body":"Saturn","moon":"Rhea","turn":-1}},{{"at":8,"sun":true,"out":{{"Venus":9}}}}],
                "sound":{{"rate":60,"lanes":16,"rows":"{}"}},"bass":{{"rate":100,"rows":"MMg0yA=="}},"rise":{{"per_beat":8,"wide":64,"rows":"{}=="}},
                "looks":[{{{look},"few":true}}],
                "show":{{"names":true,"frame":"plain","fade":[1,2],"words":[{{"text":"Hello","from":1,"to":2}}]}}"#,
                "A".repeat(64),
                "A".repeat(86)
            ),
        )
    }

    #[test]
    fn passes_on_what_the_painted_ride_needs() {
        let song = parse(&painted(), 10.0).unwrap().remove(0);
        let copy = serde_json::to_string(&song.map).unwrap();
        assert_eq!(serde_json::from_str::<Map>(&copy).unwrap(), song.map);
        assert_eq!((song.map.route.len(), song.map.beats.len(), song.map.looks.len()), (2, 2, 1));
        assert!(copy.contains(r#""rows":"MMg0yA==""#) && copy.contains("Hello") && copy.contains("Venus"));
        // What the map leaves out, the copy leaves out too.
        let plain = serde_json::to_string(&parse(MAP, 10.0).unwrap()[0].map).unwrap();
        assert!(["route", "sound", "bass", "looks", "show"].iter().all(|k| !plain.contains(&format!(r#""{k}":"#))));
    }

    #[test]
    fn refuses_a_painted_ride_that_does_not_fit() {
        for (from, to) in [
            (r#""turn":-1"#, r#""turn":7"#),
            (r#""to":4,"body""#, r#""to":1,"body""#),
            (r#""at":8,"sun":true"#, r#""at":8"#),
            (r#""sun":true"#, r#""sun":true,"rings":false"#),
            (r#""Venus":9"#, r#""Venus":900"#),
            ("MMg0yA==", "MMg0yA="),
            ("MMg0yA==", "MM\\u0000g0y=="),
            ("MMg0yA==", "MMg0"),
            (r#""lanes":16"#, r#""lanes":8"#),
            (r#""wide":64"#, r#""wide":1"#),
            (r#""kick":[1,0.5,0]"#, r#""kick":[1,0.5,3]"#),
            (r#""fade":[1,2]"#, r#""fade":[1,-2]"#),
            (r#""from":1,"to":2"#, r#""from":1,"to":200"#),
            (r#""beats":[0,1]"#, r#""beats":[1,1]"#),
        ] {
            let text = painted();
            assert!(text.contains(from), "{from}");
            assert!(parse(&text.replace(from, to), 10.0).is_err(), "{to}");
        }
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
