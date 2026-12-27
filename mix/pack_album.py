"""Packs a song folder into one MKA that MKA Desktop plays with its picture: the sound as FLAC, the tracks as chapters, the cues attached.

    python mix/pack_album.py SONG_FOLDER TRACKLIST OUT.mka

SONG_FOLDER holds song.wav and map.json. TRACKLIST is a text file with a line for each track: [MM:SS] Title. It needs ffmpeg.
The MKA holds the recording, and the cues may hold words that belong to their writers: keep it out of Git.
"""
import json
import re
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

folder, tracks, out = map(Path, sys.argv[1:])
with wave.open(str(folder / "song.wav")) as w:
    long = w.getnframes() / w.getframerate()
song = json.loads((folder / "map.json").read_text(encoding="utf-8"))
if not 0 < song["length"] <= long + 0.5:
    sys.exit(f"The map is {song['length']} s long and the sound {long:.1f} s: they do not belong together.")
found = re.findall(r"^\[(?:(\d+):)?(\d+):(\d\d)\]\s*(.+?)\s*$", tracks.read_text(encoding="utf-8-sig"), re.M)
if not found:
    sys.exit(f"No lines of the form [MM:SS] Title in {tracks}")
starts = [int(h or 0) * 3600 + int(m) * 60 + int(s) for h, m, s, _ in found]
if starts != sorted(set(starts)) or starts[-1] >= long:
    sys.exit("The tracks are not in order, or begin after the end.")
plain = lambda text: re.sub(r"([=;#\\\n])", r"\\\1", text)
with tempfile.TemporaryDirectory() as work:
    cues, about = Path(work) / f"{out.stem}.cues.json", Path(work) / "about.txt"
    cues.write_text(json.dumps({"format": "mka-cues", "version": 0, "duration": round(long, 3), "songs": [{"start": 0, "map": song}]}, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    lines = [";FFMETADATA1", "title=" + plain(song.get("title") or out.stem)]
    for (*_, title), a, z in zip(found, starts, [*starts[1:], long]):
        lines += ["[CHAPTER]", "TIMEBASE=1/1000", f"START={a * 1000}", f"END={round(z * 1000)}", "title=" + plain(title)]
    about.write_text("\n".join(lines) + "\n", encoding="utf-8")
    made = Path(work) / "album.mka"
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", folder / "song.wav", "-i", about, "-map", "0:a", "-map_metadata", "1", "-map_chapters", "1", "-c:a", "flac",
                    "-attach", cues, "-metadata:s:t", "mimetype=application/json", "-metadata:s:t", f"filename={cues.name}", made], check=True)
    partial = out.with_name(out.name + ".part")
    partial.write_bytes(made.read_bytes())
    partial.replace(out)
print(f"{out}: {len(found)} tracks, {long / 60:.0f} min, {out.stat().st_size / 1e6:.0f} MB")
