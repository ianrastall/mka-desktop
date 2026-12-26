"""Lays out the whole Orb Mix for the gravity ride: a map for the flight, and the music as it is painted on our way.

    uv run --with numpy --with scipy python mix/make_orb_ride.py WHOLE_FOLDER STEMS_FOLDER SONG_FOLDER [WORDS_FOLDER]

WHOLE_FOLDER is what mix/make_orb.py wrote, STEMS_FOLDER what it read. Then run canvases/tools/add_sound.py SONG_FOLDER.
SONG_FOLDER holds the recording: keep it out of Git. So do the words that are spoken in the mix: each .json file in WORDS_FOLDER whose
name ends in -lines is a list of them, with text, from_ and to. They and what else is written over the picture go into show.json.

The fire is the bass and nothing else, by one rule from the first second to the last: each half tone is the same step to the side,
low to the left and high to the right. A held note runs straight, a slide bends, a new note is a step. Without a bass there is no fire.
"""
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
from make_orb import COAST, FINE, KINDS, LANES, PARTS, PER_BEAT, Sound, clock, hear, soft

LENGTH = 3131.0
EACH, OVER = 40.0, 2.0                 # The bass is followed in stretches of so many seconds, which overlap.
TOP = 36                               # Half tones over 32.7 Hz.
LEFT, STEP = 5.5, 2 / 3                 # The lane of the lowest of them, and how far each half tone lies from the next.
DRUMS = {7: 5, 6: 4, 4: 3, 3: 2, 1: 1}  # The drums make room for it.
FIRE = (1.0, 0.44, 0.13)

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


def paint(lanes, bright, times):
    """The fire on lines that lie at these moments. Between one note and the next it goes straight across."""
    out = np.zeros((len(times), FINE), "f4")
    many = 160                         # So close that a step over the whole width has no gaps.
    fine = np.linspace(0, len(times) - 1, (len(times) - 1) * many + 1)
    k = np.interp(fine, np.arange(len(times)), times) * 100
    c = np.clip(np.interp(k, np.arange(len(lanes)), lanes) * FINE / LANES, 0, FINE - 1.01)
    v = bright[np.clip(np.round(k).astype(int), 0, len(bright) - 1)] * (k < len(bright))
    rows, j = np.round(fine).astype(int), c.astype(int)
    np.maximum.at(out, (rows, j), v * (1 - (c - j)))
    np.maximum.at(out, (rows, j + 1), v * (c - j))
    out = gaussian_filter(out, (1.0, 0.55))
    return out / np.percentile(out.max(1)[out.max(1) > 0], 90)


def main(whole, stems, out, words=None):
    whole, out = Path(whole), Path(out)
    out.mkdir(parents=True, exist_ok=True)
    t, old = clock()
    # After the last beat the count goes on as slowly as it does everywhere else without one, and not slower and slower: we ride over it.
    b = old.copy()
    rate = np.gradient(old, t)
    end = np.searchsorted(t, 3064.0)
    b[end:] = b[end] + np.r_[0, np.cumsum(np.maximum(rate[end:-1], COAST) * 0.01)]
    beat_at, time_at = lambda s: np.interp(s, t, b), lambda x: np.interp(x, b, t)
    lines = int(beat_at(LENGTH) * PER_BEAT)
    at = time_at(np.arange(lines) / PER_BEAT)

    sheet = np.memmap(whole / "sheet.bin", "<f2", "r").reshape(-1, FINE, 4)
    k = np.clip(np.interp(at, t, old) * PER_BEAT, 0, len(sheet) - 1.001)
    i, u = k.astype(int), (k % 1)[:, None, None]
    new = np.zeros((lines, FINE, 4), "<f2")
    for a in range(0, lines, 8192):
        z = slice(a, a + 8192)
        new[z] = sheet[i[z]].astype("f4") * (1 - u[z]) + sheet[i[z] + 1].astype("f4") * u[z]
    kept = whole.parent / "kept"
    kept.mkdir(exist_ok=True)
    lanes, bright, begins = fire(stems, kept)
    new[:, :, 2] = paint(lanes, bright, at)
    new.tofile(out / "sheet.bin")

    # The squares: each at its own moment, in the row nearest to it.
    rows = int(beat_at(LENGTH) * 4) + 1
    near, high = np.zeros((rows, LANES, 4), "<f4"), np.zeros((rows, LANES, 4), "<f4")
    drums, notes = {}, []

    def strike(to, s, lane, kind, strength):
        x = beat_at(s) * 4
        r = int(np.floor(x + 0.5))
        if 0 <= s < LENGTH and r < rows and strength > to[r, lane, 1]:
            to[r, lane] = kind, strength, x - r, 0

    was = {n: np.fromfile(whole / f"{n}.bin", "<f4").reshape(-1, LANES, 4) for n in ("near", "high")}
    for name, to in (("near", near), ("high", high)):
        for row, lane in zip(*np.nonzero(was[name][:, :, 1])):
            kind, strength, later, _ = (float(v) for v in was[name][row, lane])
            if KINDS[int(kind)] == "bass":
                continue
            s = float(np.interp((row + later) / 4, old, t))
            if s >= LENGTH:
                continue
            if name == "high":
                strike(to, s, lane, kind, strength)
                notes.append([round(s, 3), 0.2, 60 + int(lane), round(strength, 2), "high"])
            else:
                strike(to, s, DRUMS[lane] if lane < LANES / 2 else LANES - 1 - DRUMS[LANES - 1 - lane], kind, strength)
                drums[round(s, 3), {"hat": "other"}.get(KINDS[int(kind)], KINDS[int(kind)])] = min(1.0, round(strength, 2))
    for s, tone, strength in begins:
        strike(near, s, int(lane_of(tone)), KINDS.index("bass"), strength)
        notes.append([round(s, 3), 0.3, 24 + int(round(tone)), round(float(strength), 2), "bass"])
    near.tofile(out / "near.bin")
    high.tofile(out / "high.bin")

    count = [float(time_at(x)) for x in range(int(beat_at(LENGTH)) + 1)]
    starts = [s[0] for s in ROUTE["sections"]] + [LENGTH]
    json.dump({"title": "Orb Mix", "length": LENGTH, "measures": [round(s, 4) for s in count[::4]], "beats": [round(s, 4) for s in count], "drums": sorted([s, k, v] for (s, k), v in drums.items()),
               "notes": sorted(notes), "voice": [], "big": [], "route": ROUTE["route"],
               "sections": [dict(start=s, end=z, intensity=i, alike=str(n), name="") for n, ((s, i, *_), z) in enumerate(zip(ROUTE["sections"], starts[1:]))]}, open(out / "map.json", "w", encoding="utf-8"))
    # The colors, twice a second, softly from one part to the next.
    when = np.arange(0, LENGTH + 30, 0.5)
    looks = {n: np.zeros((len(when), 3)) for n in ("line", *KINDS)}
    for (s, _, name), z in zip(ROUTE["sections"], starts[1:]):
        share = (soft(s - 3, s + 3, when) if s else 1.0) * (1 - soft(z - 3, z + 3, when) if z < LENGTH else 1.0)
        for n in looks:
            looks[n] += np.asarray(share).reshape(-1, 1) * np.array(ROUTE["colors"][name][n])
    json.dump({"fine": FINE, "lanes": LANES, "per_beat": PER_BEAT, "rate": 30, "beats": [round(float(beat_at(k / 30)), 5) for k in range(int((LENGTH + 8) * 30))], "glow": FIRE,
               "looks_rate": 2, "line": looks["line"].round(3).tolist(), "lights": [looks[n].round(3).tolist() for n in KINDS]}, open(out / "way.json", "w", encoding="utf-8"))
    lines = [q for f in sorted(Path(words).glob("*-lines.json")) for q in json.loads(f.read_text(encoding="utf-8"))] if words else []
    json.dump({**ROUTE["show"], "words": [{"text": q["text"], "from": q["from_"], "to": q["to"]} for q in sorted(lines, key=lambda q: q["from_"])]}, open(out / "show.json", "w", encoding="utf-8"))
    if not (out / "song.wav").exists():
        os.link(whole / "song.wav", out / "song.wav")
    used = np.interp([3, 50, 97], np.linspace(0, 100, (bright > 0).sum()), np.sort(lanes[bright > 0]))
    print(len(drums), "strikes,", len(begins), "notes of the bass,", len(notes) - len(begins), "high ones; fire for %.0f%% of the time, lanes" % ((bright > 0).mean() * 100), used.round(1))


if __name__ == "__main__":
    main(*sys.argv[1:])
