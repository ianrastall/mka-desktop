//! Cue data: what is in the music, for a canvas to draw.
//!
//! The file is JSON, version 1: see `docs/sophia-file.md`. Version 0 was the draft and reads the same.
//! It is either one song's map, or a list of songs with the second of the
//! recording at which each begins:
//!
//! ```json
//! {"format": "mka-cues", "version": 1, "duration": 2834.2,
//!  "songs": [{"start": 0.0, "map": {"title": "…", "length": 259.9, "measures": [], …}}]}
//! ```
//!
//! It is attached to the album, as in a `.sofi` or legacy `.strophe` file, or lies beside it as `<album>.cues.json`.
//! Such files come from strangers. Everything is checked here, and the canvas
//! is given a fresh copy holding only what was understood.

use std::collections::BTreeMap;
use std::io::Read;
use std::path::{Path, PathBuf};

use serde::{Deserialize, Serialize};

use crate::matroska::{self, MAX_CUE_BYTES};

const MAX_ENTRIES: usize = 200_000;
const MAX_SONGS: usize = 1_000;
const MAX_WORD: usize = 64;
const MAX_LENGTH: f64 = 36_000.0;
/// A song shorter than this gets no picture.
const MIN_LENGTH: f64 = 5.0;
/// Beats and sections closer or shorter than this are a mistake.
const CLOSEST: f64 = 0.05;
const SHORTEST_SECTION: f64 = 0.2;
const MAX_LINE: usize = 1_000;
const MAX_ROWS: usize = 24 * 1024 * 1024;
/// Cues fit one recording only. Another edition is off by more than this.
const SAME_RECORDING: f64 = 0.5;

// Enforce limits while decoding. A small JSON value can become a large Rust object.
fn bounded<'de, D, T, const LIMIT: usize>(decoder: D) -> Result<Vec<T>, D::Error>
where
    D: serde::Deserializer<'de>,
    T: Deserialize<'de>,
{
    use serde::de::{Error, IgnoredAny, SeqAccess, Visitor};
    struct List<T, const LIMIT: usize>(std::marker::PhantomData<T>);
    impl<'de, T: Deserialize<'de>, const LIMIT: usize> Visitor<'de> for List<T, LIMIT> {
        type Value = Vec<T>;

        fn expecting(&self, f: &mut std::fmt::Formatter) -> std::fmt::Result {
            write!(f, "a list of at most {LIMIT} entries")
        }

        fn visit_seq<A: SeqAccess<'de>>(self, mut items: A) -> Result<Vec<T>, A::Error> {
            let mut result = Vec::new();
            while result.len() < LIMIT {
                let Some(item) = items.next_element()? else { return Ok(result) };
                result.push(item);
            }
            if items.next_element::<IgnoredAny>()?.is_some() {
                return Err(A::Error::invalid_length(LIMIT + 1, &self));
            }
            Ok(result)
        }
    }
    decoder.deserialize_seq(List::<T, LIMIT>(std::marker::PhantomData))
}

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
    #[serde(deserialize_with = "bounded::<_, _, MAX_ENTRIES>")]
    words: Vec<Words>,
}

/// The frequency bars along the bottom: how high each is, a byte each, as base64.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
struct Bars {
    rate: u32,
    lanes: u32,
    rows: String,
}

/// Ten colors for the ten parts of the tube, and the pattern of its wall.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
struct CityLook {
    #[serde(default)]
    wall: String,
    tones: [Color; 10],
}

/// What Tube City is told about a song. It works out for itself what is left out.
#[derive(Debug, Clone, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
struct City {
    #[serde(skip_serializing_if = "Vec::is_empty")]
    #[serde(deserialize_with = "bounded::<_, _, 4>")]
    looks: Vec<CityLook>,
    /// From when, and which of the looks.
    #[serde(skip_serializing_if = "Vec::is_empty")]
    #[serde(deserialize_with = "bounded::<_, _, MAX_ENTRIES>")]
    when: Vec<(f64, u32)>,
    #[serde(skip_serializing_if = "Vec::is_empty")]
    #[serde(deserialize_with = "bounded::<_, _, MAX_ENTRIES>")]
    tints: Vec<Color>,
    #[serde(skip_serializing_if = "Option::is_none")]
    depth: Option<f64>,
    #[serde(skip_serializing_if = "Option::is_none")]
    turn: Option<f64>,
    /// From, to, and how many degrees a second the sections that begin there take us round the tube.
    #[serde(skip_serializing_if = "Vec::is_empty")]
    #[serde(deserialize_with = "bounded::<_, _, MAX_ENTRIES>")]
    spin: Vec<(f64, f64, f64)>,
    #[serde(skip_serializing_if = "Option::is_none")]
    low: Option<f64>,
    /// From when, and how many times the first speed.
    #[serde(skip_serializing_if = "Vec::is_empty")]
    #[serde(deserialize_with = "bounded::<_, _, MAX_ENTRIES>")]
    speed: Vec<(f64, f64)>,
    /// Which of the ten colors each big moment brings.
    #[serde(skip_serializing_if = "Vec::is_empty")]
    #[serde(deserialize_with = "bounded::<_, _, MAX_ENTRIES>")]
    floods: Vec<u32>,
    /// From, to, and how much of the light stays.
    #[serde(skip_serializing_if = "Vec::is_empty")]
    #[serde(deserialize_with = "bounded::<_, _, MAX_ENTRIES>")]
    calm: Vec<(f64, f64, f64)>,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
struct Map {
    #[serde(default)]
    title: String,
    length: f64,
    /// Which canvas the song wants. Without one, or with one that is not known, it is the solar system.
    #[serde(default, skip_serializing_if = "String::is_empty")]
    canvas: String,
    #[serde(default)]
    #[serde(deserialize_with = "bounded::<_, _, MAX_ENTRIES>")]
    measures: Vec<f64>,
    #[serde(default)]
    #[serde(deserialize_with = "bounded::<_, _, MAX_ENTRIES>")]
    sections: Vec<Section>,
    /// Time, kind, strength.
    #[serde(default)]
    #[serde(deserialize_with = "bounded::<_, _, MAX_ENTRIES>")]
    drums: Vec<(f64, String, f64)>,
    /// Time, length, pitch, strength, instrument.
    #[serde(default)]
    #[serde(deserialize_with = "bounded::<_, _, MAX_ENTRIES>")]
    notes: Vec<(f64, f64, f64, f64, String)>,
    /// From, to.
    #[serde(default)]
    #[serde(deserialize_with = "bounded::<_, _, MAX_ENTRIES>")]
    voice: Vec<(f64, f64)>,
    /// Time, strength.
    #[serde(default)]
    #[serde(deserialize_with = "bounded::<_, _, MAX_ENTRIES>")]
    big: Vec<(f64, f64)>,
    #[serde(default)]
    #[serde(deserialize_with = "bounded::<_, _, MAX_ENTRIES>")]
    beats: Vec<f64>,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    #[serde(deserialize_with = "bounded::<_, _, MAX_ENTRIES>")]
    route: Vec<Stop>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    sound: Option<Sound>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    bass: Option<Bass>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    rise: Option<Rise>,
    /// One for each section, or none.
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    #[serde(deserialize_with = "bounded::<_, _, MAX_ENTRIES>")]
    looks: Vec<Look>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    show: Option<Show>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    bars: Option<Bars>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    city: Option<City>,
}

#[derive(Deserialize)]
struct Song {
    #[serde(default)]
    start: f64,
    map: Map,
}

#[derive(Deserialize)]
struct Album {
    #[serde(default)]
    duration: Option<f64>,
    #[serde(deserialize_with = "bounded::<_, _, MAX_SONGS>")]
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

impl City {
    fn good(&self, time: impl Fn(f64) -> bool) -> bool {
        let share = |s: f64| (0.0..=1.0).contains(&s);
        let some = |v: Option<f64>| v.is_none_or(|v| (0.1..=4.0).contains(&v));
        self.looks.len() <= 4
            && self.looks.iter().all(|l| l.wall.len() <= MAX_WORD && l.tones.iter().flatten().all(|c| share(*c)))
            && self.when.iter().all(|(t, k)| time(*t) && (*k as usize) < self.looks.len())
            && self.when.windows(2).all(|w| w[1].0 > w[0].0)
            && self.tints.iter().flatten().all(|c| share(*c))
            && [self.depth, self.turn, self.low].into_iter().all(some)
            && self.speed.iter().all(|(t, v)| time(*t) && (1.0..=4.0).contains(v))
            && self.speed.windows(2).all(|w| w[1].0 > w[0].0)
            && self.floods.iter().all(|k| *k < 10)
            && self.spin.iter().all(|(a, b, d)| time(*a) && time(*b) && b >= a && (0.0..=45.0).contains(d))
            && self.calm.iter().all(|(a, b, s)| time(*a) && time(*b) && b >= a && share(*s))
    }
}

impl Map {
    /// Puts everything in order and into the song. The canvases count on that. What lies outside, such as
    /// measures counted past the end, is left out.
    fn trim(&mut self) {
        let end = self.length;
        let near = |t: f64| (-1.0..=end + 1.0).contains(&t);
        let inside = |t: f64| t.clamp(0.0, end);
        for times in [&mut self.measures, &mut self.beats] {
            times.retain(|t| (-CLOSEST..=end).contains(t));
            times.iter_mut().for_each(|t| *t = inside(*t));
            times.sort_by(f64::total_cmp);
            times.dedup_by(|later, earlier| *later - *earlier < CLOSEST);
        }
        self.drums.retain(|d| near(d.0));
        self.drums.iter_mut().for_each(|d| d.0 = inside(d.0));
        self.notes.retain(|n| near(n.0));
        self.notes.iter_mut().for_each(|n| n.0 = inside(n.0));
        self.big.retain(|b| near(b.0));
        self.big.iter_mut().for_each(|b| b.0 = inside(b.0));
        self.voice.iter_mut().for_each(|v| *v = (inside(v.0), inside(v.1)));

        // Each section with its look. One begins where the one before it ends, or later.
        let mut looks = std::mem::take(&mut self.looks).into_iter();
        let mut sections: Vec<_> = std::mem::take(&mut self.sections).into_iter().map(|s| (s, looks.next())).collect();
        sections.sort_by(|a, b| a.0.start.total_cmp(&b.0.start));
        let mut from = 0.0;
        for (mut section, look) in sections {
            section.start = inside(section.start).max(from);
            section.end = inside(section.end);
            if section.end - section.start >= SHORTEST_SECTION {
                from = section.end;
                self.sections.push(section);
                self.looks.extend(look);
            }
        }
    }

    fn check(&self) -> Result<(), String> {
        if !(self.length > 0.0 && self.length <= MAX_LENGTH) {
            return Err("a song has no usable length".into());
        }
        if self.title.len() > 4096 {
            return Err("a song title is too long".into());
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
            && word(&self.canvas)
            && self.bars.as_ref().is_none_or(|b| b.rate == 30 && b.lanes == 96 && rows(&b.rows, 96))
            && self.city.as_ref().is_none_or(|c| c.good(time))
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

/// What is wrong, for the person who opens the album, and where, for the one who made it.
fn reason(error: &serde_json::Error) -> String {
    if error.is_data() {
        format!("something in it is not as expected: {error}")
    } else {
        "it is damaged, or is something else".into()
    }
}

fn parse(text: &str, duration: f64) -> Result<Vec<Song>, String> {
    let text = text.trim_start_matches('\u{feff}');
    #[derive(Deserialize)]
    struct Kind {
        format: Option<String>,
    }
    let kind: Kind = serde_json::from_str(text).map_err(|_| "it is damaged, or is something else")?;
    let mut songs = if kind.format.is_some() {
        #[derive(Deserialize)]
        struct Version {
            format: String,
            version: u32,
        }
        // First of all, as another version may look different.
        let made: Version = serde_json::from_str(text).map_err(|e| reason(&e))?;
        if made.format != "mka-cues" {
            return Err("it is something else".into());
        }
        if made.version > 1 {
            return Err("it was made for a newer version of Sophia".into());
        }
        let album: Album = serde_json::from_str(text).map_err(|e| reason(&e))?;
        if album.duration.is_some_and(|d| duration > 0.0 && (d - duration).abs() > SAME_RECORDING) {
            return Err("it was made for another recording".into());
        }
        album.songs
    } else {
        vec![Song { start: 0.0, map: serde_json::from_str(text).map_err(|e| reason(&e))? }]
    };
    songs.sort_by(|a, b| a.start.total_cmp(&b.start));
    for song in &mut songs {
        song.map.check()?;
        song.map.trim();
        if !(0.0..=1e6).contains(&song.start) {
            return Err("a song starts outside the recording".into());
        }
        if duration > 0.0 && song.start + song.map.length > duration + 1.0 {
            return Err("it was made for another recording".into());
        }
    }
    songs.retain(|s| s.map.length >= MIN_LENGTH);
    if songs.is_empty() {
        return Err("it holds no usable songs".into());
    }
    if songs.windows(2).any(|w| w[0].start + w[0].map.length > w[1].start + 1.0) {
        return Err("two songs overlap".into());
    }
    Ok(songs)
}

fn text_of(data: Vec<u8>) -> Result<String, String> {
    String::from_utf8(data).map_err(|_| "it is damaged, or is something else".into())
}

// Metadata can be stale if the file changes while we read it.
fn read_sidecar(input: impl Read, limit: u64) -> Result<String, String> {
    let mut data = Vec::new();
    input.take(limit + 1).read_to_end(&mut data).map_err(|e| format!("it cannot be read: {e}"))?;
    if data.len() as u64 > limit {
        return Err("it is too large".into());
    }
    text_of(data)
}

fn find(album: &Path) -> Result<Option<String>, String> {
    let beside = album.with_extension("cues.json");
    if let Ok(info) = std::fs::metadata(&beside)
        && info.is_file()
    {
        if info.len() > MAX_CUE_BYTES {
            return Err("it is too large".into());
        }
        let file = std::fs::File::open(&beside).map_err(|e| format!("it cannot be read: {e}"))?;
        return read_sidecar(file, MAX_CUE_BYTES).map(Some);
    }
    // A file that is not Matroska has no attachments, which is no error.
    let Some(attached) = matroska::read_cues(album) else { return Ok(None) };
    if attached.data.is_empty() {
        return Err(if attached.size > 0 { "it is too large" } else { "it is empty" }.into());
    }
    text_of(attached.data).map(Some)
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
    fn sidecar_stops_after_the_first_excess_byte() {
        assert_eq!(read_sidecar(&b"abc"[..], 3).unwrap(), "abc");
        let mut input = &b"abcdef"[..];
        assert_eq!(read_sidecar(&mut input, 3).unwrap_err(), "it is too large");
        assert_eq!(input, b"ef");
    }

    #[test]
    fn limits_lists_during_decoding() {
        let song = r#"{"map":{"length":10}}"#;
        let full = vec![song; MAX_SONGS].join(",");
        assert!(serde_json::from_str::<Album>(&album(&full)).is_ok());
        assert!(parse(&album(&format!("{full},{song}")), 100.0).is_err());
        let too_many = "0,".repeat(MAX_ENTRIES);
        let map = format!(r#"{{"length":10,"measures":[{too_many}0]}}"#);
        assert!(parse(&map, 10.0).is_err());
        assert!(parse(&MAP.replace("One", &"x".repeat(4097)), 10.0).is_err());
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

    /// What Tube City adds.
    fn tube() -> String {
        let tones = ["[1,0.5,0]"; 10].join(",");
        MAP.replace(
            r#""big":[[4,1]]"#,
            &format!(
                r#""big":[[4,1]],"canvas":"tube_city","bars":{{"rate":30,"lanes":96,"rows":"{}"}},
                "city":{{"looks":[{{"wall":"waves","tones":[{tones}]}}],"when":[[5,0]],"tints":[[1,0.5,0.2]],"depth":0.9,"low":1.5,"spin":[[4,9,25]],
                "speed":[[0,1.5],[4,3.5]],"floods":[3],"calm":[[2,3,0.6]]}}"#,
                "A".repeat(128)
            ),
        )
    }

    #[test]
    fn passes_on_the_canvas_and_what_tube_city_needs() {
        let song = parse(&tube(), 10.0).unwrap().remove(0);
        let copy = serde_json::to_string(&song.map).unwrap();
        assert_eq!(serde_json::from_str::<Map>(&copy).unwrap(), song.map);
        assert!(copy.contains(r#""canvas":"tube_city""#) && copy.contains("waves") && !copy.contains(r#""turn":"#));
        let plain = serde_json::to_string(&parse(MAP, 10.0).unwrap()[0].map).unwrap();
        assert!(["canvas", "bars", "city"].iter().all(|k| !plain.contains(&format!(r#""{k}":"#))));
    }

    #[test]
    fn refuses_a_tube_city_that_does_not_fit() {
        for (from, to) in [
            (r#""canvas":"tube_city""#, r#""canvas":7"#),
            (r#""lanes":96"#, r#""lanes":95"#),
            (r#""rate":30"#, r#""rate":3000"#),
            (r#""tones":[[1,0.5,0],"#, r#""tones":["#),
            (r#""tones":[[1,0.5,0],"#, r#""tones":[[1,0.5,7],"#),
            (r#""when":[[5,0]]"#, r#""when":[[5,1]]"#),
            (r#""when":[[5,0]]"#, r#""when":[[500,0]]"#),
            (r#""depth":0.9"#, r#""depth":0"#),
            (r#"[4,9,25]"#, r#"[9,4,25]"#),
            (r#"[4,9,25]"#, r#"[4,9,-25]"#),
            (r#"[4,9,25]"#, r#"[4,9,250]"#),
            (r#"[4,9,25]"#, r#"[4,900,25]"#),
            (r#"[4,3.5]"#, r#"[4,35]"#),
            (r#"[4,3.5]"#, r#"[0,3.5]"#),
            (r#""floods":[3]"#, r#""floods":[10]"#),
            (r#""floods":[3]"#, r#""floods":[-1]"#),
            (r#"[2,3,0.6]"#, r#"[3,2,0.6]"#),
        ] {
            let text = tube();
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
    fn puts_what_is_in_a_song_in_order() {
        let look = |red: &str| {
            let color = format!("[{red},0,0]");
            let look = ["line", "bass", "kick", "snare", "hat", "high"].map(|k| format!(r#""{k}":{color}"#)).join(",");
            format!("{{{look}}}")
        };
        let text = format!(
            r#"{{"length":10,"measures":[4,-0.5,2,2.01,11],"beats":[-0.01,0.02,3],"drums":[[-0.5,"kick",1],[10.5,"kick",1]],
            "sections":[{{"start":4,"end":9,"intensity":0.4}},{{"start":-1,"end":5,"intensity":0.3}},{{"start":8,"end":9.1,"intensity":0.2}}],
            "looks":[{},{},{}]}}"#,
            look("0.4"),
            look("0.3"),
            look("0.2")
        );
        let map = parse(&text, 10.0).unwrap().remove(0).map;
        assert_eq!((map.measures, map.beats), (vec![2.0, 4.0], vec![0.0, 3.0]));
        assert_eq!(map.drums.iter().map(|d| d.0).collect::<Vec<_>>(), [0.0, 10.0]);
        assert_eq!(map.sections.iter().map(|s| (s.start, s.end)).collect::<Vec<_>>(), [(0.0, 5.0), (5.0, 9.0)]);
        assert_eq!(map.looks.iter().map(|l| l.line[0]).collect::<Vec<_>>(), [0.3, 0.4]);
    }

    #[test]
    fn a_song_of_a_few_seconds_gets_no_picture() {
        let short = MAP.replace(r#""length":10.0"#, r#""length":4.0"#).replace(r#""end":10"#, r#""end":4"#);
        let songs = parse(&album(&format!(r#"{{"start":0,"map":{short}}},{{"start":5,"map":{MAP}}}"#)), 100.0).unwrap();
        assert_eq!(songs.iter().map(|s| s.start).collect::<Vec<_>>(), [5.0]);
        assert!(parse(&short, 10.0).is_err());
    }

    #[test]
    fn refuses_what_does_not_fit() {
        assert!(parse(&format!("\u{feff}{MAP}"), 10.0).is_ok());
        assert!(parse(MAP, 6.0).is_err_and(|e| e.contains("another recording")));
        let one = album(&format!(r#"{{"start":0,"map":{MAP}}}"#));
        assert!(parse(&one, 100.0).is_ok());
        assert!(parse(&one, 104.0).is_err_and(|e| e.contains("another recording")));
        assert!(parse(&one.replace(r#""version":0"#, r#""version":2"#), 100.0).is_err());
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
