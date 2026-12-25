"""Cuts a stretch out of the laid out Orb Mix for the gravity ride: a map for the flight, and the music as it is painted on our way.

    uv run --with numpy --with scipy python mix/make_orb_ride.py WHOLE_FOLDER SONG_FOLDER

WHOLE_FOLDER is what mix/make_orb.py wrote. Then run canvases/tools/add_sound.py SONG_FOLDER. SONG_FOLDER holds the recording: keep it out of Git.
"""
import json
import subprocess
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from make_orb import FINE, KINDS, LANES, PARTS, PER_BEAT, clock

FROM, TO = 730.0, 825.0
# Seconds from FROM. A world is met where the music kicks in.
ROUTE = [dict(at=3.0, to=19.0, body="Saturn", rings=True, gap=13.0), dict(at=22.5, to=33.0, body="Saturn", moon="Titan", turn=-1), dict(at=63.0, to=80.0, body="Jupiter"), dict(at=83.0, to=92.0, body="Jupiter", moon="Europa", turn=-1)]
SECTIONS = [(0.0, 0.45, "a"), (14.5, 0.75, "b"), (49.5, 0.25, "c"), (62.5, 1.0, "b")]


def main(whole, out):
    whole, out = Path(whole), Path(out)
    out.mkdir(parents=True, exist_ok=True)
    t, b = clock()
    long = TO - FROM
    first = int(np.interp(FROM, t, b) // 4) * 4              # The beat that is number 0 here: a bar begins on it.
    last = int(np.interp(TO, t, b)) + 1
    time_of = lambda x: np.interp(x, b, t) - FROM
    np.memmap(whole / "sheet.bin", "<f2", "r").reshape(-1, FINE, 4)[first * PER_BEAT:last * PER_BEAT].tofile(out / "sheet.bin")
    near, high = (np.fromfile(whole / f"{n}.bin", "<f4").reshape(-1, LANES, 4)[first * 4:last * 4] for n in ("near", "high"))
    near.tofile(out / "near.bin")
    high.tofile(out / "high.bin")

    drums, notes = {}, []
    for row, lane in zip(*np.nonzero(near[:, :, 1])):
        kind, strength, later, _ = near[row, lane]
        s = float(time_of(first + (row + later) / 4))
        if 0 <= s < long:
            if KINDS[int(kind)] == "bass":
                notes.append([round(s, 3), 0.3, 36, round(float(strength), 2), "bass"])
            else:
                drums[round(s, 3), {"hat": "other"}.get(KINDS[int(kind)], KINDS[int(kind)])] = min(1.0, round(float(strength), 2))
    for row, lane in zip(*np.nonzero(high[:, :, 1])):
        s = float(time_of(first + (row + high[row, lane, 2]) / 4))
        if 0 <= s < long:
            notes.append([round(s, 3), 0.2, 60 + int(lane), round(float(high[row, lane, 1]), 2), "high"])
    beats = [round(float(time_of(k)), 4) for k in range(first, last) if 0 <= time_of(k) < long]
    bars = [round(float(time_of(k)), 4) for k in range(first, last, 4) if 0 <= time_of(k) < long]
    starts = [s[0] for s in SECTIONS] + [long]
    json.dump({"title": "Orb Mix, a part", "length": long, "measures": bars, "beats": beats, "drums": sorted([s, k, v] for (s, k), v in drums.items()), "notes": sorted(notes), "voice": [], "big": [],
               "sections": [dict(start=s, end=z, intensity=i, alike=a, name="") for (s, i, a), z in zip(SECTIONS, starts[1:])], "route": ROUTE}, open(out / "map.json", "w", encoding="utf-8"))
    part = [p for p in PARTS if p["at"] <= FROM][-1]
    json.dump({"fine": FINE, "lanes": LANES, "per_beat": PER_BEAT, "rate": 30, "beats": [round(float(np.interp(FROM + k / 30, t, b)) - first, 5) for k in range(int((long + 20) * 30))],
               "lights": [part["lights"][k] for k in KINDS], "line": part["line"], "glow": part["glide"]}, open(out / "way.json", "w", encoding="utf-8"))
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", str(FROM), "-t", str(long), "-i", str(whole / "song.wav"), "-c:a", "pcm_s16le", str(out / "song.wav")], check=True)
    print(len(drums), "strikes,", len(notes), "notes,", len(bars), "bars")


if __name__ == "__main__":
    main(*sys.argv[1:])
