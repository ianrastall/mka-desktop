"""Lays out the whole Orb Mix on the flight of Voyager 2, for the theremin canvas.

    uv run --with numpy --with scipy python mix/make_orb.py STEMS_FOLDER MUSIC.wav VOYAGER_FOLDER SONG_FOLDER

STEMS_FOLDER holds 00.npz, 01.npz ...: drums, bass, other and vocals of 120 s each. VOYAGER_FOLDER is what canvases/tools/read_voyager.py wrote.
The plan is docs/orb-mix.md. SONG_FOLDER holds the recording: keep it out of Git.
"""
import hashlib
import inspect
import json
import pickle
import subprocess
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import gaussian_filter, gaussian_filter1d, maximum_filter1d, uniform_filter1d

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "canvases" / "tools"))
import hear
from hear import FINE, LANES, RATE, bass_line, held, loudness, spectrum, strikes, swoops
from make_voyage import AU, MOONS, NAMES, Table

LENGTH = 3131.5
STEP = 60                              # Moments a second while the sheet is worked out,
PER_BEAT = 32                          # lines of it in a beat when it is written,
ROWS = 30                              # and rows of the flight a second.
KINDS = ["bass", "kick", "snare", "hat", "high"]

# The beat: from, to, how long a beat is, and where a bar begins. Measured; build/orb/mix/beats.py. In between it slows down and coasts.
BEATS = [(140, 562, 0.460670, 140.388), (681, 921, 0.435350, 706.017), (1111, 1380, 0.509814, 1110.86), (1384, 1430, 0.617062, 1385.677), (1432, 1498.5, 0.509879, 1431.948), (1500.5, 1625, 0.492146, 1500.210),
         (1656, 2177, 0.521853, 1815.96), (2396, 2560, 0.566920, 2480.506), (2564, 2732, 0.566332, 2562.241), (2738, 3064, 0.601836, 2738.015)]
COAST = 0.62                           # Beats a second where there is no beat.
# How much later or earlier than that grid the beat comes, in thousandths of a second, where it wanders.
WANDERS = [(140, 8), (212, 5), (260, -1), (330, -8), (368, -5), (404, 2), (440, 1), (500, 5), (548, 1), (562, 1), (681, 14), (700, 8), (712, -1), (736, -7), (772, -1), (820, 4), (832, -12), (856, -13), (868, -9), (880, 13), (921, 24), (930, 0),
           (2738, 0), (2762, 34), (2786, 12), (2822, 11), (2846, -24), (2858, -25), (2882, 8), (2894, 12), (2918, -18), (2942, -30), (2966, -28), (2978, 0), (3002, 12), (3014, 33), (3064, 50), (3080, 0)]

BLUE = dict(bass=(0.12, 0.34, 1.0), kick=(1.0, 1.0, 1.0), snare=(0.80, 0.92, 1.0), hat=(0.50, 0.74, 0.95), high=(0.16, 1.0, 0.66))
WARM = dict(bass=(1.0, 0.30, 0.08), kick=(1.0, 0.93, 0.84), snare=(1.0, 0.86, 0.70), hat=(0.8, 0.66, 0.52), high=(0.40, 0.80, 1.0))
GOLD = dict(bass=(0.95, 0.45, 0.12), kick=(1.0, 0.95, 0.85), snare=(1.0, 0.80, 0.45), hat=(0.55, 0.62, 0.72), high=(0.30, 0.85, 1.0))
PALE = dict(bass=(0.10, 0.55, 0.80), kick=(0.92, 1.0, 1.0), snare=(0.70, 0.96, 0.95), hat=(0.45, 0.75, 0.80), high=(0.75, 1.0, 0.55))
DEEP = dict(bass=(0.42, 0.20, 1.0), kick=(1.0, 1.0, 1.0), snare=(0.60, 0.80, 1.0), hat=(0.40, 0.58, 1.0), high=(0.30, 1.0, 0.95))
# What leads in each part, and how it looks. dent, glides, held: how deep or how high in the measure of the canvas; without them that is not drawn.
PARTS = [
    dict(name="Leaving the Earth", at=0, dent=30, slow=True, line=(0.14, 0.30, 0.55), bass=(0.20, 0.45, 1.0), glide=(0.45, 0.72, 1.0), lights=BLUE),
    dict(name="The way to Jupiter", at=140, dent=8, glides=46, high=1.0, high_many=1.12, drums=0.75, few=True, sharp=1.5, shine=4.2, line=(0.14, 0.38, 0.62), bass=(0.20, 0.45, 1.0), glide=(1.0, 0.62, 0.24), lights=BLUE),
    dict(name="Jupiter ahead", at=564, held=14, broad=True, high=0.75, high_many=1.5, shine=0.9, line=(0.24, 0.32, 0.44), bass=(0.9, 0.4, 0.2), glide=(1.0, 0.60, 0.26), lights=WARM),
    dict(name="Jupiter", at=679, dent=40, river=True, bass_top=24, swell=0.30, walls=34, drums=0.8, late=True, high=1.0, sharp=1.8, shine=4.6, line=(0.40, 0.33, 0.30), bass=(1.0, 0.36, 0.12), glide=(1.0, 0.44, 0.13), lights=WARM),
    dict(name="Nothing", at=921, high=0.9, high_many=1.55, line=(0.20, 0.26, 0.36), bass=(0.28, 0.36, 1.0), glide=(1.0, 0.62, 0.20), lights=BLUE),
    dict(name="Saturn", at=1108, dent=28, glides=30, bass_wide=True, drums=1.0, high=1.0, sharp=1.6, shine=3.4, line=(0.16, 0.42, 0.72), bass=(0.28, 0.36, 1.0), glide=(1.0, 0.62, 0.20), lights=BLUE),
    dict(name="The rings and moons of Saturn", at=1377, dent=14, glides=26, drums=1.0, bend=15, high=0.9, line=(0.46, 0.38, 0.24), bass=(0.95, 0.45, 0.12), glide=(1.0, 0.72, 0.34), lights=GOLD),
    dict(name="The long way", at=1656, dent=13, held=34, bass_top=33, drums=0.72, few=True, high=1.0, sharp=2.1, shine=6.0, line=(0.12, 0.36, 0.50), bass=(0.28, 0.36, 1.0), glide=(1.0, 0.66, 0.26), glide_to=(0.36, 0.95, 0.90), lights=BLUE),
    dict(name="Uranus", at=2177, held=44, broad=True, high=0.8, sharp=1.7, shine=3.0, line=(0.16, 0.40, 0.44), bass=(0.10, 0.55, 0.80), glide=(0.50, 1.0, 0.94), lights=PALE),
    dict(name="The way to Neptune", at=2396, dent=26, held=16, bass_top=33, bass_wide=True, drums=0.85, high=1.1, sharp=2.0, shine=3.4, line=(0.12, 0.34, 0.60), bass=(0.10, 0.50, 0.90), glide=(0.50, 0.90, 1.0), glide_to=(0.34, 0.60, 1.0), lights=PALE),
    dict(name="Neptune", at=2734, dent=36, held=22, glides=26, river=True, bass_top=33, swell=0.2, drums=1.0, bend=12, high=1.1, sharp=1.9, shine=4.2, line=(0.16, 0.34, 0.80), bass=(0.46, 0.24, 1.0), glide=(0.42, 0.72, 1.0), lights=DEEP),
    dict(name="The end", at=3064, held=20, broad=True, high=0.8, line=(0.12, 0.22, 0.44), bass=(0.30, 0.24, 0.8), glide=(0.42, 0.66, 1.0), lights=DEEP),
]

# The flight: second, planet, and near(): asinh(time to the nearest point / time it takes to go by). None is where the plane of Saturn's rings is crossed.
WAY = [(0, "Earth", 0.7), (140, "Earth", 4.6), (560, "Jupiter", -4.2), (681.64, "Jupiter", -1.5), (761.74, "Jupiter", -0.25), (921, "Jupiter", 1.1), (1060, "Saturn", -4.4), (1096.6, "Saturn", -3.3), (1176.1, "Saturn", -0.92),
       (1377.8, "Saturn", None), (1600, "Saturn", 3.4), (2090, "Uranus", -4.6), (2177, "Uranus", -2.8), (2290, "Uranus", -0.2), (2396, "Uranus", 2.0), (2690, "Neptune", -5.0), (2734, "Neptune", -4.2), (2880, "Neptune", -1.2),
       (2940, "Neptune", 0.0), (3010, "Neptune", 1.4), (3062, "Neptune", 2.9), (3132, "Neptune", 4.3)]
# Where we look, along the horizon: from, to, and a direction or a planet, with how far that is from the middle of the picture. Between two of them we turn.
LOOK = [(0, 145, "Earth", [(0, 10)]), (340, 905, "Jupiter", [(0, -13), (681.64, -13), (761.74, 7)]), (1075, 1176, -115.3, None), (1215, 1560, "Saturn", [(0, 14)]), (1790, 2205, -88.6, None),
        (2245, 2325, "Uranus", [(0, 10)]), (2560, 2850, -72.0, None), (2895, 3000, "Neptune", [(0, 0)]), (3066, 3132, 97.0, None)]
# Degrees from top to bottom; how high we are over the sheet; how many degrees we look down; how much of the sheet there is.
VIEW = [(0, 58), (590, 58), (676, 38), (930, 38), (1085, 58), (2150, 58), (2230, 50), (2400, 50), (2520, 58), (2734, 58), (2900, 64), (2960, 64), (3062, 76)]
HEIGHT = [(0, 70), (140, 66), (590, 62), (676, 88), (930, 88), (1085, 62), (1377, 62), (1400, 74), (1650, 74), (1700, 66), (1862, 66), (1882, 118), (1965, 118), (1990, 66), (2170, 66), (2230, 110), (2390, 110), (2450, 64), (2734, 64), (2800, 74), (2930, 92), (3062, 60)]
DOWN = [(0, 12), (140, 10), (590, 10), (676, 6), (930, 6), (1085, 10), (1377, 10), (1400, 11), (1650, 11), (1700, 10), (1862, 10), (1882, 17), (1965, 17), (1990, 10), (2170, 10), (2240, 1), (2335, 1), (2450, 9), (2734, 9), (2800, 10), (2880, 17), (2950, 17), (3062, -6), (3120, -8)]
SHEET = [(0, 0), (30, 0), (150, 1), (3064, 1), (3118, 0)]


def between(keys, t):
    """From key to key, softly."""
    at, to = np.array(keys, float).T
    k = np.clip(np.searchsorted(at, t, side="right") - 1, 0, len(at) - 2)
    u = np.clip((t - at[k]) / (at[k + 1] - at[k]), 0, 1)
    return to[k] + (to[k + 1] - to[k]) * u * u * (3 - 2 * u)


def soft(a, b, x):
    x = np.clip((x - a) / (b - a), 0, 1)
    return x * x * (3 - 2 * x)


def clock():
    """The count of beats at every hundredth of a second."""
    t = np.arange(0, LENGTH + 10, 0.01)
    late = np.interp(t, *np.array(WANDERS, float).T) / 1000
    b = np.full(len(t), np.nan)
    last = None
    for a, z, long_, zero in BEATS:
        on = (t >= a) & (t <= z)
        mine = (t - zero - late) / long_
        if last is None:                                # Before the first beat.
            rate = COAST + (1 / long_ - COAST) * soft(a - 8, a, t)
            before = np.cumsum(rate) * 0.01
            i = np.searchsorted(t, a)
            shift = np.ceil((before[i] - mine[i]) / 4) * 4
            b[:i] = before[:i] * (mine[i] + shift) / before[i]
        else:
            i, j, r0, r1 = last[0], np.searchsorted(t, a), last[1], 1 / long_
            gap = t[j] - t[i]
            down, up = 1 - soft(t[i], t[i] + min(7, gap / 2), t[i:j + 1]), soft(t[j] - min(5, gap / 2), t[j], t[i:j + 1])
            fixed, free = (down * r0 + up * r1).sum() * 0.01, np.maximum(1 - down - up, 0).sum() * 0.01
            want = b[i] + fixed + free * (COAST if gap > 14 else (r0 + r1) / 2)
            shift = np.round((want - mine[j]) / 4) * 4
            if mine[j] + shift - b[i] < fixed * 0.5:
                shift += 4
            rate = down * r0 + up * r1 + np.maximum(1 - down - up, 0) * (COAST if gap > 14 else (r0 + r1) / 2)
            way = np.cumsum(rate) * 0.01
            b[i:j + 1] = b[i] + (way - way[0]) * (mine[j] + shift - b[i]) / (way[-1] - way[0])
        b[on] = mine[on] + shift
        last = np.flatnonzero(on)[-1], 1 / long_
    i = last[0]
    rate = np.interp(t[i:], [t[i], t[i] + 50], [last[1], 0.05])
    b[i:] = b[i] + np.cumsum(rate) * 0.01 - rate[0] * 0.01
    assert np.isfinite(b).all() and (np.diff(b) > 0).all(), "the beat runs backwards"
    return t, b


def flight(folder, t):
    """Where everything is, at the moments t, from the craft; and where we look."""
    craft = Table(folder / "craft.csv")
    planets = {n: Table(folder / f"{n}.csv") for n in NAMES}
    tables = {n: [Table(folder / f"craft-{n}-{k}.csv") for k in ("wide", "close")] for n in NAMES}
    when, takes = {}, {}
    for n in NAMES:
        c = tables[n][1]
        d = np.linspace(c.t[0], c.t[-1], 400001)
        p, v = c.at(d)
        r = np.linalg.norm(p, axis=1)
        k = r.argmin()
        when[n], takes[n] = d[k], r[k] / np.linalg.norm(v[k]) / 86400

    def seen(n, d):
        out = craft.at(d)[0] - planets[n].at(d)[0]
        for finer in tables[n]:
            on = finer.has(d)
            if on.any():
                out[on] = finer.at(d[on])[0]
        return out

    near = lambda n, d: np.arcsinh((d - when[n]) / takes[n])
    # The plane of the rings: where the craft goes from one side to the other.
    d = when["Saturn"] + takes["Saturn"] * np.sinh(np.linspace(-1.5, 1.5, 6001))
    a, e = np.radians([40.59, 83.54])
    pole = np.array([np.cos(e) * np.cos(a), np.cos(e) * np.sin(a), np.sin(e)])
    tilt = np.radians(23.4392911)
    pole = np.array([pole[1] * np.cos(tilt) + pole[2] * np.sin(tilt), pole[2] * np.cos(tilt) - pole[1] * np.sin(tilt), pole[0]])
    side = seen("Saturn", d) @ pole
    crossing = [near("Saturn", d[k]) for k in np.flatnonzero(np.diff(np.sign(side)))]
    print("the plane of the rings is crossed at", np.round(crossing, 2))

    # A count that grows evenly with how many times nearer or further everything gets, from the Earth to Neptune.
    grid, count, whole = [], [], 0.0
    for i, n in enumerate(NAMES):
        m = NAMES[i + 1] if i < 4 else None
        end = when[m] if m else when[n] + takes[n] * np.sinh(6)
        days = when[n] + takes[n] * np.sinh(np.linspace(0, near(n, end), 8000))
        if m:
            days = np.unique(np.concatenate([days, when[m] + takes[m] * np.sinh(np.linspace(near(m, when[n]), 0, 8000))]))
        c = near(n, days) + (near(m, days) - near(m, days[0]) if m else 0)
        grid.append(days)
        count.append(c + whole)
        whole += c[-1]
    grid, count = np.concatenate(grid), np.concatenate(count)
    keys = [(s, when[n] + takes[n] * np.sinh(crossing[-1] if v is None else v)) for s, n, v in WAY]
    days = np.interp(PchipInterpolator([k[0] for k in keys], np.interp([k[1] for k in keys], grid, count))(np.minimum(t, WAY[-1][0])), count, grid)

    where = craft.at(days)[0]
    columns = {"sun": None}
    across = {}
    for n in NAMES:
        rel = seen(n, days)
        on = tables[n][0].has(days)
        where[on] = planets[n].at(days[on])[0] + rel[on]
        for axis in range(3):
            columns[f"{n}{axis}"] = -rel[:, axis]
        columns[f"near-{n}"] = near(n, days)
        across[n] = np.degrees(np.unwrap(np.arctan2(-rel[:, 0], -rel[:, 2])))
    for moon, n in MOONS.items():
        table = Table(folder / f"{moon}.csv")
        rel = seen(n, days)
        on = table.has(days) & tables[n][0].has(days)
        place = np.where(on[:, None], table.at(days)[0] - rel, 0.0)
        r = np.linalg.norm(place, axis=1)
        k = np.flatnonzero(on)[r[on].argmin()]
        print("   %-9s nearest at %d:%02d, %.0f km" % (moon, t[k] // 60, t[k] % 60, r[k]))
        for axis in range(3):
            columns[f"{moon}{axis}"] = place[:, axis]
    for axis in range(3):
        columns[f"at{axis}"] = where[:, axis] / AU
    columns["sun"] = np.linalg.norm(where, axis=1) / AU

    h = None
    for a, z, to, aside in LOOK:
        mine = across[to] - between(aside * 2 if len(aside) == 1 else aside, t) if aside and len(aside) > 1 else across[to] - aside[0][1] if aside else np.full(len(t), float(to))
        if h is None:
            h = mine
        else:
            u = soft(end, a, t)
            k = np.abs(u - 0.5).argmin()
            mine = mine + np.round((h[k] - mine[k]) / 360) * 360
            h = h * (1 - u) + mine * u
        end = z
    h = gaussian_filter1d(h, 1.5 * ROWS)
    turn = np.abs(np.gradient(h, t))
    print("the view turns by at most %.2f degrees a second, at %d:%02d" % (turn.max(), t[turn.argmax()] // 60, t[turn.argmax()] % 60))
    columns["heading"] = h
    return columns, [takes[n] for n in NAMES]


class Sound:
    def __init__(self, folder):
        self.folder, self.kept = Path(folder), {}

    def part(self, name, a, z):
        """An instrument from a to z seconds."""
        a, z = round(a * RATE), round(z * RATE)
        out = np.zeros(z - a, "f4")
        for n in range(max(0, a) // (120 * RATE), (z - 1) // (120 * RATE) + 1):
            file = self.folder / f"{n:02}.npz"
            if not file.exists():
                continue
            if n not in self.kept:
                if len(self.kept) > 5:
                    self.kept.pop(next(iter(self.kept)))
                with np.load(file) as got:
                    self.kept[n] = {k: got[k] for k in got.files}
            x, first = self.kept[n][name], n * 120 * RATE
            i, j = max(a, first), min(z, first + len(x))
            if j > i:
                out[i - a:j - a] = x[i - first:j - first] / 32767
        return out


def shape(part, a, z, sound, usual):
    """What a part does to the sheet from a to z, STEP times a second, and its strikes: (seconds, lane, kind, strength)."""
    n = round((z - a) * STEP)
    dent, lift, glow = (np.zeros((n, FINE), "f4") for _ in range(3))
    now = np.arange(n) / STEP
    of = {k: sound.part(k, a, z) for k in ("drums", "bass", "other", "vocals")}
    marks, said = [], []
    line = lambda x: np.interp(now, np.arange(len(x)) / 100, x)
    lane_of = lambda u: LANES / 2 - 6 + u * 12           # The bass has twelve lanes in the middle.

    def ridge(to, i, c, v):
        j = min(int(c), FINE - 2)
        to[i, j], to[i, j + 1] = max(to[i, j], v * (1 - (c - j))), max(to[i, j + 1], v * (c - j))

    drums = loudness(of["drums"], 0.4)
    full = max(np.percentile(drums, 90), usual["drums"] * 0.25)
    if part.get("drums"):
        for name, low, top, lanes in (("kick", 0, 150, (6, 7)), ("snare", 200, 3000, (3, 4)), ("hat", 6000, 16000, (1,))):
            x = strikes(of["drums"], low, top)
            strong = max(np.percentile(maximum_filter1d(x, 9)[::9], 93), 1e-3)
            peak = np.flatnonzero((x == maximum_filter1d(x, 9)) & (x > strong * 0.45))
            level = np.clip((x[peak] / strong - 0.45) / 0.55, 0, 1)
            here = drums[np.minimum(peak + 10, len(drums) - 1)] / full
            level = level * np.minimum(1, (here * 1.4) ** 3 if part.get("late") else here * 1.6)
            for k, v in zip(peak, level):
                if v > 0.12:
                    for lane in lanes[:1] if part.get("few") else lanes:
                        marks += [(k / 100, lane, name, (0.35 + 0.65 * v) * part["drums"]), (k / 100, LANES - 1 - lane, name, (0.35 + 0.65 * v) * part["drums"])]
                    if part.get("bend"):                 # The kick presses down where its squares are, the snare lifts.
                        for c in (lanes[0] + 1, LANES - 1 - lanes[0]) if name != "hat" else ():
                            i, j = min(int(k * 0.6), n - 1), int(c * FINE / LANES)
                            (dent if name == "kick" else lift)[i, j] += v * part["bend"] * (100 if name == "kick" else 60)
            said.append("%s %d" % (name, (level > 0.12).sum()))
        if part.get("bend"):
            dent, lift = (np.minimum(gaussian_filter(x, (3.0, 3.6)), part["bend"]) for x in (dent, lift))

    if part.get("dent"):
        pitch, loud = bass_line(of["bass"], part.get("bass_top", 24))
        pitch, loud = pitch[:min(len(pitch), len(loud))], loud[:min(len(pitch), len(loud))]
        strong = max(np.percentile(loud, 95), usual["bass"] * 0.12)
        on = loud > max(strong * 0.25, usual["bass"] * 0.05)
        if on.mean() > 0.02:
            low, top = np.percentile(pitch[on], [3, 97])
            across = np.clip((pitch - low) / max(top - low, 3), 0, 1)
            if part.get("river") or part.get("slow"):
                across = gaussian_filter1d(np.interp(np.arange(len(across)), np.flatnonzero(on), across[on]), 60 if part.get("slow") else 4.5)
            mine, river = np.zeros((n, FINE), "f4"), np.zeros((n, FINE), "f4")
            for x in np.arange(0, n - 1, 0.05 if part.get("river") else 1):
                k = x / STEP * 100
                q = min(int(k), len(pitch) - 1)
                if on[q]:
                    c, v = lane_of(np.interp(k, np.arange(len(across)), across)) * FINE / LANES, min(loud[q] / strong, 1.2)
                    if x == int(x):
                        j = min(int(c), FINE - 2)
                        mine[int(x), j] += v * (1 - (c - j))
                        mine[int(x), j + 1] += v * (c - j)
                    if part.get("river"):
                        ridge(river, int(x), c, v)
            mine = gaussian_filter(mine, (40, 12) if part.get("slow") else (4.0, 6.5))
            dent += mine / max(np.percentile(mine.max(1), 99.5), 1e-6) * part["dent"]
            if part.get("river"):
                river = gaussian_filter(river, (1.0, 0.55))
                glow = np.maximum(glow, river / max(np.percentile(river.max(1), 99.5), 1e-6))
            if not part.get("slow"):
                x = strikes(of["bass"], 30, 600)
                turns = np.flatnonzero(np.abs(np.diff(np.round(across * 12))) > 0) if not part.get("river") else np.array([], int)
                hits = np.flatnonzero((x == maximum_filter1d(x, 15)) & (x > np.percentile(maximum_filter1d(x, 15)[::15], 90)))
                last = -99
                for k in np.unique(np.r_[turns, hits]):
                    q = min(k + 4, len(on) - 1)
                    if on[q] and k - last > 10:
                        last = k
                        lane, v = int(np.clip(lane_of(across[q]), 0, LANES - 1)), min(1.0, 0.45 + 0.55 * loud[q] / strong)
                        marks += [(k / 100, lane + d, "bass", v * (1.0 if d == 0 else 0.55)) for d in ((-1, 0, 1) if part.get("bass_wide") else (0,))]
        if part.get("swell"):                            # The deep drum presses down the whole sheet.
            x = strikes(of["drums"], 0, 150)
            dent += (part["swell"] * 6 * part["dent"] * gaussian_filter1d(line(np.clip(x / max(np.percentile(x, 99.7), 1e-3), 0, 1.2)) * np.clip(line(drums) / full, 0, 1), 4.0))[:, None]

    if part.get("walls"):                                # A long noise that swells lifts both sides.
        s, f = spectrum(of["other"], 2048)
        band = np.log10(s[:, (f > 140) & (f < 420)].mean(1) + 1e-3)
        steady = uniform_filter1d(-maximum_filter1d(-band, 21), 60)      # What stays between the strikes.
        low, top = np.percentile(steady, [50, 99])
        up = gaussian_filter1d(line(np.clip((steady - low) / max(top - low, 0.3), 0, 1) ** 1.5), 30)
        side = np.abs((np.arange(FINE) + 0.5) / FINE * 2 - 1)
        lift += part["walls"] * up[:, None] * soft(0.50, 0.95, side)[None, :]

    rest = of["other"] + of["vocals"]
    shining = []
    if part.get("glides"):
        tracks = [q for q in swoops(rest) if q[1].mean() < 49]
        top = np.percentile(np.concatenate([v for _, _, v in tracks]), 90) if tracks else 0
        mine = np.zeros((n, FINE), "f4")
        for when, p, v in tracks:
            x = np.arange(when[0] * 0.6, when[-1] * 0.6)
            h, l = np.interp(x, when * 0.6, p), np.interp(x, when * 0.6, v)
            e = np.clip(1.0 + (l - top) / 24, 0.15, 1.1) * np.minimum(1, np.minimum((x - x[0]) / 8, (x[-1] - x) / 8 + 0.1))
            for i, c, q in zip(x.astype(int), np.clip((h - 15) / 34, 0, 1) * FINE * 0.74 + FINE * 0.13, e):
                if i < n:
                    ridge(mine, i, c, q)
        shining.append((mine, part["glides"], (3.5, 5.0), (0.8, 0.6)))
        said.append("glides %d" % len(tracks))
    if part.get("held"):
        tracks = held(of["other"], usual["held"])
        mine = np.zeros((n, FINE), "f4")
        for i0, i1, tone, v in tracks:
            x = np.arange(i0 * 0.6, i1 * 0.6)
            v = np.interp(x, np.arange(i0, i1) * 0.6, uniform_filter1d(v, 25)) * np.minimum(1, (i1 * 0.6 - x) / 12) * (1 + 0.5 * np.exp(-(x - x[0]) / 14))
            for i, q in zip(x.astype(int), v):
                if i < n:
                    ridge(mine, i, np.interp(tone, [9, 36], [FINE * 0.14, FINE * 0.86]), q)
        shining.append((mine, part["held"], (8.0, 5.0) if part.get("broad") else (2.0, 2.6), (2.0, 0.6) if part.get("broad") else (0.7, 0.45)))
        said.append("held %d" % len(tracks))
    for mine, tall, wide, thin in shining:
        up, bright = gaussian_filter(mine, wide), gaussian_filter(mine, thin)
        lift += up / max(up.max(), 1e-6) * tall
        glow = np.maximum(glow, bright / max(bright.max(), 1e-6))

    if part.get("high"):
        s, f = spectrum(rest, 4096)
        tones = np.arange(24, 60)
        hz = 65.406 * 2 ** (tones / 12)
        bands = np.log1p(np.stack([s[:, (f > h * 2 ** (-1 / 24)) & (f < h * 2 ** (1 / 24))].max(1) for h in hz], 1) * 3)
        rise = np.pad(np.maximum(0, bands[4:] - bands[:-4]), ((2, 2), (0, 0)))
        strong = max(np.percentile(rise, 99.6), usual["rise"] * 0.5) * part.get("high_many", 1.15)
        peaks = (rise == maximum_filter1d(rise, 13, axis=0)) & (rise > strong) & (rise >= maximum_filter1d(rise, 5, axis=1))
        for k, tone in zip(*np.nonzero(peaks)):
            marks.append((k / 100, int(np.interp(tone, [0, len(tones) - 1], [3, LANES - 4])), "high", min(1.0, 0.6 + 0.5 * (rise[k, tone] / strong - 1)) * part["high"]))
        said.append("high %d" % peaks.sum())
    said.append("bass %d" % sum(m[2] == "bass" for m in marks))
    print("%2d:%02d %-30s %s" % (part["at"] // 60, part["at"] % 60, part["name"], ", ".join(said)), flush=True)
    return dent, lift, glow, marks


def alone(part, z, stems, usual, kept):
    """What a part does, from three seconds before it to three after. Kept on the disk, so that only a part that was changed is worked out again."""
    files = [(f.name, f.stat().st_size, f.stat().st_mtime_ns) for f in sorted(Path(stems).glob("[0-9][0-9].npz")) if (int(f.stem) + 1) * 120 > part["at"] - 3 and int(f.stem) * 120 < z + 3]
    own = {k: v for k, v in part.items() if k not in ("line", "bass", "glide", "glide_to", "lights", "sharp", "shine")}
    file = kept / (hashlib.sha1(repr((sorted(own.items()), z, files, sorted((k, round(float(v), 4)) for k, v in usual.items()), inspect.getsource(shape), Path(hear.__file__).read_text(encoding="utf-8"))).encode()).hexdigest() + ".pickle")
    if not file.exists():
        file.write_bytes(pickle.dumps(shape(part, part["at"] - 3.0, z + 3.0, Sound(stems), usual), 5))
    return file


def main(stems, music, tables, out):
    out = Path(out)
    out.mkdir(parents=True, exist_ok=True)
    sound = Sound(stems)
    fine_t, beats = clock()
    beat_at, time_at = lambda s: np.interp(s, fine_t, beats), lambda b: np.interp(b, beats, fine_t)
    print("%.0f beats" % beat_at(LENGTH))

    t = np.arange(0, LENGTH, 1 / ROWS)
    columns, takes = flight(Path(tables), t)
    # What is usual in the whole mix, so that a quiet part stays quiet.
    loud, held_, rises = {"drums": [], "bass": []}, [], []
    level = []
    for a in np.arange(0, LENGTH - 1, 120.0):
        z = min(a + 120, LENGTH)
        got = {k: sound.part(k, a, z) for k in ("drums", "bass", "other", "vocals")}
        for k in loud:
            loud[k].append(loudness(got[k], 0.4)[::10])
        level.append(np.interp(np.arange(0, z - a, 1 / ROWS), np.arange(len(got["bass"][::441])) / 100, uniform_filter1d(loudness(sum(got.values()), 0.3)[:len(got["bass"][::441])], 30)))
        s, f = spectrum(got["other"][:40 * RATE], 8192)
        held_.append(20 * np.log10(s[:, (f > 168) & (f < 1070)].max(1) + 1e-4))
        s = np.log1p(spectrum(got["other"][:40 * RATE], 4096)[0][:, 24:390:4] * 3)
        rises.append(np.percentile(np.maximum(0, s[4:] - s[:-4]), 99.6))
    usual = {k: np.percentile(np.concatenate(v), 90) for k, v in loud.items()}
    usual["held"] = np.percentile(np.concatenate(held_), 95) - 14
    usual["rise"] = np.median(rises)
    level = np.concatenate(level)[:len(t)]
    level = np.pad(level, (0, len(t) - len(level)))
    columns["heard"] = np.clip(1 + 20 * np.log10(level / max(np.percentile(level, 80), 1e-6) + 1e-6) / 34, 0, 1.1)

    # The sheet, line after line, each at the moment it belongs to.
    lines = int(beat_at(LENGTH) * PER_BEAT)
    at = time_at(np.arange(lines) / PER_BEAT)
    whole = np.zeros((lines, FINE, 4), "f4")
    rows = int(beat_at(LENGTH) * 4) + 1
    near, high = np.zeros((rows, LANES, 4), "f4"), np.zeros((rows, LANES, 4), "f4")
    ends = [p["at"] for p in PARTS[1:]] + [LENGTH]
    kept = out / "parts"
    kept.mkdir(exist_ok=True)
    with ProcessPoolExecutor(4) as pool:
        shapes = [pool.submit(alone, part, z, stems, usual, kept) for part, z in zip(PARTS, ends)]
    for part, z, got in zip(PARTS, ends, shapes):
        a = part["at"]
        a0 = a - 3.0
        *layers, marks = pickle.loads(got.result().read_bytes())
        share = soft(a - 1.0, a + 1.0, at) * (1 - soft(z - 1.0, z + 1.0, at)) if a else 1 - soft(z - 1.0, z + 1.0, at)
        on = np.flatnonzero(share > 0)
        k = np.clip((at[on] - a0) * STEP, 0, len(layers[0]) - 1.001)
        i, u = k.astype(int), (k % 1)[:, None]
        for c, x in enumerate(layers):
            whole[on, :, c] += (x[i] * (1 - u) + x[i + 1] * u) * share[on][:, None]
        for s, lane, kind, strength in marks:
            s += a0
            if not a <= s < z or not 0 <= lane < LANES:
                continue
            b = beat_at(s) * 4
            r = int(np.floor(b + 0.5))                   # Its row is the nearest; it strikes at its own moment, up to half a row before or after.
            to = high if kind == "high" else near
            if r < rows and strength > to[r, lane, 1]:
                to[r, lane] = KINDS.index(kind), strength, b - r, 0

    # How it all looks: each part's own, and over a few seconds from one to the next.
    for name, size in (("line", 3), ("bass", 3), ("glide", 3), ("sharp", 1), ("shine", 1)):
        def of(p, u=0.0):
            v = p.get(name, {"sharp": 1.6, "shine": 3.4}.get(name))
            return np.array(v if size == 3 else [v], float)
        got = np.zeros((len(t), size))
        for p, z in zip(PARTS, ends):
            a = p["at"]
            share = (soft(a - 3, a + 3, t) if a else 1.0) * (1 - soft(z - 3, z + 3, t) if z < LENGTH else 1.0)
            mine = of(p)[None, :]
            if name == "glide" and "glide_to" in p:
                mine = mine + (np.array(p["glide_to"]) - mine) * soft(a + 0.15 * (z - a), a + 0.85 * (z - a), t)[:, None]
            got += mine * np.asarray(share).reshape(-1, 1)
        for i in range(size):
            columns[f"{name}_color{i}" if size == 3 else name] = got[:, i]
    for kind in KINDS:
        for i in range(3):
            columns[f"light_{kind}{i}"] = sum(((soft(p["at"] - 3, p["at"] + 3, t) if p["at"] else 1.0) * (1 - soft(z - 3, z + 3, t) if z < LENGTH else 1.0)) * p["lights"][kind][i] for p, z in zip(PARTS, ends))
    columns["beat"] = beat_at(t)
    columns["beat_long"] = 1 / np.maximum(np.gradient(beat_at(t), t), 0.05)
    columns["view"] = np.exp(between([(a, np.log(v)) for a, v in VIEW], t))
    for name, keys in (("height", HEIGHT), ("down", DOWN), ("sheet", SHEET)):
        columns[name] = between(keys, t)

    np.stack([np.broadcast_to(c, t.shape) for c in columns.values()], 1).astype("<f4").tofile(out / "flight.bin")
    whole.astype("<f2").tofile(out / "sheet.bin")
    near.astype("<f4").tofile(out / "near.bin")
    high.astype("<f4").tofile(out / "high.bin")
    for file in set(kept.iterdir()) - {got.result() for got in shapes}:
        file.unlink()
    json.dump({"length": LENGTH, "rate": ROWS, "columns": list(columns), "planets": NAMES, "moons": MOONS, "takes": takes, "fine": FINE, "lanes": LANES, "per_beat": PER_BEAT}, open(out / "theremin.json", "w", encoding="utf-8"))
    if not (out / "song.wav").exists():
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", music, "-t", str(LENGTH), "-c:a", "pcm_s16le", str(out / "song.wav")], check=True)


if __name__ == "__main__":
    main(*sys.argv[1:])
