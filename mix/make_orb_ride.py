"""Lays out the whole Orb Mix for the gravity ride: a map for the flight, and the music as it is painted on our way.

    uv run --with numpy --with scipy python mix/make_orb_ride.py WHOLE_FOLDER STEMS_FOLDER SONG_FOLDER [WORDS_FOLDER]

WHOLE_FOLDER is what mix/make_orb.py wrote, STEMS_FOLDER what it read. Then run canvases/tools/add_sound.py SONG_FOLDER.
SONG_FOLDER holds the recording: keep it out of Git. So do the words that are spoken in the mix: each .json file in WORDS_FOLDER whose
name ends in -lines is a list of them, with text, from_ and to.

Everything goes into map.json, in the form canvases/song_map.gd reads: the canvas paints the way from it.

The fire is the bass and nothing else, by one rule from the first second to the last: each half tone is the same step to the side,
low to the left and high to the right. A held note runs straight, a slide bends, a new note is a step. Without a bass there is no fire.
"""
import base64
import hashlib
import inspect
import json
import os
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from scipy.ndimage import binary_closing, binary_opening, gaussian_filter, maximum_filter1d, median_filter

sys.path.insert(0, str(Path(__file__).resolve().parent))
from make_orb import COAST, FINE, KINDS, LANES, PARTS, PER_BEAT, Sound, clock, hear

LENGTH = 3131.0
EACH, OVER = 40.0, 2.0                 # The bass is followed in stretches of so many seconds, which overlap.
TOP = 36                               # Half tones over 32.7 Hz.
LEFT, STEP = 5.5, 2 / 3                 # The lane of the lowest of them, and how far each half tone lies from the next.
RISE_BEAT, RISE_WIDE = 8, 64           # The height of the ground: rows a beat, and places across.

# Where we are, in seconds. Inwards, each planet once, each where the music kicks in or turns.
ROUTE = json.loads((Path(__file__).resolve().parent / "orb_route.json").read_text(encoding="utf-8"))


def lane_of(tone):
    return LEFT + tone * STEP


def follow(at, stems):
    """The bass from so many seconds on: its pitch and loudness, and its attacks, a hundred times a second."""
    x = Sound(stems).part("bass", at - OVER, at + EACH + OVER)
    a, n = round(OVER * 100), round(EACH * 100)
    tone, _, loud = hear.bass_path(x, TOP)
    return tone[a:a + n], loud[a:a + n], np.resize(hear.strikes(x, 30, 600), len(tone))[a:a + n]


def bass(stems, kept):
    stamp = hashlib.sha1((inspect.getsource(follow) + Path(hear.__file__).read_text(encoding="utf-8") + str((EACH, OVER, TOP))).encode()).hexdigest()[:12]
    file = kept / f"bass-{stamp}.npz"
    if not file.exists():
        starts = np.arange(0, LENGTH, EACH)
        with ProcessPoolExecutor(6) as pool:
            got = list(pool.map(follow, starts, [stems] * len(starts)))
        np.savez(file, **{k: np.concatenate([g[i] for g in got]) for i, k in enumerate(("tone", "loud", "hits"))})
    with np.load(file) as f:
        return f["tone"], f["loud"], f["hits"]


def steady(tone):
    """Without the pitches that last less than 0.07 s between two leaps: those are the noise of an attack, not notes."""
    tone = tone.copy()
    ends = np.r_[0, np.flatnonzero(np.abs(np.diff(tone)) > 1) + 1, len(tone)]
    for a, z in zip(ends[1:-2], ends[2:-1]):
        if z - a < 7:
            tone[a:z] = tone[z]
    return tone


def fire(stems, kept):
    """Where the fire runs (in lanes) and how bright it is, a hundred times a second, and where its notes begin."""
    tone, loud, hits = bass(stems, kept)
    tone = steady(median_filter(tone, 7))
    usual = np.percentile(loud, 90)
    bright = np.zeros(len(tone))
    notes = []
    ends = [p["at"] for p in PARTS[1:]] + [LENGTH]
    for p, z in zip(PARTS, ends):
        a, z = round(p["at"] * 100), min(round(z * 100), len(tone))
        strong = max(np.percentile(loud[a:z], 95), usual * 0.12)
        on = loud[a:z] > max(strong * 0.25, usual * 0.08)
        on = binary_opening(binary_closing(on, np.ones(9)), np.ones(15))
        bright[a:z] = on * np.clip(0.45 + 0.55 * loud[a:z] / strong, 0, 1.1)
        some = np.percentile(maximum_filter1d(hits[a:z], 15)[::15], 90)
        struck = (hits[a:z] == maximum_filter1d(hits[a:z], 15)) & (hits[a:z] > some)
        last, was = -99, -99.0
        for k in np.flatnonzero(on):
            q = tone[min(a + k + 3, len(tone) - 1)]
            begins = k == 0 or not on[k - 1]
            if (begins or struck[k] or abs(q - was) >= 1) and k - last > 10 and np.ptp(tone[a + k + 3:a + k + 8]) < 0.6:
                notes.append(((a + k) / 100, q, min(1.0, 0.45 + 0.55 * loud[min(a + k + 4, len(loud) - 1)] / strong)))
                last, was = k, q
    return lane_of(tone), bright, notes


def packed(x, most=255):
    return base64.b64encode(np.clip(np.round(x), 0, most).astype("u1").tobytes()).decode()


def main(whole, stems, out, words=None):
    whole, out = Path(whole), Path(out)
    out.mkdir(parents=True, exist_ok=True)
    t, old = clock()
    # After the last beat the count goes on as slowly as it does everywhere else without one, and not slower and slower: we ride over it.
    b = old.copy()
    rate = np.gradient(old, t)
    end = np.searchsorted(t, 3064.0)
    b[end:] = b[end] + np.r_[0, np.cumsum(np.maximum(rate[end:-1], COAST) * 0.01)]
    # The canvas is told when each beat is, and counts evenly between them.
    count = np.round(np.interp(np.arange(int(np.interp(LENGTH, t, b)) + 1), b, t), 4)
    kept = whole.parent / "kept"
    kept.mkdir(exist_ok=True)
    lanes, bright, begins = fire(stems, kept)

    # What lifts the ground: RISE_BEAT rows a beat, each the middle of what lies in it.
    sheet = np.memmap(whole / "sheet.bin", "<f2", "r").reshape(-1, FINE, 4)
    fine = (np.arange((len(count) - 1) * RISE_BEAT * 4) + 0.5) / (RISE_BEAT * 4)
    k = np.clip(np.interp(np.interp(fine, np.arange(len(count)), count), t, old) * PER_BEAT, 0, len(sheet) - 1.001)
    i, u = k.astype(int), (k % 1)[:, None]
    rise = np.concatenate([(sheet[i[z], :, 1].astype("f4") * (1 - u[z]) + sheet[i[z] + 1, :, 1].astype("f4") * u[z]).reshape(-1, 4, RISE_WIDE, FINE // RISE_WIDE).mean((1, 3))
                           for z in (slice(a, a + 8192) for a in range(0, len(k), 8192))])

    # The squares: each at its own moment.
    drums, notes = {}, []
    was = {n: np.fromfile(whole / f"{n}.bin", "<f4").reshape(-1, LANES, 4) for n in ("near", "high")}
    for name in was:
        for row, lane in zip(*np.nonzero(was[name][:, :, 1])):
            kind, strength, later, _ = (float(v) for v in was[name][row, lane])
            if KINDS[int(kind)] == "bass":
                continue
            s = float(np.interp((row + later) / 4, old, t))
            if s >= LENGTH:
                continue
            if name == "high":
                notes.append([round(s, 3), 0.2, 60 + int(lane), min(1.0, round(strength, 2)), "high"])
            else:
                drums[round(s, 3), {"hat": "other"}.get(KINDS[int(kind)], KINDS[int(kind)])] = min(1.0, round(strength, 2))
    for s, tone, strength in begins:
        notes.append([round(s, 3), 0.3, 24 + round(float(tone), 2), round(float(strength), 2), "bass"])
    starts = [s[0] for s in ROUTE["sections"]] + [LENGTH]
    lines = [q for f in sorted(Path(words).glob("*-lines.json")) for q in json.loads(f.read_text(encoding="utf-8"))] if words else []
    show = {**ROUTE["show"], "words": [{"text": q["text"], "from": q["from_"], "to": q["to"]} for q in sorted(lines, key=lambda q: q["from_"])]}
    few = [next(p for p in reversed(PARTS) if p["at"] <= (s + z) / 2).get("few", False) for s, z in zip(starts, starts[1:])]
    json.dump({"title": "Orb Mix", "length": LENGTH, "measures": count[::4].tolist(), "beats": count.tolist(), "drums": sorted([s, k, v] for (s, k), v in drums.items()),
               "notes": sorted(notes), "voice": [], "big": [], "route": ROUTE["route"],
               "sections": [dict(start=s, end=z, intensity=i, alike=str(n), name="") for n, ((s, i, *_), z) in enumerate(zip(ROUTE["sections"], starts[1:]))],
               "looks": [dict(ROUTE["colors"][name], few=f) for (_, _, name), f in zip(ROUTE["sections"], few)], "show": show,
               "bass": {"rate": 100, "rows": packed(np.stack([(lanes - LEFT) / STEP * 4, bright * 200], 1))}, "rise": {"per_beat": RISE_BEAT, "wide": RISE_WIDE, "rows": packed(rise * 5)}}, open(out / "map.json", "w", encoding="utf-8"))
    if not (out / "song.wav").exists():
        os.link(whole / "song.wav", out / "song.wav")
    used = np.interp([3, 50, 97], np.linspace(0, 100, (bright > 0).sum()), np.sort(lanes[bright > 0]))
    print(len(drums), "strikes,", len(begins), "notes of the bass,", len(notes) - len(begins), "high ones; fire for %.0f%% of the time, lanes" % ((bright > 0).mean() * 100), used.round(1))


if __name__ == "__main__":
    main(*sys.argv[1:])
