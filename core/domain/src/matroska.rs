//! Reads what the engine does not expose from a Matroska file: the title
//! (Segment/Info/Title), for naming an album that is not open, and the
//! attached files (cover art and text notes such as `show-notes.txt`).
//!
//! Only the top-level elements are walked. Attachments are found through the
//! SeekHead when it points at them, so a file that stores them after its
//! clusters is read without scanning the audio; otherwise the walk skips
//! clusters by their sizes until the attachments or the end of the segment.

use std::fs::File;
use std::io::{BufReader, Read, Seek, SeekFrom};
use std::path::Path;

const EBML_HEADER: u32 = 0x1A45_DFA3;
const SEGMENT: u32 = 0x1853_8067;
const SEEK_HEAD: u32 = 0x114D_9B74;
const SEEK: u32 = 0x4DBB;
const SEEK_ID: u32 = 0x53AB;
const SEEK_POSITION: u32 = 0x53AC;
const INFO: u32 = 0x1549_A966;
const TIMESTAMP_SCALE: u32 = 0x002A_D7B1;
const CLUSTER: u32 = 0x1F43_B675;
const TITLE: u32 = 0x7BA9;
const ATTACHMENTS: u32 = 0x1941_A469;
const ATTACHED_FILE: u32 = 0x61A7;
const FILE_NAME: u32 = 0x466E;
const FILE_MIME_TYPE: u32 = 0x4660;
const FILE_DESCRIPTION: u32 = 0x467E;
const FILE_DATA: u32 = 0x465C;
const CHAPTERS: u32 = 0x1043_A770;
const TAGS: u32 = 0x1254_C367;
const CUES: u32 = 0x1C53_BB6B;
const TRACKS: u32 = 0x1654_AE6B;

const MAX_TITLE_BYTES: u64 = 4096;
const MAX_TITLE_SCAN_BYTES: u64 = 16 * 1024 * 1024;
const MAX_STRING_BYTES: u64 = 64 * 1024;
/// Attached files larger than this are listed without their contents.
pub const MAX_ATTACHMENT_BYTES: u64 = 32 * 1024 * 1024;
/// Cue data takes about 17 MB for an hour of music.
pub const MAX_CUE_BYTES: u64 = 192 * 1024 * 1024;
/// Top-level elements visited in a linear walk before giving up.
const MAX_TOP_LEVEL_ELEMENTS: usize = 20_000;

fn byte(stream: &mut impl Read) -> Option<u8> {
    let mut b = [0u8; 1];
    stream.read_exact(&mut b).ok().map(|()| b[0])
}

/// An element's id and data size; a `None` size means unknown.
fn read_element(stream: &mut impl Read) -> Option<(u32, Option<u64>)> {
    let first = byte(stream).filter(|&b| b != 0)?;
    let id_length = first.leading_zeros() + 1;
    if id_length > 4 {
        return None;
    }
    let mut id = u32::from(first);
    for _ in 1..id_length {
        id = (id << 8) | u32::from(byte(stream)?);
    }

    let first = byte(stream).filter(|&b| b != 0)?;
    let size_length = first.leading_zeros() + 1;
    let mask = (0xFFu16 >> size_length) as u8;
    let mut value = u64::from(first & mask);
    let mut all_ones = first & mask == mask;
    for _ in 1..size_length {
        let next = byte(stream)?;
        value = (value << 8) | u64::from(next);
        all_ones &= next == 0xFF;
    }
    Some((id, (!all_ones).then_some(value)))
}

fn skip(stream: &mut impl Seek, size: u64) -> Option<()> {
    stream.seek(SeekFrom::Current(i64::try_from(size).ok()?)).ok().map(drop)
}

fn read_bytes(stream: &mut impl Read, size: u64, limit: u64) -> Option<Vec<u8>> {
    if size > limit {
        return None;
    }
    let mut data = vec![0u8; usize::try_from(size).ok()?];
    stream.read_exact(&mut data).ok()?;
    Some(data)
}

fn read_string(stream: &mut impl Read, size: u64) -> Option<String> {
    let data = read_bytes(stream, size, MAX_STRING_BYTES)?;
    Some(String::from_utf8_lossy(&data).trim_end_matches('\0').trim().to_owned())
}

fn read_uint(stream: &mut impl Read, size: u64) -> Option<u64> {
    if size > 8 {
        return None;
    }
    let data = read_bytes(stream, size, 8)?;
    Some(data.iter().fold(0u64, |v, &b| (v << 8) | u64::from(b)))
}

/// The file opened past the EBML header and positioned at the segment's data,
/// with the offset of that data (SeekHead positions are relative to it) and its end.
fn open_segment(path: &Path) -> Option<(BufReader<File>, u64, Option<u64>)> {
    let mut file = BufReader::with_capacity(64 * 1024, File::open(path).ok()?);
    let (id, size) = read_element(&mut file)?;
    if id != EBML_HEADER {
        return None;
    }
    skip(&mut file, size?)?;
    let (id, size) = read_element(&mut file)?;
    if id != SEGMENT {
        return None;
    }
    let start = file.stream_position().ok()?;
    Some((file, start, size.map(|s| start + s)))
}

/// The title, or `None` if the file has none, is not Matroska or cannot be read.
pub fn read_title(path: &Path) -> Option<String> {
    let (mut file, _, _) = open_segment(path)?;
    while file.stream_position().ok()? < MAX_TITLE_SCAN_BYTES {
        let (id, size) = read_element(&mut file)?;
        let size = size?;
        if id == CLUSTER {
            return None;
        }
        if id != INFO {
            skip(&mut file, size)?;
            continue;
        }
        let end = file.stream_position().ok()? + size;
        while file.stream_position().ok()? < end {
            let (id, size) = read_element(&mut file)?;
            let size = size?;
            if id != TITLE {
                skip(&mut file, size)?;
                continue;
            }
            if size > MAX_TITLE_BYTES {
                return None;
            }
            let title = read_string(&mut file, size)?;
            return (!title.is_empty()).then_some(title);
        }
        return None;
    }
    None
}

/// A file attached to the Matroska segment.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct Attachment {
    pub name: String,
    pub mime: String,
    pub description: String,
    pub size: u64,
    /// Empty when the file is too large, or is cue data and was not asked for.
    pub data: Vec<u8>,
}

impl Attachment {
    fn extension(&self) -> String {
        Path::new(&self.name).extension().map(|e| e.to_string_lossy().to_lowercase()).unwrap_or_default()
    }

    /// Plain text meant to be read: notes, info files, cue sheets.
    pub fn is_text(&self) -> bool {
        let mime = self.mime.to_ascii_lowercase();
        (mime.starts_with("text/") && mime != "text/html")
            || matches!(self.extension().as_str(), "txt" | "nfo" | "md" | "log" | "cue")
    }

    pub fn is_lyrics(&self) -> bool {
        let filename = self.name.rsplit(['/', '\\']).next().unwrap_or_default();
        let name = filename.to_ascii_lowercase();
        name.ends_with(".lrc") || name == "lyrics.txt" || name.ends_with(".lyrics.txt")
    }

    /// What a canvas draws from: see `maps.rs`.
    pub fn is_cues(&self) -> bool {
        let name = self.name.to_ascii_lowercase();
        name == "cues.json" || name.ends_with(".cues.json")
    }

    /// An image the shell can show.
    pub fn is_image(&self) -> bool {
        let mime = self.mime.to_ascii_lowercase();
        matches!(mime.as_str(), "image/jpeg" | "image/jpg" | "image/png" | "image/bmp" | "image/gif")
            || matches!(self.extension().as_str(), "jpg" | "jpeg" | "png" | "bmp" | "gif")
    }
}

fn read_attached_file(file: &mut BufReader<File>, end: u64, cues: bool) -> Option<Attachment> {
    let mut attachment = Attachment::default();
    while file.stream_position().ok()? < end {
        let (id, size) = read_element(file)?;
        let size = size?;
        match id {
            FILE_NAME => attachment.name = read_string(file, size)?,
            FILE_MIME_TYPE => attachment.mime = read_string(file, size)?,
            FILE_DESCRIPTION => attachment.description = read_string(file, size)?,
            FILE_DATA => {
                attachment.size = size;
                let limit = match (attachment.is_cues(), cues) {
                    (true, true) => MAX_CUE_BYTES,
                    (false, false) => MAX_ATTACHMENT_BYTES,
                    _ => 0,
                };
                match read_bytes(file, size, limit) {
                    Some(data) => attachment.data = data,
                    None => skip(file, size)?,
                }
            }
            _ => skip(file, size)?,
        }
    }
    Some(attachment)
}

/// Reads an Attachments element whose data starts at the current position.
fn read_attachment_list(file: &mut BufReader<File>, size: u64, cues: bool) -> Option<Vec<Attachment>> {
    let end = file.stream_position().ok()? + size;
    let mut list = Vec::new();
    while file.stream_position().ok()? < end {
        let (id, size) = read_element(file)?;
        let size = size?;
        if id == ATTACHED_FILE {
            let item_end = file.stream_position().ok()? + size;
            if let Some(attachment) = read_attached_file(file, item_end, cues) {
                list.push(attachment);
            }
            file.seek(SeekFrom::Start(item_end)).ok()?;
        } else {
            skip(file, size)?;
        }
    }
    Some(list)
}

/// What a SeekHead points at, as positions relative to the segment data.
#[derive(Default)]
struct SeekTargets {
    attachments: Option<u64>,
    cues: Option<u64>,
    chapters: Option<u64>,
    tags: Option<u64>,
    /// A further SeekHead, which some muxers write at the end of the file.
    seek_head: Option<u64>,
}

fn read_seek_head(file: &mut BufReader<File>, size: u64) -> Option<SeekTargets> {
    let end = file.stream_position().ok()? + size;
    let mut targets = SeekTargets::default();
    while file.stream_position().ok()? < end {
        let (id, size) = read_element(file)?;
        let size = size?;
        if id != SEEK {
            skip(file, size)?;
            continue;
        }
        let seek_end = file.stream_position().ok()? + size;
        let (mut target, mut position) = (None, None);
        while file.stream_position().ok()? < seek_end {
            let (id, size) = read_element(file)?;
            let size = size?;
            match id {
                SEEK_ID => target = read_bytes(file, size, 4),
                SEEK_POSITION => position = read_uint(file, size),
                _ => skip(file, size)?,
            }
        }
        match target.as_deref() {
            Some(t) if t == ATTACHMENTS.to_be_bytes() => targets.attachments = position,
            Some(t) if t == CHAPTERS.to_be_bytes() => targets.chapters = position,
            Some(t) if t == TAGS.to_be_bytes() => targets.tags = position,
            Some(t) if t == CUES.to_be_bytes() => targets.cues = position,
            Some(t) if t == SEEK_HEAD.to_be_bytes() => targets.seek_head = position,
            _ => {}
        }
    }
    Some(targets)
}

/// Every attached file, in file order. A file with none, or that is not
/// Matroska, gives an empty list; a file that cannot be opened is an error.
/// Cue data is listed without its contents, as [`read_cues`] is there for it.
pub fn read_attachments(path: &Path) -> Result<Vec<Attachment>, String> {
    File::open(path).map_err(|e| format!("cannot open {}: {e}", path.display()))?;
    Ok(find_attachments(path, false).unwrap_or_default())
}

/// The attached cue data. Without contents it is too large.
pub fn read_cues(path: &Path) -> Option<Attachment> {
    find_attachments(path, true)?.into_iter().find(Attachment::is_cues)
}

/// Reads the element at `position` (relative to the segment data) if it is
/// one of `wanted`, returning its id and data size with the file positioned at its data.
fn element_at(file: &mut BufReader<File>, segment_start: u64, position: u64, wanted: u32) -> Option<u64> {
    file.seek(SeekFrom::Start(segment_start.checked_add(position)?)).ok()?;
    match read_element(file)? {
        (id, Some(size)) if id == wanted => Some(size),
        _ => None,
    }
}

// A chapter UID is not a track number. Join tags by UID and match
// chapter start times to the edition actually selected by the decoder.
pub fn chapter_tempos(path: &Path) -> Option<Vec<(f64, f64)>> {
    let (mut file, start, _) = open_segment(path)?;
    let mut targets = SeekTargets::default();
    for _ in 0..64 {
        let pos = file.stream_position().ok()? - start;
        let (id, size) = read_element(&mut file)?;
        if id == CLUSTER {
            break;
        }
        let size = size?;
        if id == SEEK_HEAD {
            let index = read_seek_head(&mut file, size)?;
            targets.chapters = targets.chapters.or(index.chapters);
            targets.tags = targets.tags.or(index.tags);
            targets.seek_head = index.seek_head;
        } else {
            if id == CHAPTERS {
                targets.chapters = Some(pos);
            }
            if id == TAGS {
                targets.tags = Some(pos);
            }
            skip(&mut file, size)?;
        }
        if targets.chapters.is_some() && targets.tags.is_some() {
            break;
        }
    }
    if (targets.tags.is_none() || targets.chapters.is_none())
        && let Some(position) = targets.seek_head
        && let Some(size) = element_at(&mut file, start, position, SEEK_HEAD)
        && let Some(index) = read_seek_head(&mut file, size)
    {
        targets.chapters = targets.chapters.or(index.chapters);
        targets.tags = targets.tags.or(index.tags);
    }
    let size = element_at(&mut file, start, targets.tags?, TAGS)?;
    let tags = read_bytes(&mut file, size, 8 * 1024 * 1024)?;
    let mut values = std::collections::HashMap::new();
    let uint = |mut data: &[u8]| {
        let n = data.len();
        read_uint(&mut data, n as u64)
    };
    for (_, tag) in ebml_elements(&tags).filter(|t| t.0 == 0x7373) {
        let mut ids = vec![];
        let mut bpm = None;
        for (id, field) in ebml_elements(tag) {
            if id == 0x63C0 {
                ids.extend(ebml_elements(field).filter(|t| t.0 == 0x63C4).filter_map(|t| uint(t.1)));
            } else if id == 0x67C8 {
                let mut parts = ebml_elements(field);
                if parts
                    .any(|(k, v)| k == 0x45A3 && (v.eq_ignore_ascii_case(b"BPM") || v.eq_ignore_ascii_case(b"TBPM")))
                {
                    bpm = ebml_elements(field)
                        .find(|t| t.0 == 0x4487)
                        .and_then(|t| std::str::from_utf8(t.1).ok()?.trim().parse::<f64>().ok())
                        .filter(|v| (40.0..=240.0).contains(v));
                }
            }
        }
        if let Some(value) = bpm {
            for uid in ids {
                values.insert(uid, value);
            }
        }
    }
    if values.is_empty() {
        return None;
    }
    let size = element_at(&mut file, start, targets.chapters?, CHAPTERS)?;
    let data = read_bytes(&mut file, size, 8 * 1024 * 1024)?;
    let mut results = vec![];
    for (_, edition) in ebml_elements(&data).filter(|t| t.0 == 0x45B9) {
        for (_, chapter) in ebml_elements(edition).filter(|t| t.0 == 0xB6) {
            let get = |id| ebml_elements(chapter).find(|t| t.0 == id).and_then(|t| uint(t.1));
            if let (Some(time), Some(bpm)) = (get(0x91), get(0x73C4).and_then(|uid| values.get(&uid))) {
                results.push((time as f64 * 1e-9, *bpm));
            }
        }
    }
    results.sort_by(|a, b| a.0.total_cmp(&b.0));
    Some(results)
}

fn find_attachments(path: &Path, cues: bool) -> Option<Vec<Attachment>> {
    let (mut file, segment_start, segment_end) = open_segment(path)?;
    let mut indexed = false;
    for _ in 0..MAX_TOP_LEVEL_ELEMENTS {
        let here = file.stream_position().ok()?;
        if segment_end.is_some_and(|end| here >= end) {
            return None;
        }
        let (id, size) = read_element(&mut file)?;
        match id {
            ATTACHMENTS => return read_attachment_list(&mut file, size?, cues),
            SEEK_HEAD if !indexed => {
                let size = size?;
                let resume = file.stream_position().ok()? + size;
                let mut targets = read_seek_head(&mut file, size)?;
                indexed = true;
                // Follow one chained SeekHead for an Attachments entry.
                if targets.attachments.is_none()
                    && let Some(position) = targets.seek_head
                    && let Some(size) = element_at(&mut file, segment_start, position, SEEK_HEAD)
                {
                    targets.attachments = read_seek_head(&mut file, size).and_then(|t| t.attachments);
                }
                if let Some(position) = targets.attachments
                    && let Some(size) = element_at(&mut file, segment_start, position, ATTACHMENTS)
                {
                    return read_attachment_list(&mut file, size, cues);
                }
                // A stale index: carry on with the walk.
                file.seek(SeekFrom::Start(resume)).ok()?;
            }
            // Muxers index their attachments. With an index that names none,
            // the audio is not scanned for them.
            CLUSTER if indexed => return None,
            _ => skip(&mut file, size?)?,
        }
    }
    None
}

#[derive(Debug)]
pub struct LyricCue {
    pub start: f64,
    pub end: f64,
    pub text: String,
    pub spans: Vec<LyricSpan>,
}

#[derive(Debug, PartialEq)]
pub struct LyricSpan {
    pub text: String,
    pub start: Option<f64>,
}

/// Reads indexed Matroska SubRip and ASS subtitle blocks without reading the audio.
/// mpv supplies live captions for tracks without a usable index.
pub fn read_lyric_cues(path: &Path, track: u64) -> Vec<LyricCue> {
    indexed_lyric_cues(path, track).unwrap_or_default()
}

fn indexed_lyric_cues(path: &Path, track: u64) -> Option<Vec<LyricCue>> {
    const CUE_POINT: u32 = 0xBB;
    const CUE_TIME: u32 = 0xB3;
    const CUE_TRACK_POSITIONS: u32 = 0xB7;
    const MAX_INDEX_BYTES: u64 = 32 * 1024 * 1024;

    let (mut file, segment_start, segment_end) = open_segment(path)?;
    let mut timestamp_scale = 1_000_000;
    let mut cue_position = None;
    let mut ass = false;
    while file.stream_position().ok()? < segment_end.unwrap_or(u64::MAX) {
        let (id, size) = read_element(&mut file)?;
        let size = size?;
        let end = file.stream_position().ok()?.checked_add(size)?;
        match id {
            SEEK_HEAD => cue_position = read_seek_head(&mut file, size)?.cues.or(cue_position),
            TRACKS => {
                let tracks = read_bytes(&mut file, size, MAX_INDEX_BYTES)?;
                ass = match lyric_codec(&tracks, track)? {
                    b"S_TEXT/ASS" | b"S_TEXT/SSA" => true,
                    b"S_TEXT/UTF8" => false,
                    _ => return None,
                };
            }
            INFO => {
                while file.stream_position().ok()? < end {
                    let (id, size) = read_element(&mut file)?;
                    let size = size?;
                    if id == TIMESTAMP_SCALE {
                        timestamp_scale = read_uint(&mut file, size)?;
                        break;
                    }
                    skip(&mut file, size)?;
                }
            }
            CLUSTER => break,
            _ => {}
        }
        file.seek(SeekFrom::Start(end)).ok()?;
    }
    let size = element_at(&mut file, segment_start, cue_position?, CUES)?;
    let index = read_bytes(&mut file, size, MAX_INDEX_BYTES)?;
    let mut cues = Vec::new();
    for (id, point) in ebml_elements(&index) {
        if id != CUE_POINT {
            continue;
        }
        let mut time = None;
        let mut position = None;
        for (id, data) in ebml_elements(point) {
            match id {
                CUE_TIME => time = read_uint(&mut &*data, data.len() as u64),
                CUE_TRACK_POSITIONS => {
                    let mut fields = [None; 4];
                    for (id, data) in ebml_elements(data) {
                        let slot = match id {
                            0xF7 => 0, // CueTrack
                            0xF1 => 1, // CueClusterPosition
                            0xF0 => 2, // CueRelativePosition
                            0xB2 => 3, // CueDuration
                            _ => continue,
                        };
                        fields[slot] = read_uint(&mut &*data, data.len() as u64);
                    }
                    if fields[0] == Some(track) {
                        position = Some((fields[1]?, fields[2].unwrap_or(0), fields[3]));
                    }
                }
                _ => {}
            }
        }
        let Some((cluster, offset, duration)) = position else { continue };
        let cluster_size = element_at(&mut file, segment_start, cluster, CLUSTER)?;
        if offset >= cluster_size {
            return None;
        }
        skip(&mut file, offset)?;
        let (payload, block_duration) = read_lyric_block(&mut file, track)?;
        let scale = timestamp_scale as f64 / 1_000_000_000.0;
        let start = time? as f64 * scale;
        let end = start + duration.or(block_duration)? as f64 * scale;
        let (text, spans) = if ass { ass_lyric(&payload)? } else { (payload, Vec::new()) };
        if end > start && !text.trim().is_empty() {
            cues.push(LyricCue { start, end, text, spans });
        }
    }
    cues.sort_by(|a, b| a.start.total_cmp(&b.start));
    Some(cues)
}

fn lyric_codec(tracks: &[u8], track: u64) -> Option<&[u8]> {
    for (id, entry) in ebml_elements(tracks) {
        if id != 0xAE {
            continue;
        }
        let mut number = None;
        let mut codec = None;
        for (id, data) in ebml_elements(entry) {
            match id {
                0xD7 => number = read_uint(&mut &*data, data.len() as u64),
                0x86 => codec = Some(data),
                _ => {}
            }
        }
        if number == Some(track) {
            return codec;
        }
    }
    None
}

fn ass_lyric(payload: &str) -> Option<(String, Vec<LyricSpan>)> {
    // The first eight fields are Matroska's dialogue metadata. Text can contain commas.
    let mut rest = payload.splitn(9, ',').nth(8)?;
    let mut spans: Vec<LyricSpan> = Vec::new();
    let mut elapsed = 0u64;
    let mut start = None;
    let mut drawing = false;
    loop {
        let override_block = rest.find('{').and_then(|open| {
            let close = open + rest[open..].find('}')?;
            Some((open, close))
        });
        let visible = override_block.map_or(rest, |(open, _)| &rest[..open]);
        if !drawing && !visible.is_empty() {
            let text = visible.replace("\\N", "\n").replace("\\n", " ").replace("\\h", "\u{a0}");
            match spans.last_mut() {
                Some(span) if span.start == start => span.text.push_str(&text),
                _ => spans.push(LyricSpan { text, start }),
            }
        }
        let Some((open, close)) = override_block else { break };
        for tag in rest[open + 1..close].split('\\').skip(1) {
            if let Some(at) = tag.strip_prefix("kt") {
                if let Ok(time) = at.trim().parse::<u32>() {
                    elapsed = u64::from(time);
                    start = Some(elapsed as f64 / 100.0);
                }
            } else if let Some(duration) = tag
                .strip_prefix("kf")
                .or_else(|| tag.strip_prefix("ko"))
                .or_else(|| tag.strip_prefix(['k', 'K']))
                .and_then(|value| value.trim().parse::<u32>().ok())
            {
                start = Some(elapsed as f64 / 100.0);
                elapsed += u64::from(duration);
            } else if let Some(mode) = tag.strip_prefix('p')
                && let Ok(mode) = mode.trim().parse::<u32>()
            {
                drawing = mode > 0;
            }
        }
        rest = &rest[close + 1..];
    }
    let text = spans.iter().map(|span| span.text.as_str()).collect();
    if spans.iter().all(|span| span.start.is_none()) {
        spans.clear();
    }
    Some((text, spans))
}

fn ebml_elements(mut bytes: &[u8]) -> impl Iterator<Item = (u32, &[u8])> {
    std::iter::from_fn(move || {
        let (id, size) = read_element(&mut bytes)?;
        let (data, remaining) = bytes.split_at_checked(usize::try_from(size?).ok()?)?;
        bytes = remaining;
        Some((id, data))
    })
}

fn read_lyric_block(file: &mut BufReader<File>, track: u64) -> Option<(String, Option<u64>)> {
    let (id, size) = read_element(file)?;
    let data = read_bytes(file, size?, MAX_STRING_BYTES)?;
    let (mut block, duration) = match id {
        0xA3 => (data.as_slice(), None), // SimpleBlock
        0xA0 => {
            // BlockGroup
            let mut block = None;
            let mut duration = None;
            for (id, data) in ebml_elements(&data) {
                match id {
                    0xA1 => block = Some(data),
                    0x9B => duration = read_uint(&mut &*data, data.len() as u64),
                    _ => {}
                }
            }
            (block?, duration)
        }
        _ => return None,
    };
    let first = byte(&mut block).filter(|b| *b != 0)?;
    let extra = first.leading_zeros();
    let mut number = u64::from(first & (0x7F >> extra));
    for _ in 0..extra {
        number = (number << 8) | u64::from(byte(&mut block)?);
    }
    let (header, payload) = block.split_at_checked(3)?;
    // Subtitle blocks have no lacing.
    if number != track || header[2] & 0x06 != 0 {
        return None;
    }
    let text = std::str::from_utf8(payload).ok()?.replace("\r\n", "\n").replace('\r', "\n");
    Some((text, duration))
}

/// Text from an attached file: UTF-8 or UTF-16 with a byte order mark, then
/// UTF-8, then Windows-1252, which older text files use. Line ends become `\n`.
pub fn decode_text(data: &[u8]) -> String {
    let text = if let Some(rest) = data.strip_prefix(&[0xEF, 0xBB, 0xBF]) {
        String::from_utf8_lossy(rest).into_owned()
    } else if let Some(rest) = data.strip_prefix(&[0xFF, 0xFE]) {
        let units: Vec<u16> = rest.as_chunks::<2>().0.iter().map(|c| u16::from_le_bytes(*c)).collect();
        String::from_utf16_lossy(&units)
    } else if let Some(rest) = data.strip_prefix(&[0xFE, 0xFF]) {
        let units: Vec<u16> = rest.as_chunks::<2>().0.iter().map(|c| u16::from_be_bytes(*c)).collect();
        String::from_utf16_lossy(&units)
    } else {
        match std::str::from_utf8(data) {
            Ok(text) => text.to_owned(),
            Err(_) => data.iter().map(|&b| windows_1252(b)).collect(),
        }
    };
    text.replace("\r\n", "\n").replace('\r', "\n").trim_end_matches(['\n', '\0', ' ']).to_owned()
}

fn windows_1252(b: u8) -> char {
    const HIGH: [char; 32] = [
        '\u{20AC}', '\u{FFFD}', '\u{201A}', '\u{0192}', '\u{201E}', '\u{2026}', '\u{2020}', '\u{2021}', '\u{02C6}',
        '\u{2030}', '\u{0160}', '\u{2039}', '\u{0152}', '\u{FFFD}', '\u{017D}', '\u{FFFD}', '\u{FFFD}', '\u{2018}',
        '\u{2019}', '\u{201C}', '\u{201D}', '\u{2022}', '\u{2013}', '\u{2014}', '\u{02DC}', '\u{2122}', '\u{0161}',
        '\u{203A}', '\u{0153}', '\u{FFFD}', '\u{017E}', '\u{0178}',
    ];
    match b {
        0x80..=0x9F => HIGH[usize::from(b - 0x80)],
        _ => char::from(b),
    }
}

/// The attachment to show as cover art: an image named like a front cover,
/// otherwise the first image.
pub fn cover(attachments: &[Attachment]) -> Option<&Attachment> {
    attachments.iter().filter(|a| a.is_image() && !a.data.is_empty()).min_by_key(|a| {
        let stem = Path::new(&a.name).file_stem().unwrap_or_default().to_string_lossy().to_ascii_lowercase();
        match stem.as_str() {
            "cover" | "front" => 0,
            _ if stem.contains("front") || stem.starts_with("folder") => 1,
            _ if stem.contains("cover") && !stem.contains("back") => 2,
            _ => 3,
        }
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn front_cover_wins_over_a_back_cover_listed_first() {
        let files = ["back-cover.jpg", "booklet.jpg", "cover.png"].map(|name| Attachment {
            name: name.to_owned(),
            data: vec![1],
            ..Default::default()
        });
        assert_eq!(cover(&files).unwrap().name, "cover.png");
    }

    #[test]
    fn ass_lyrics_keep_timing_and_visible_text() {
        let (text, spans) =
            ass_lyric(r"0,0,Default,,0,0,0,,Intro {\k25}sing, {\i1\kf30}the {\kt75\ko50}line\Nnow").unwrap();
        assert_eq!(text, "Intro sing, the line\nnow");
        assert_eq!(spans.iter().map(|span| span.start).collect::<Vec<_>>(), [None, Some(0.0), Some(0.25), Some(0.75)]);
        assert_eq!(
            ass_lyric(r"0,0,Default,,0,0,0,,{\p1}m 0 0 l 5 5{\p0\i1}Untimed").unwrap(),
            ("Untimed".to_owned(), Vec::new())
        );
    }

    /// An element with a size of any length (8-byte size field).
    fn element(id: &[u8], data: &[u8]) -> Vec<u8> {
        let mut out = id.to_vec();
        out.push(0x01);
        out.extend_from_slice(&(data.len() as u64).to_be_bytes()[1..]);
        out.extend_from_slice(data);
        out
    }

    fn header() -> Vec<u8> {
        element(&[0x1A, 0x45, 0xDF, 0xA3], &[0x42, 0x86, 0x81, 0x01])
    }

    fn attached(name: &str, mime: &str, data: &[u8]) -> Vec<u8> {
        let mut file = element(&[0x46, 0x6E], name.as_bytes());
        file.extend(element(&[0x46, 0x60], mime.as_bytes()));
        file.extend(element(&[0x46, 0x5C], data));
        element(&[0x61, 0xA7], &file)
    }

    fn attachments_element() -> Vec<u8> {
        let mut files = attached("show-notes.txt", "text/plain", b"Set 1:\r\nSugaree\r\n");
        files.extend(attached("cover.jpg", "image/jpeg", &[0xFF, 0xD8, 0xFF]));
        element(&[0x19, 0x41, 0xA4, 0x69], &files)
    }

    fn write(bytes: &[u8]) -> (tempfile::TempDir, std::path::PathBuf) {
        let dir = tempfile::tempdir().unwrap();
        let path = dir.path().join("album.mka");
        std::fs::write(&path, bytes).unwrap();
        (dir, path)
    }

    #[test]
    fn tags_match_chapter_uids() {
        let chapter = [element(&[0x73, 0xc4], &[42]), element(&[0x91], &2_000_000_000u64.to_be_bytes())].concat();
        let mut segment = element(&CHAPTERS.to_be_bytes(), &element(&[0x45, 0xb9], &element(&[0xb6], &chapter)));
        let target = element(&[0x63, 0xc0], &element(&[0x63, 0xc4], &[42]));
        let value =
            element(&[0x67, 0xc8], &[element(&[0x45, 0xa3], b"BPM"), element(&[0x44, 0x87], b"109.5")].concat());
        segment.extend(element(&TAGS.to_be_bytes(), &element(&[0x73, 0x73], &[target, value].concat())));
        let (_dir, path) = write(&[header(), element(&SEGMENT.to_be_bytes(), &segment)].concat());
        assert_eq!(chapter_tempos(&path), Some(vec![(2., 109.5)]));
    }

    #[test]
    fn reads_the_segment_title() {
        let mut info = element(&[0x2A, 0xD7, 0xB1], &[0x0F, 0x42, 0x40]); // TimestampScale
        info.extend(element(&[0x7B, 0xA9], "Europe \u{2019}72".as_bytes()));
        let mut segment = element(&[0x11, 0x4D, 0x9B, 0x74], &[0xEC, 0x80]); // SeekHead holding a Void
        segment.extend(element(&[0x15, 0x49, 0xA9, 0x66], &info));
        let mut file = header();
        // A segment of unknown size, as muxers write while streaming.
        file.extend([0x18, 0x53, 0x80, 0x67, 0x01, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF]);
        file.extend(segment);
        let (_dir, path) = write(&file);
        assert_eq!(read_title(&path).as_deref(), Some("Europe \u{2019}72"));
    }

    #[test]
    fn reads_attachments_before_the_clusters() {
        let mut segment = element(&[0x15, 0x49, 0xA9, 0x66], &[]);
        segment.extend(attachments_element());
        segment.extend(element(&[0x1F, 0x43, 0xB6, 0x75], &[0u8; 64]));
        let mut file = header();
        file.extend(element(&[0x18, 0x53, 0x80, 0x67], &segment));
        let (_dir, path) = write(&file);
        let list = read_attachments(&path).unwrap();
        assert_eq!(list.len(), 2);
        assert!(list[0].is_text() && !list[0].is_image());
        assert_eq!(decode_text(&list[0].data), "Set 1:\nSugaree");
        assert_eq!(cover(&list).map(|a| a.name.as_str()), Some("cover.jpg"));
    }

    #[test]
    fn cue_data_is_read_only_when_asked_for() {
        let files = [attached("cover.jpg", "image/jpeg", &[1]), attached("Side.CUES.json", "application/json", b"{}")];
        let segment = element(&ATTACHMENTS.to_be_bytes(), &files.concat());
        let (_dir, path) = write(&[header(), element(&SEGMENT.to_be_bytes(), &segment)].concat());
        let list = read_attachments(&path).unwrap();
        assert_eq!((list.len(), list[0].data.len(), list[1].data.len(), list[1].size), (2, 1, 0, 2));
        assert_eq!(read_cues(&path).unwrap().data, b"{}");
    }

    #[test]
    fn follows_the_seek_head_past_the_clusters() {
        // SeekHead (fixed size), Info, a cluster, then Attachments.
        let info = element(&[0x15, 0x49, 0xA9, 0x66], &[]);
        let cluster = element(&[0x1F, 0x43, 0xB6, 0x75], &[0u8; 4096]);
        let seek_head_len = element(
            &[0x11, 0x4D, 0x9B, 0x74],
            &element(&[0x4D, 0xBB], &[element(&[0x53, 0xAB], &[0; 4]), element(&[0x53, 0xAC], &[0; 8])].concat()),
        )
        .len();
        let position = (seek_head_len + info.len() + cluster.len()) as u64;
        let seek = element(
            &[0x4D, 0xBB],
            &[element(&[0x53, 0xAB], &[0x19, 0x41, 0xA4, 0x69]), element(&[0x53, 0xAC], &position.to_be_bytes())]
                .concat(),
        );
        let mut segment = element(&[0x11, 0x4D, 0x9B, 0x74], &seek);
        assert_eq!(segment.len(), seek_head_len);
        segment.extend(info);
        segment.extend(cluster);
        segment.extend(attachments_element());
        let mut file = header();
        file.extend(element(&[0x18, 0x53, 0x80, 0x67], &segment));
        let (_dir, path) = write(&file);
        assert_eq!(read_attachments(&path).unwrap().len(), 2);
    }

    #[test]
    fn decodes_older_text() {
        assert_eq!(decode_text(b"caf\xe9 \x93live\x94\r\n\r\n"), "caf\u{e9} \u{201C}live\u{201D}");
        assert_eq!(decode_text(&[0xFF, 0xFE, b'h', 0, b'i', 0]), "hi");
        assert_eq!(decode_text("\u{FEFF}ok".as_bytes()), "ok");
    }

    #[test]
    fn rejects_other_files() {
        let (dir, path) = write(b"\0\0\0\x20ftypM4A ");
        assert_eq!(read_title(&path), None);
        assert_eq!(read_attachments(&path).unwrap(), vec![]);
        assert_eq!(read_title(&dir.path().join("absent.mka")), None);
        assert!(read_attachments(&dir.path().join("absent.mka")).is_err());
    }
}
