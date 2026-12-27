//! Lyrics and cover art stored with an album.

use std::fs::File;
use std::io::Read;
use std::path::Path;

use crate::matroska::{self, Attachment, LyricCue, LyricSpan, MAX_ATTACHMENT_BYTES};

const MAX_LYRICS_BYTES: u64 = 1024 * 1024;

fn read_local_file(path: &Path, limit: u64) -> Option<Vec<u8>> {
    let file = File::open(path).ok()?;
    let info = file.metadata().ok()?;
    if !info.is_file() || info.len() == 0 || info.len() > limit {
        return None;
    }
    let mut data = Vec::new();
    file.take(limit + 1).read_to_end(&mut data).ok()?;
    (!data.is_empty() && data.len() as u64 <= limit).then_some(data)
}

/// Look for an image matching the album's filename, then a folder-wide cover.
pub fn sidecar_cover(path: &Path) -> Option<(String, String, Vec<u8>)> {
    const TYPES: [(&str, &str); 5] = [
        ("jpg", "image/jpeg"),
        ("jpeg", "image/jpeg"),
        ("png", "image/png"),
        ("gif", "image/gif"),
        ("bmp", "image/bmp"),
    ];
    let folder = path.parent()?;
    for name in [path.file_stem()?, "cover".as_ref(), "folder".as_ref(), "front".as_ref()] {
        for (extension, mime) in TYPES {
            let mut filename = name.to_os_string();
            filename.push(".");
            filename.push(extension);
            if let Some(data) = read_local_file(&folder.join(&filename), MAX_ATTACHMENT_BYTES) {
                return Some((filename.to_string_lossy().into_owned(), mime.to_owned(), data));
            }
        }
    }
    None
}

pub enum Lyrics {
    Timed(Vec<LyricCue>),
    Plain(String),
}

pub fn read_lyrics(path: &Path, attachments: &[Attachment], track: u64, tagged: &str) -> Option<Lyrics> {
    let sidecar = |extension| {
        read_local_file(&path.with_extension(extension), MAX_LYRICS_BYTES).map(|data| matroska::decode_text(&data))
    };
    let attached = |is_lrc: bool| {
        attachments
            .iter()
            .filter(move |a| a.is_lyrics() && a.name.to_ascii_lowercase().ends_with(".lrc") == is_lrc)
            .filter(|a| !a.data.is_empty() && a.data.len() as u64 <= MAX_LYRICS_BYTES)
            .map(|a| matroska::decode_text(&a.data))
    };
    if let Some(cues) = sidecar("lrc").and_then(|text| parse_lrc(&text)) {
        return Some(Lyrics::Timed(cues));
    }
    if track != 0 {
        let cues = matroska::read_lyric_cues(path, track);
        if !cues.is_empty() {
            return Some(Lyrics::Timed(cues));
        }
    }
    if let Some(cues) = attached(true).find_map(|text| parse_lrc(&text)).or_else(|| parse_lrc(tagged)) {
        return Some(Lyrics::Timed(cues));
    }
    sidecar("lyrics.txt")
        .into_iter()
        .chain(attached(false))
        .chain(std::iter::once_with(|| tagged.replace("\r\n", "\n").replace('\r', "\n")))
        .find(|text| !text.trim().is_empty())
        .map(Lyrics::Plain)
}

fn parse_lrc(text: &str) -> Option<Vec<LyricCue>> {
    if text.len() as u64 > MAX_LYRICS_BYTES {
        return None;
    }
    let mut offset = 0;
    let mut lines: Vec<(i64, &str)> = Vec::new();
    for line in text.lines() {
        let mut rest = line.trim();
        if let Some(value) = rest.strip_prefix("[offset:").and_then(|value| value.strip_suffix(']')) {
            offset = value.trim().parse::<i64>().unwrap_or(offset);
            continue;
        }
        let first = lines.len();
        while let Some((stamp, tail)) = rest.strip_prefix('[').and_then(|s| s.split_once(']')) {
            let Some(time) = lrc_time(stamp) else { break };
            lines.push((time, ""));
            rest = tail;
        }
        for (_, text) in &mut lines[first..] {
            *text = rest.trim();
        }
    }
    if lines.iter().map(|(_, line)| line.len() as u64).sum::<u64>() > MAX_LYRICS_BYTES {
        return None;
    }
    // Sort before applying the offset so a cue already over at time zero is discarded.
    lines.sort_by_key(|&(time, _)| time);
    let mut cues: Vec<LyricCue> = Vec::new();
    for (time, line) in lines {
        let start = time.saturating_sub(offset) as f64 / 1000.0;
        if let Some(previous) = cues.last_mut() {
            if previous.start == start {
                previous.spans.clear();
                if !previous.text.is_empty() && !line.is_empty() {
                    previous.text.push('\n');
                }
                previous.text.push_str(&lrc_words(line, time).0);
                continue;
            }
            previous.end = start;
        }
        let (text, spans) = lrc_words(line, time);
        cues.push(LyricCue { start, end: f64::INFINITY, text, spans });
    }
    cues.retain(|cue| cue.end > 0.0);
    for cue in &mut cues {
        cue.start = cue.start.max(0.0);
    }
    cues.iter().any(|cue| !cue.text.is_empty()).then_some(cues)
}

/// The words of a line, where it says when each is sung: `<00:12.50>Boats <00:12.90>are`.
/// A stamp with nothing after it only ends the word before. One that is no time is text.
fn lrc_words(line: &str, from: i64) -> (String, Vec<LyricSpan>) {
    let mut spans = vec![LyricSpan { text: String::new(), start: None }];
    let mut rest = line;
    while let Some(open) = rest.find('<') {
        let stamp = rest[open + 1..].split_once('>').and_then(|(stamp, tail)| Some((lrc_time(stamp)?, tail)));
        let words = &mut spans.last_mut().expect("there is always one").text;
        if let Some((time, tail)) = stamp {
            words.push_str(&rest[..open]);
            spans.push(LyricSpan { text: String::new(), start: Some((time - from).max(0) as f64 / 1000.0) });
            rest = tail;
        } else {
            words.push_str(&rest[..=open]);
            rest = &rest[open + 1..];
        }
    }
    spans.last_mut().expect("there is always one").text.push_str(rest);
    spans.retain(|span| !span.text.is_empty());
    let text = spans.iter().map(|span| span.text.as_str()).collect();
    if spans.iter().all(|span| span.start.is_none()) {
        spans.clear();
    }
    (text, spans)
}

fn lrc_time(stamp: &str) -> Option<i64> {
    let (minutes, seconds) = stamp.split_once(':')?;
    let (seconds, fraction) = seconds.split_once(['.', ':']).unwrap_or((seconds, ""));
    let minutes = minutes.parse::<u32>().ok()?;
    let seconds = seconds.parse::<u32>().ok()?;
    if seconds >= 60 || fraction.len() > 3 {
        return None;
    }
    let millis =
        if fraction.is_empty() { 0 } else { fraction.parse::<u32>().ok()? * 10u32.pow(3 - fraction.len() as u32) };
    Some(i64::from(minutes) * 60_000 + i64::from(seconds) * 1_000 + i64::from(millis))
}

pub struct AlbumExtras {
    pub cover: (String, String, Vec<u8>),
    pub notes: Vec<(String, String)>,
    pub attachment_count: usize,
    pub cues: Vec<LyricCue>,
    pub plain: String,
}

pub fn read_album(path: &Path, lyric_track: u64, lyrics_tag: &str) -> Result<AlbumExtras, String> {
    let attachments = matroska::read_attachments(path)?;
    let cover = matroska::cover(&attachments)
        .map(|image| (image.name.clone(), image.mime.clone(), image.data.clone()))
        .or_else(|| sidecar_cover(path))
        .unwrap_or_default();
    let (cues, plain) = match read_lyrics(path, &attachments, lyric_track, lyrics_tag) {
        Some(Lyrics::Timed(cues)) => (cues, String::new()),
        Some(Lyrics::Plain(text)) => (Vec::new(), text),
        None => (Vec::new(), String::new()),
    };
    let notes = attachments
        .iter()
        .filter(|a| a.is_text() && !a.is_lyrics() && !a.data.is_empty())
        .map(|a| (a.name.clone(), matroska::decode_text(&a.data)))
        .filter(|(_, text)| !text.trim().is_empty())
        .collect();
    Ok(AlbumExtras { cover, notes, attachment_count: attachments.len(), cues, plain })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn lrc_sorts_repeated_timestamps_and_keeps_blank_cues() {
        let cues =
            parse_lrc("[ar:Artist]\n[00:01.250][00:04.25]Repeated\n[00:02.25]\n[00:01.25]Harmony\n[offset:+250]")
                .unwrap();
        assert_eq!(cues.iter().map(|cue| cue.start).collect::<Vec<_>>(), [1.0, 2.0, 4.0]);
        assert_eq!(cues[0].text, "Repeated\nHarmony");
        assert_eq!(cues[0].end, 2.0);
        assert_eq!(cues[1].text, "");
        assert_eq!(cues[1].end, 4.0);
        assert_eq!(cues[2].text, "Repeated");
        assert!(cues[2].end.is_infinite());
    }

    #[test]
    fn lrc_keeps_the_time_of_each_word() {
        let cues = parse_lrc("[00:12.5]<00:12.50>Boats <00:13>are <3 <00:13.75>\n[00:15]Plain").unwrap();
        assert_eq!(cues[0].text, "Boats are <3 ");
        assert_eq!(
            cues[0].spans,
            [
                LyricSpan { text: "Boats ".into(), start: Some(0.0) },
                LyricSpan { text: "are <3 ".into(), start: Some(0.5) }
            ]
        );
        assert!(cues[1].spans.is_empty());
    }

    #[test]
    fn lrc_clips_only_the_line_that_spans_the_start() {
        let cues = parse_lrc("[offset:1500]\n[0:00]Past\n[00:01]At start\n[00:02]Later").unwrap();
        assert_eq!(cues.len(), 2);
        assert_eq!(cues[0].text, "At start");
        assert_eq!((cues[0].start, cues[0].end), (0.0, 0.5));
        assert!(parse_lrc("[00:61]Invalid\n[00:03.25]").is_none());
    }

    #[test]
    fn lyrics_use_sidecars_then_fall_back_to_embedded_text() {
        let dir = tempfile::tempdir().unwrap();
        let album = dir.path().join("Album v1.2.mka");
        let attachments = [
            Attachment { name: "notes.txt".into(), data: b"notes".to_vec(), ..Default::default() },
            Attachment {
                name: r"C:\album\Lyrics.TXT".into(),
                data: b"Attached\r\nlyrics".to_vec(),
                ..Default::default()
            },
        ];
        let plain = album.with_extension("lyrics.txt");
        let timed = album.with_extension("lrc");
        std::fs::write(&plain, b"Plain sidecar").unwrap();
        std::fs::write(&timed, b"[00:01.25]Timed sidecar").unwrap();
        assert!(matches!(read_lyrics(&album, &attachments, 0, "Tag"),
            Some(Lyrics::Timed(cues)) if cues[0].text == "Timed sidecar"));
        std::fs::write(&timed, b"[ar:Artist]").unwrap();
        assert!(matches!(read_lyrics(&album, &attachments, 0, "Tag"),
            Some(Lyrics::Plain(text)) if text == "Plain sidecar"));
        std::fs::remove_file(plain).unwrap();
        assert!(matches!(read_lyrics(&album, &attachments, 0, "Tag"),
            Some(Lyrics::Plain(text)) if text == "Attached\nlyrics"));
        assert!(matches!(read_lyrics(&album, &attachments[..1], 0, "Tag"),
            Some(Lyrics::Plain(text)) if text == "Tag"));
    }

    #[test]
    fn matching_album_art_takes_priority_over_a_folder_cover() {
        let dir = tempfile::tempdir().unwrap();
        let album = dir.path().join("Album v1.2.mka");
        std::fs::write(dir.path().join("cover.jpg"), b"folder cover").unwrap();
        assert_eq!(sidecar_cover(&album).unwrap().0, "cover.jpg");
        std::fs::write(album.with_extension("png"), b"album cover").unwrap();
        assert_eq!(
            sidecar_cover(&album).unwrap(),
            ("Album v1.2.png".into(), "image/png".into(), b"album cover".to_vec())
        );
    }
}
