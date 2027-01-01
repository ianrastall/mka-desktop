//! Console driver for the Sophia core. Reads one command per line
//! from stdin (UTF-8) and writes every event and every reply as one JSON line
//! on stdout. The test scripts in `tests/` speak this protocol.
//!
//! Usage: sophia-cli [--data <dir>] [--ao <driver>] [--interval <ms>] [--engine <libmpv-2.dll>]
//! Commands: open <path> | close | play | pause | seek <s> | rel <s>
//!           chapter <n> | next | prev | vol <0-100> | mute <0|1> | exclusive <0|1>
//!           status | chapters | extras | clock | maps <folder> | attachments <path>
//!           sleep <ms> | settle | quit
//! End of input is the same as quit.

use std::io::{BufRead, Write};
use std::path::PathBuf;
use std::sync::Mutex;
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};
use std::time::{Duration, Instant};

use sophia_core::player::{
    DEFAULT_SAVE_INTERVAL, ErrorCode, EventKind, EventSink, LogLevel, Player, PlayerConfig, PlayerEvent, State,
};

static OUTPUT: Mutex<()> = Mutex::new(());
static LAST_EVENT_MS: AtomicU64 = AtomicU64::new(0);
/// An album was asked for and has neither loaded nor failed yet.
static OPENING: AtomicBool = AtomicBool::new(false);

fn start_time() -> Instant {
    static START: std::sync::OnceLock<Instant> = std::sync::OnceLock::new();
    *START.get_or_init(Instant::now)
}

fn elapsed_ms() -> u64 {
    start_time().elapsed().as_millis() as u64
}

fn line(text: &str) {
    let _guard = OUTPUT.lock().unwrap_or_else(|e| e.into_inner());
    let mut out = std::io::stdout().lock();
    let _ = writeln!(out, "{text}");
    let _ = out.flush();
}

fn json(text: &str) -> String {
    serde_json::to_string(text).unwrap_or_else(|_| "\"\"".into())
}

struct Printer;

impl EventSink for Printer {
    fn event(&mut self, e: &PlayerEvent) {
        LAST_EVENT_MS.store(elapsed_ms(), Ordering::Relaxed);
        if matches!(e.kind, EventKind::AlbumLoaded | EventKind::LoadFailed) {
            OPENING.store(false, Ordering::Relaxed);
        }
        let mut text = format!(
            "{{\"t\":{},\"ev\":\"{}\",\"gen\":{},\"state\":\"{}\",\"pos\":{:.3},\"dur\":{:.3},\"chapter\":{}",
            elapsed_ms(),
            e.kind.name(),
            e.generation,
            e.state.name(),
            e.position,
            e.duration,
            e.chapter
        );
        if e.request_id != 0 {
            text += &format!(",\"request\":{}", e.request_id);
        }
        if e.error != ErrorCode::None || e.engine_error != 0 {
            text += &format!(",\"error\":{},\"engine_error\":{}", e.error as i32, e.engine_error);
        }
        if e.kind == EventKind::VolumeChanged {
            text += &format!(",\"volume\":{:.1},\"mute\":{}", e.volume, i32::from(e.mute));
        }
        text.push('}');
        line(&text);
    }

    fn log(&mut self, level: LogLevel, message: &str) {
        line(&format!(
            "{{\"t\":{},\"ev\":\"log\",\"level\":{},\"message\":{}}}",
            elapsed_ms(),
            level as i32,
            json(message)
        ));
    }
}

fn reply(command: &str, status: i32) {
    line(&format!("{{\"t\":{},\"ev\":\"reply\",\"command\":{},\"status\":{}}}", elapsed_ms(), json(command), status));
}

fn status_code(result: Result<(), ErrorCode>) -> i32 {
    result.err().map_or(0, |code| code as i32)
}

fn print_status(player: &Player, chapters: bool) {
    let s = player.snapshot();
    let album = s.album.as_deref();
    if chapters {
        let list: Vec<String> = album
            .map(|b| {
                b.chapters
                    .iter()
                    .map(|c| format!("{{\"start\":{:.3},\"end\":{:.3},\"title\":{}}}", c.start, c.end, json(&c.title)))
                    .collect()
            })
            .unwrap_or_default();
        line(&format!(
            "{{\"t\":{},\"ev\":\"chapters\",\"gen\":{},\"list\":[{}]}}",
            elapsed_ms(),
            s.generation,
            list.join(",")
        ));
        return;
    }
    let chapter = album.and_then(|b| usize::try_from(s.chapter).ok().and_then(|i| b.chapters.get(i)));
    let field = |f: fn(&sophia_core::player::AlbumInfo) -> &str| json(album.map_or("", f));
    line(&format!(
        "{{\"t\":{},\"ev\":\"status\",\"gen\":{},\"state\":\"{}\",\"pos\":{:.3},\"dur\":{:.3},\"chapter\":{},\
         \"chapter_count\":{},\"chapter_title\":{},\"chapter_start\":{:.3},\"error\":{},\"engine_error\":{},\
         \"volume\":{:.1},\"mute\":{},\"save_failed\":{},\"was_finished\":{},\"file_size\":{},\"path\":{},\
         \"title\":{},\"artist\":{},\"date\":{},\"genre\":{},\"comment\":{},\"codec\":{},\"sample_rate\":{},\
         \"album_tag\":{},\"has_lyrics\":{},\"lyric\":{},\"audio_input_format\":{},\"audio_output_format\":{},\
         \"audio_output_rate\":{},\"audio_driver\":{},\"audio_exclusive\":{}}}",
        elapsed_ms(),
        s.generation,
        s.state.name(),
        s.position,
        s.duration,
        s.chapter,
        album.map_or(0, |b| b.chapters.len()),
        json(chapter.map_or("", |c| c.title.as_str())),
        chapter.map_or(0.0, |c| c.start),
        s.error as i32,
        s.engine_error,
        s.volume,
        i32::from(s.mute),
        i32::from(s.save_failed),
        i32::from(s.was_finished),
        album.map_or(0, |b| b.file_size),
        field(|b| &b.path),
        field(|b| &b.title),
        field(|b| &b.artist),
        field(|b| &b.date),
        field(|b| &b.genre),
        field(|b| &b.comment),
        field(|b| &b.codec),
        album.map_or(0, |b| b.sample_rate),
        field(|b| &b.album_tag),
        album.is_some_and(|b| b.has_lyrics),
        json(&s.lyric),
        json(&s.audio.input),
        json(&s.audio.output),
        s.audio.rate,
        json(&s.audio.driver),
        s.audio.exclusive,
    ));
}

/// Lists a file's attachments without the engine: name, type, size, and
/// whether it is shown as notes or as the cover.
fn print_attachments(path: &str) {
    use sophia_core::matroska;
    if !sophia_core::is_album(path) {
        reply("attachments", ErrorCode::Unsupported as i32);
        return;
    }
    let list = match matroska::read_attachments(std::path::Path::new(path)) {
        Ok(list) => list,
        Err(e) => {
            line(&format!("{{\"t\":{},\"ev\":\"attachments\",\"error\":{}}}", elapsed_ms(), json(&e)));
            return;
        }
    };
    let cover = matroska::cover(&list).map(|a| a.name.clone());
    let items: Vec<String> = list
        .iter()
        .map(|a| {
            format!(
                "{{\"name\":{},\"mime\":{},\"size\":{},\"text\":{},\"cover\":{},\"chars\":{}}}",
                json(&a.name),
                json(&a.mime),
                a.size,
                a.is_text(),
                cover.as_deref() == Some(a.name.as_str()),
                if a.is_text() { matroska::decode_text(&a.data).chars().count() } else { 0 }
            )
        })
        .collect();
    line(&format!("{{\"t\":{},\"ev\":\"attachments\",\"list\":[{}]}}", elapsed_ms(), items.join(",")));
}

/// Reads the album's cue data and writes the canvas copies under a folder.
fn print_maps(player: &Player, folder: &str) {
    let snapshot = player.snapshot();
    let Some(album) = snapshot.album.as_ref().filter(|_| !folder.is_empty()) else {
        reply("maps", ErrorCode::InvalidState as i32);
        return;
    };
    let start = Instant::now();
    let found =
        sophia_core::maps::prepare(std::path::Path::new(&album.path), snapshot.duration, std::path::Path::new(folder));
    line(
        &match found {
            Ok(songs) => serde_json::json!({
                "ev": "maps", "ms": start.elapsed().as_secs_f64() * 1000.0,
                "list": songs.iter().map(|s| serde_json::json!({
                    "title": s.title, "start": s.start, "length": s.length, "folder": s.folder,
                })).collect::<Vec<_>>(),
            }),
            Err(error) => serde_json::json!({"ev": "maps", "error": error}),
        }
        .to_string(),
    );
}

/// Blocks until the player has left Loading and has been quiet for a
/// moment, so a script can read the result of the commands before it.
fn settle(player: &Player) {
    let begin = elapsed_ms();
    loop {
        std::thread::sleep(Duration::from_millis(20));
        let now = elapsed_ms();
        let quiet = now.saturating_sub(LAST_EVENT_MS.load(Ordering::Relaxed)) >= 150 && now - begin >= 150;
        let loading = OPENING.load(Ordering::Relaxed) || player.snapshot().state == State::Loading;
        if (quiet && !loading && !player.commands_pending()) || now - begin > 10_000 {
            return;
        }
    }
}

fn default_engine() -> PathBuf {
    sophia_core::default_engine_path()
        .filter(|p| p.is_file())
        .unwrap_or_else(|| PathBuf::from(concat!(env!("CARGO_MANIFEST_DIR"), "/../third_party/libmpv/libmpv-2.dll")))
}

fn main() {
    if std::env::args().nth(1).as_deref() == Some("--version") {
        println!("sophia-cli {}", env!("CARGO_PKG_VERSION"));
        return;
    }
    start_time();
    let mut data_dir = None;
    let mut audio_output = None;
    let mut engine_path = None;
    let mut save_interval = DEFAULT_SAVE_INTERVAL;
    let args: Vec<String> = std::env::args().skip(1).collect();
    for pair in args.chunks(2) {
        match pair {
            [option, value] if option == "--data" => data_dir = Some(PathBuf::from(value)),
            [option, value] if option == "--ao" => audio_output = Some(value.clone()),
            [option, value] if option == "--engine" => engine_path = Some(PathBuf::from(value)),
            [option, value] if option == "--interval" => {
                save_interval =
                    value.parse().ok().filter(|&ms| ms > 0).map_or(DEFAULT_SAVE_INTERVAL, Duration::from_millis)
            }
            _ => {
                eprintln!("unknown option");
                std::process::exit(2);
            }
        }
    }
    let local_data = std::env::var_os("LOCALAPPDATA").map(PathBuf::from);
    let Some(data_dir) =
        data_dir.or_else(|| local_data.as_ref().map(|local| local.join("Titania").join("MKA Desktop")))
    else {
        reply("create", ErrorCode::InvalidArgument as i32);
        std::process::exit(1);
    };
    let config = PlayerConfig {
        data_dir,
        engine_path: engine_path.unwrap_or_else(default_engine),
        audio_output,
        audio_exclusive: false,
        save_interval,
    };
    let player = match Player::start(config, Box::new(Printer)) {
        Ok(player) => player,
        Err(e) => {
            reply("create", e.code as i32);
            std::process::exit(1);
        }
    };
    reply("create", 0);

    let mut next_request = 0u64;
    for text in std::io::stdin().lock().lines() {
        let Ok(text) = text else { break };
        let text = text.trim_end_matches('\r');
        if text.is_empty() {
            continue;
        }
        let (name, arg) = text.split_once(' ').unwrap_or((text, ""));
        let number = || arg.trim().parse::<f64>().map_err(|_| ErrorCode::InvalidArgument);
        let integer = || arg.trim().parse::<i32>().map_err(|_| ErrorCode::InvalidArgument);
        let status = match name {
            "quit" => break,
            "status" | "chapters" => {
                print_status(&player, name == "chapters");
                continue;
            }
            "settle" => {
                settle(&player);
                continue;
            }
            "extras" => {
                let snapshot = player.snapshot();
                if let Some(album) = &snapshot.album {
                    let start = std::time::Instant::now();
                    let result = sophia_core::extras::read_album(
                        std::path::Path::new(&album.path),
                        album.lyric_track,
                        &album.lyrics_tag,
                    );
                    match result {
                        Ok(extras) => line(
                            &serde_json::json!({
                                "ev": "extras", "ms": start.elapsed().as_secs_f64() * 1000.0,
                                "cover_bytes": extras.cover.2.len(), "notes": extras.notes.len(),
                                "cues": extras.cues.len(), "plain_lyrics_bytes": extras.plain.len(),
                            })
                            .to_string(),
                        ),
                        Err(error) => line(&serde_json::json!({"ev": "extras", "error": error}).to_string()),
                    }
                } else {
                    reply("extras", ErrorCode::InvalidState as i32);
                }
                continue;
            }
            "clock" => {
                let (position, running) = player.clock();
                line(
                    &serde_json::json!({"t": elapsed_ms(), "ev": "clock", "pos": position, "running": running})
                        .to_string(),
                );
                continue;
            }
            "maps" => {
                print_maps(&player, arg);
                continue;
            }
            "attachments" => {
                print_attachments(arg);
                continue;
            }
            "sleep" => {
                match integer() {
                    Ok(ms) if ms >= 0 => std::thread::sleep(Duration::from_millis(ms as u64)),
                    _ => reply(name, ErrorCode::InvalidArgument as i32),
                }
                continue;
            }
            "open" => {
                next_request += 1;
                OPENING.store(true, Ordering::Relaxed);
                let status = status_code(player.open(arg, next_request));
                if status != 0 {
                    OPENING.store(false, Ordering::Relaxed);
                }
                status
            }
            "close" => status_code(player.close_album()),
            "play" => status_code(player.play()),
            "pause" => status_code(player.pause()),
            "seek" => status_code(number().and_then(|v| player.seek_absolute(v))),
            "rel" => status_code(number().and_then(|v| player.seek_relative(v))),
            "chapter" => status_code(integer().and_then(|v| player.select_chapter(v))),
            "next" => status_code(player.next_chapter()),
            "prev" => status_code(player.previous_chapter()),
            "vol" => status_code(number().and_then(|v| player.set_volume(v))),
            "mute" => status_code(integer().and_then(|v| player.set_mute(v != 0))),
            "exclusive" => status_code(integer().and_then(|v| player.set_audio_exclusive(v != 0))),
            _ => ErrorCode::Unsupported as i32,
        };
        reply(name, status);
    }

    let status = status_code(player.shutdown(Some(Duration::from_secs(3))));
    reply("shutdown", status);
    if status != 0 {
        // The position is already durable; let the process end.
        std::process::exit(1);
    }
}
