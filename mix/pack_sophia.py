"""Packs songs into one Sophia file: the sound as FLAC, the tracks as chapters, the timed lyrics and the cues. docs/sophia-file.md describes it.

    python mix/pack_sophia.py OUT.sofi SONG_FOLDER... [--tracks TRACKLIST] [--title TITLE]

Each SONG_FOLDER holds song.wav and map.json, and lyrics.lrc if it has timed lyrics, timed from the start of the song. The songs follow one
another without a gap, and each is a track. For one long recording, TRACKLIST is a text file with a line for each track: [MM:SS] Title.
It needs ffmpeg. The file holds the recording and the words: keep it out of Git.
"""
import argparse
import json
import re
import subprocess
import sys
import tempfile
import wave
import xml.etree.ElementTree as ET
from pathlib import Path

ask = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
ask.add_argument("out", type=Path)
ask.add_argument("songs", type=Path, nargs="+")
ask.add_argument("--tracks", type=Path)
ask.add_argument("--title")
a = ask.parse_args()
if a.out.suffix.lower() != ".sofi":
    sys.exit("Choose a .sofi filename for the output album.")
if a.tracks and len(a.songs) > 1:
    sys.exit("--tracks is for one recording.")


def plain(text):
    return re.sub(r"([=;#\\\n])", r"\\\1", text)


def stamp(seconds):
    hundredths = round(seconds * 100)
    return f"{hundredths // 6000:02d}:{hundredths // 100 % 60:02d}.{hundredths % 100:02d}"


def shifted(text, by):
    """The lines of an LRC, its times moved on. Its own offset is worked in, and what else its head says is left out."""
    offset = re.search(r"^\[offset:\s*([+-]?\d+)\s*\]", text, re.M)
    by -= int(offset[1]) / 1000 if offset else 0
    move = lambda m: m[1] + stamp(max(0, int(m[2]) * 60 + float(m[3].replace(":", ".")) + by)) + m[4]
    return [re.sub(r"([\[<])(\d+):(\d\d(?:[.:]\d{1,3})?)([\]>])", move, line.strip()) for line in text.splitlines() if re.match(r"\s*\[\d+:\d\d", line)]


start, songs, tracks, words = 0.0, [], [], []
for folder in a.songs:
    with wave.open(str(folder / "song.wav")) as w:
        if w.getframerate() < 96000 or w.getsampwidth() < 3 or w.getnchannels() != 2:
            sys.exit("Use stereo sources at 24-bit, 96 kHz or higher.")
        tags = json.loads(subprocess.check_output(["ffprobe", "-v", "error", "-show_entries",
            "stream_tags:format_tags", "-of", "json", folder / "song.wav"]))
        for entry in [tags.get("format", {}), *tags.get("streams", [])]:
            for key, value in entry.get("tags", {}).items():
                if re.sub("[-_ ]", "", key.lower()) in ("source","media","originalmedia","sourcemedia","ripsource","mediatype","sourcemedium","medium","tmed") and re.search(r"\b(vinyl|needle[ -]?drop|lp|(?:33|45|78)\s*rpm)\b", value, re.I):
                    sys.exit("Source tags identify a vinyl transfer.")
        long = w.getnframes() / w.getframerate()
    song = json.loads((folder / "map.json").read_text(encoding="utf-8"))
    if not 0 < song["length"] <= long + 0.5:
        sys.exit(f"{folder}: the map is {song['length']} s long and the sound {long:.1f} s. They do not belong together.")
    songs.append({"start": round(start, 6), "map": song})
    tracks.append((start, song.get("title") or folder.name))
    if (folder / "lyrics.lrc").exists():
        words += shifted((folder / "lyrics.lrc").read_text(encoding="utf-8-sig"), start)
        words.append(f"[{stamp(start + long)}]")           # The last line does not stay into the next song.
    start += long
if a.tracks:
    found = re.findall(r"^\[(?:(\d+):)?(\d+):(\d\d)\]\s*(.+?)\s*$", a.tracks.read_text(encoding="utf-8-sig"), re.M)
    tracks = [(int(h or 0) * 3600 + int(m) * 60 + int(s), title) for h, m, s, title in found]
    if not tracks:
        sys.exit(f"No lines of the form [MM:SS] Title in {a.tracks}")
    if any(x[0] >= y[0] for x, y in zip(tracks, tracks[1:])) or tracks[-1][0] >= start:
        sys.exit("The tracks are not in order, or begin after the end.")

title = a.title or (tracks[0][1] if len(tracks) == 1 else songs[0]["map"].get("title") if len(songs) == 1 else None) or a.out.stem
about = [";FFMETADATA1", "title=" + plain(title)]
for (at, name), end in zip(tracks, [t for t, _ in tracks[1:]] + [start]):
    about += ["[CHAPTER]", "TIMEBASE=1/1000", f"START={round(at * 1000)}", f"END={round(end * 1000)}", "title=" + plain(name)]
if tracks[0][0] != 0 or len(tracks) > 1000 or start > 36001:
    sys.exit("Start at zero and use up to 1000 tracks and ten hours.")

def block(data, limit=65536):
    raw = data.encode("utf-8")
    if b"\0" in raw or len(raw) > limit:
        sys.exit("Project field is invalid or too large.")
    return str(len(raw)).encode() + b"\n" + raw + b"\n"

project = bytearray(f"Sophia Studio project 1\n{len(tracks)}\n0\n0\n".encode())
project += block(title) + block("") * 3
for (at, name), end in zip(tracks, [t for t, _ in tracks[1:]] + [start]):
    root = ET.Element("song", title=name)
    section = ET.SubElement(root, "section", type="unknown")
    for row in words:
        text = re.sub(r"^(?:\[\d+:\d+\.\d+\])+", "", row)
        text = re.sub(r"<\d+:\d+\.\d+>", "", text)
        for minutes, seconds in re.findall(r"\[(\d+):(\d+\.\d+)\]", row):
            instant = int(minutes) * 60 + float(seconds)
            if text and at <= instant < end:
                ms = round((instant - at) * 1000)
                time = f"{ms//3600000:02}:{ms//60000%60:02}:{ms//1000%60:02}.{ms%1000:03}"
                ET.SubElement(section, "line", anchor="true", start=time).text = text
    project += f"{round(at*1e6)}\n{round(end*1e6)}\n{round((end-at)*1e6)}\n0\n".encode()
    project += block(name) + block(ET.tostring(root, encoding="unicode"), 4194304)
    if len(project) > 33554432:
        sys.exit("Project exceeds 32 MiB.")
rate = 96000
join = "".join(f"[{i}:a]aresample={rate},aformat=sample_fmts=s32:channel_layouts=stereo[s{i}];" for i in range(len(songs)))
join += "".join(f"[s{i}]" for i in range(len(songs))) + f"concat=n={len(songs)}:v=0:a=1[all]"
with tempfile.TemporaryDirectory(dir=a.out.resolve().parent) as work:
    work = Path(work)
    (work / "about.txt").write_text("\n".join(about) + "\n", encoding="utf-8")
    (work / "cues.json").write_text(json.dumps({"format": "mka-cues", "version": 1, "duration": round(start, 3), "songs": songs}, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    (work / "studio.sofi").write_bytes(project)
    attached = [("cues.json", "application/json"), ("studio.sofi", "application/octet-stream")]
    if words:
        (work / "lyrics.lrc").write_text("\n".join(words) + "\n", encoding="utf-8")
        attached.append(("lyrics.lrc", "text/plain"))
    command = ["ffmpeg", "-v", "error", "-y"]
    for folder in a.songs:
        command += ["-i", folder / "song.wav"]
    command += ["-i", work / "about.txt", "-filter_complex", join, "-map", "[all]", "-map_metadata", str(len(songs)), "-map_chapters", str(len(songs)), "-c:a", "flac", "-bits_per_raw_sample", "24"]
    for i, (name, kind) in enumerate(attached):
        command += ["-attach", work / name, f"-metadata:s:t:{i}", "mimetype=" + kind, f"-metadata:s:t:{i}", "filename=" + name]
    subprocess.run([*command, "-f", "matroska", work / "album"], check=True)
    (work / "album").replace(a.out)
print(f"{a.out}: {len(tracks)} tracks, {len(words)} lines of lyrics, {start / 60:.0f} min, {a.out.stat().st_size / 1e6:.0f} MB")
