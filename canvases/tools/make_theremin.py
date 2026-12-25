"""Listens to a stretch of music and lays it out for the theremin canvas, on the way of Voyager 2.

    uv run --with numpy --with scipy --with soundfile python canvases/tools/make_theremin.py STEMS.npz MUSIC.wav VOYAGER_FOLDER SONG_FOLDER --zero=SECONDS --beat=SECONDS --first=SECONDS --bars=N --lead=BARS [--place=saturn|uranus|jupiter]

STEMS holds drums, bass, other and vocals (44.1 kHz, one channel) of MUSIC, from the same moment on. --zero is a first beat of a bar, --beat how long a beat is; the film begins
--lead bars before that and lasts --bars bars. --place is a part of the flight and what leads there: see PLACES. VOYAGER_FOLDER is what read_voyager.py wrote.

Nothing of the recording but song.wav itself goes into SONG_FOLDER. Keep that folder out of Git.
"""
import json
import subprocess
import sys
from pathlib import Path

import numpy as np
from scipy.ndimage import gaussian_filter, median_filter, uniform_filter1d

sys.path.insert(0, str(Path(__file__).parent))
from make_voyage import MOONS, AU, Table, unit

RATE, HOP = 44100, 441                 # The sound is looked at 100 times a second.
LANES = 32                             # Squares across. The middle of the sheet is between 15 and 16.
FINE = 128                             # Places across the sheet, for its height.
# Where we are, what bends the sheet most, and how it looks. eyes: seconds, height, degrees down. view: degrees from top to bottom.
# part: which part of the way past a planet, as asinh(time to the nearest point / time it takes to go by).
# aside: how many degrees the planet is from the middle of the picture at the beginning and at the end; without it the view stands still.
PLACES = {
    "saturn": dict(leads="glides", bass_top=24, sharp=1.6, shine=3.4, drums=1.0, deep=28, tall=30, view=58, planet="Saturn", part=(-3.3, -0.92), line=(0.16, 0.42, 0.72), bass=(0.28, 0.36, 1.0), first=(1.0, 0.62, 0.20), last=(1.0, 0.62, 0.20), eyes=[[0, 62, 10]]),
    # From the gold of Saturn to the pale green of Uranus. We rise when the bass leaves and the tune is alone.
    "uranus": dict(leads="tune", bass_top=33, sharp=2.1, shine=6.0, drums=0.72, deep=13, tall=34, view=58, line=(0.12, 0.36, 0.50), bass=(0.28, 0.36, 1.0), first=(1.0, 0.66, 0.26), last=(0.36, 0.95, 0.90), eyes=[[0, 66, 10], [46, 66, 10], [66, 118, 17]]),
    # Voyager 2 stayed far from Jupiter, so the view is narrow. The bass slides: it is a river in a canyon, and the deep drum presses down the whole sheet.
    "jupiter": dict(leads="bass", bass_top=24, sharp=1.8, shine=4.6, drums=0.8, deep=40, tall=30, view=38, planet="Jupiter", part=(-1.5, -0.25), aside=(-13, 7), swell=0.30,
                    line=(0.40, 0.33, 0.30), bass=(1.0, 0.36, 0.12), first=(1.0, 0.44, 0.13), last=(1.0, 0.44, 0.13), eyes=[[0, 88, 6]], colors=dict(bass=(1.0, 0.30, 0.08), kick=(1.0, 0.93, 0.84), snare=(1.0, 0.86, 0.70), hat=(0.8, 0.66, 0.52), high=(0.40, 0.80, 1.0))),
}
CROSSING = (0.31, 0.46)                # Which part of the days from Saturn to Uranus the sample of that way shows.
COLORS = dict(bass=(0.12, 0.34, 1.0), kick=(1.0, 1.0, 1.0), snare=(0.80, 0.92, 1.0), hat=(0.50, 0.74, 0.95), high=(0.16, 1.0, 0.66))


def spectrum(x, n):
    w = np.hanning(n).astype("f4")
    padded = np.lib.stride_tricks.sliding_window_view(np.pad(x, (n // 2, n // 2)), n)[::HOP]
    return np.concatenate([np.abs(np.fft.rfft(part * w, axis=1)).astype("f4") for part in np.array_split(padded, 12)]), np.fft.rfftfreq(n, 1 / RATE)


def strikes(x, low, high):
    s, f = spectrum(x, 1024)
    s = np.log1p(s[:, (f >= low) & (f < high)] * 4)
    return np.maximum(0, np.diff(s, axis=0, prepend=s[:1])).mean(1)


def loudness(x, seconds=0.05):
    n = int(seconds * RATE)
    return np.sqrt(np.maximum(uniform_filter1d(x.astype("f8") ** 2, n)[::HOP], 0))


def bass_line(x, top):
    """The pitch of the bass at every moment, in half tones over 32.7 Hz, and how loud it is."""
    s, f = spectrum(x, 8192)
    tones = np.arange(0, top, 0.25)
    hz = 32.703 * 2 ** (tones / 12)
    s = np.log1p(s)
    score = np.zeros((len(s), len(hz)), "f4")
    for k, w in ((1, 1.0), (2, 0.8), (3, 0.55), (4, 0.3)):
        at = hz * k / f[1]
        i = at.astype(int)
        score += w * (s[:, i] * (1 - (at - i)) + s[:, i + 1] * (at - i))
    best = median_filter(tones[score.argmax(1)], 9)
    return best, loudness(x)


def swoops(x):
    """Tones that glide, as a theremin does: lists of (moment, half tones over 100 Hz, strength). A tone that holds its pitch is left out."""
    s, f = spectrum(x, 2048)
    keep = (f > 250) & (f < 3400)
    s, f = 20 * np.log10(s[:, keep] + 1e-4), f[keep]
    over = s - median_filter(s, (1, 15))
    tone = 12 * np.log2(f / 100)
    alive, done = [], []
    for i, (row, high) in enumerate(zip(s, over)):
        k = np.flatnonzero((high[1:-1] > 9) & (row[1:-1] >= row[:-2]) & (row[1:-1] > row[2:])) + 1
        a, b, c = row[k - 1], row[k], row[k + 1]
        place = np.interp(k + 0.5 * (a - c) / (a - 2 * b + c - 1e-6), np.arange(len(f)), tone)
        free = set(range(len(k)))
        going = []
        for track in alive:
            (i1, p1, _), (i0, p0, _) = track[-1], track[max(-6, -len(track))]
            ahead = p1 + (p1 - p0) / max(i1 - i0, 1) * (i - i1)
            near = min(free, key=lambda j: abs(place[j] - ahead), default=None)
            if near is not None and abs(place[near] - ahead) < 0.75:
                free.discard(near)
                track.append((i, place[near], row[k[near]]))
                going.append(track)
            elif i - i1 < 5:
                going.append(track)
            else:
                done.append(track)
        alive = going + [[(i, place[j], row[k[j]])] for j in free]
    good = []
    for track in done + alive:
        t, p, v = np.array(track).T
        if len(t) < 22:
            continue
        p = uniform_filter1d(p, 7)
        way, wild = p.max() - p.min(), np.abs(np.diff(p, 2)).mean()
        if way > 3.5 and wild < 0.12 and np.abs(np.gradient(p, t)).mean() > 0.035:
            good.append((t, p, v))
    return good


def held(x):
    """Tones that are held: lists of (first moment, last moment, half tones over 100 Hz, strength at each moment)."""
    s, f = spectrum(x, 8192)
    tones = np.arange(9, 42)                            # 168 to 1070 Hz
    s = 20 * np.log10(s + 1e-4)
    level = np.stack([s[:, (f > 100 * 2 ** ((k - 0.45) / 12)) & (f < 100 * 2 ** ((k + 0.45) / 12))].max(1) for k in tones], 1)
    level = uniform_filter1d(level, 9, axis=0)
    beside = np.maximum(np.pad(level, ((0, 0), (1, 0)), constant_values=-99)[:, :-1], np.pad(level, ((0, 0), (0, 1)), constant_values=-99)[:, 1:])
    top = np.percentile(level, 99.5)
    notes = []
    for k in range(len(tones)):
        good = (level[:, k] > beside[:, k] + 2.0) & (level[:, k] > top - 19)
        good = median_filter(good.astype("u1"), 21).astype(bool)
        edges = np.flatnonzero(np.diff(np.r_[0, good.astype(int), 0]))
        for a, b in zip(edges[::2], edges[1::2]):
            jumps = level[a:b, k] - np.r_[np.repeat(level[a, k], 12), level[a:b, k]][:b - a]     # A tone struck again is a new one.
            cuts = [a]
            for i in np.flatnonzero(jumps > 7):
                if i + a - cuts[-1] > 40:
                    cuts.append(int(i + a))
            for c, d in zip(cuts, cuts[1:] + [b]):
                if d - c >= 32:
                    notes.append((c, d, float(tones[k]), np.clip(1 + (level[c:d, k] - top) / 24, 0, 1.1)))
    # What sounds along an octave or a twelfth over another tone, and is weaker, is its overtone.
    keep = []
    for n in notes:
        under = [m for m in notes if n[2] - m[2] in (12, 19, 24) and abs(m[0] - n[0]) < 12 and m[3].mean() > n[3].mean()]
        if not under:
            keep.append(n)
    return keep


def crossing(folder, moments):
    """The same columns as voyage(), between Saturn and Uranus, where there is nothing but the stars and the Sun behind us."""
    a, b = [(lambda c: c.t[np.linalg.norm(c.p, axis=1).argmin()])(Table(folder / f"craft-{n}-close.csv")) for n in ("Saturn", "Uranus")]
    t = a + (b - a) * np.linspace(*CROSSING, moments)
    where = Table(folder / "craft.csv").at(t)[0]
    to = unit(Table(folder / "Uranus.csv").at(t)[0] - where)
    lon = np.degrees(np.unwrap(np.arctan2(to[:, 0], to[:, 2])))
    sun = np.linalg.norm(where, axis=1) / AU
    far = np.linalg.norm(Table(folder / "Uranus.csv").at(t)[0] - where, axis=1) / AU
    print("   %.1f to %.1f au from the Sun, Uranus %.1f to %.1f au ahead, at %.1f and %.1f across" % (sun[0], sun[-1], far[0], far[-1], lon[0], lon[-1]))
    return ["sun", "at0", "at1", "at2"], np.concatenate([sun[:, None], where / AU], 1).astype("<f4"), {}, None, lon, None


def voyage(folder, moments, planet, part):
    """The columns of voyager.gd for the way past a planet, one row for each moment."""
    close, wide = Table(folder / f"craft-{planet}-close.csv"), Table(folder / f"craft-{planet}-wide.csv")
    t = np.linspace(close.t[0], close.t[-1], 400001)
    p, v = close.at(t)
    r = np.linalg.norm(p, axis=1)
    k = r.argmin()
    when, takes = t[k], r[k] / np.linalg.norm(v[k]) / 86400
    near = np.linspace(*part, moments)
    t = when + takes * np.sinh(near)
    rel = np.where(close.has(t)[:, None], close.at(t)[0], wide.at(t)[0])
    where = Table(folder / f"{planet}.csv").at(t)[0] + rel
    to = -unit(rel)
    lon = np.degrees(np.unwrap(np.arctan2(to[:, 0], to[:, 2])))
    lat = np.degrees(np.arcsin(to[:, 1]))
    r = np.linalg.norm(rel, axis=1)
    wide_ = 2 * np.degrees(np.arcsin({"Saturn": 60268, "Jupiter": 71492}[planet] / r))
    for i in np.linspace(0, moments - 1, 9).astype(int):
        print("   %s after %5.1f s: %7.0f km, %4.1f degrees wide, at %6.1f across and %5.1f up" % (planet, i / 60, r[i], wide_[i], lon[i], lat[i]))
    names, columns = ["sun"], [np.linalg.norm(where, axis=1) / AU]
    for name, group in (("at", where / AU), (planet, -rel)):
        for axis in range(3):
            names.append(f"{name}{axis}")
            columns.append(group[:, axis])
    names.append(f"near-{planet}")
    columns.append(near)
    moons = {m: p for m, p in MOONS.items() if p == planet}
    for moon in moons:
        table = Table(folder / f"{moon}.csv")
        assert table.has(t).all(), moon
        place = table.at(t)[0] - rel
        away = np.linalg.norm(place, axis=1)
        print("   %s nearest after %.1f s: %.0f km" % (moon, away.argmin() / 60, away.min()))
        for axis in range(3):
            names.append(f"{moon}{axis}")
            columns.append(place[:, axis])
    return names, np.stack(columns, 1).astype("<f4"), moons, takes, lon, wide_


def main(stems, music, tables, out, **ask):
    out = Path(out)
    out.mkdir(parents=True, exist_ok=True)
    zero, beat, first, bars, lead = float(ask["zero"]), float(ask["beat"]), float(ask["first"]), int(ask["bars"]), int(ask["lead"])
    place = PLACES[ask.get("place", "saturn")]
    begin, length = zero - lead * 4 * beat, bars * 4 * beat
    z = np.load(stems)
    a = round((begin - first) * RATE)
    n = round(length * RATE)
    assert a >= 0 and a + n <= len(z["bass"]), "the stems do not reach that far"
    part = {k: z[k][a:a + n] for k in z.files}
    rows = bars * 16                                   # A row of squares for each sixteenth.
    row = beat / 4
    frames = int(length * 60) + 1

    def at_row(x, r, before=0.03, after=0.05):         # The strongest within a moment of the row.
        i = int(r * row * RATE / HOP)
        return x[max(0, i - int(before * 100)):i + int(after * 100) + 1].max()

    near, high = np.zeros((rows, LANES, 4), "f4"), np.zeros((rows, LANES, 4), "f4")
    count = {}

    def light(to, r, lane, color, strength):
        if strength > to[r, lane, 3]:
            to[r, lane] = (*place.get("colors", COLORS)[color], strength)

    drums = loudness(part["drums"], 0.4)
    full = np.percentile(drums, 90)
    for name, low, top, lanes in (("kick", 0, 150, (6, 7)), ("snare", 200, 3000, (3, 4)), ("hat", 6000, 16000, (1,))):
        lanes = lanes[:1] if place["leads"] == "tune" else lanes
        x = strikes(part["drums"], low, top)
        hits = np.array([at_row(x, r) for r in range(rows)])
        usual = np.percentile(hits, 97)
        level = np.clip((hits / usual - 0.45) / 0.55, 0, 1)
        for r in range(rows):
            here = drums[min(int(r * row * 100) + 10, len(drums) - 1)] / full
            s = level[r] * min(1.0, here * 1.6 if place["leads"] != "bass" else (here * 1.4) ** 3)     # Where the drums come in late, what ticks before them stays dark.
            if s > 0.12:
                count[name] = count.get(name, 0) + 1
                for lane in lanes:
                    light(near, r, lane, name, (0.35 + 0.65 * s) * place["drums"])
                    light(near, r, LANES - 1 - lane, name, (0.35 + 0.65 * s) * place["drums"])

    # The bass presses the sheet down where its pitch is: low to the left, high to the right.
    pitch, loud = bass_line(part["bass"], place["bass_top"])
    usual = np.percentile(loud, 95)
    sounding = loud > usual * 0.25
    low, top = np.percentile(pitch[sounding], [3, 97])
    across = np.clip((pitch - low) / (top - low), 0, 1)
    print("bass from %.1f to %.1f half tones over C1, heard %.0f%% of the time" % (low, top, sounding.mean() * 100))
    if place["leads"] == "bass":                       # It slides from note to note: one bent line, without corners.
        across = gaussian_filter(np.interp(np.arange(len(across)), np.flatnonzero(sounding), across[sounding]), 4.5)
    dent, lift = np.zeros((frames, FINE), "f4"), np.zeros((frames, FINE), "f4")
    span = 12.0                                         # Lanes the bass has, in the middle.
    lane_of = lambda u: LANES / 2 - span / 2 + u * span
    for i in range(frames):
        k = min(int(i / 60 * 100), len(pitch) - 1)
        if sounding[k]:
            c = lane_of(across[k]) * FINE / LANES
            j = min(int(c), FINE - 2)
            v = min(loud[k] / usual, 1.2)
            dent[i, j] += v * (1 - (c - j))
            dent[i, j + 1] += v * (c - j)
    dent = gaussian_filter(dent, (4.0, 6.5))
    river = np.zeros((frames, FINE), "f4")
    if place["leads"] == "bass":
        for x in np.arange(0, frames - 1, 0.05):         # So closely that a quick slide leaves no gap.
            k = x / 60 * 100
            if sounding[min(int(k), len(pitch) - 1)]:
                c = lane_of(np.interp(k, np.arange(len(across)), across)) * FINE / LANES
                j, i, v = min(int(c), FINE - 2), int(x), min(loud[min(int(k), len(loud) - 1)] / usual, 1.2)
                river[i, j], river[i, j + 1] = max(river[i, j], v * (1 - (c - j))), max(river[i, j + 1], v * (c - j))
        deep_drum = strikes(part["drums"], 0, 150)
        deep_drum = np.interp(np.arange(frames) / 60, np.arange(len(deep_drum)) / 100, deep_drum / np.percentile(deep_drum, 99.7))
        dent = dent / dent.max() + place["swell"] * gaussian_filter(np.clip(deep_drum, 0, 1.2) * np.clip(np.interp(np.arange(frames) / 60, np.arange(len(drums)) / 100, drums) / full, 0, 1), 4.0)[:, None] * 6
    struck = strikes(part["bass"], 30, 600)
    before = -1
    for r in range(rows):
        k = min(int((r + 0.5) * row * 100), len(pitch) - 1)
        lane = int(np.clip(lane_of(across[k]), 0, LANES - 1))
        if sounding[k] and (lane != before and place["leads"] != "bass" or at_row(struck, r) > np.percentile(struck, 98.5 if place["leads"] != "bass" else 97)):
            count["bass"] = count.get("bass", 0) + 1
            for d in (0,) if place["leads"] in ("tune", "bass") else (-1, 0, 1):
                light(near, r, lane + d, "bass", min(1.0, 0.45 + 0.55 * loud[k] / usual) * (1.0 if d == 0 else 0.55))
        before = lane if sounding[k] else -1

    # What glides lifts it.
    rest = part["other"] + part["vocals"]
    tracks = swoops(rest) if place["leads"] == "glides" else []
    top_v = np.percentile(np.concatenate([v for _, _, v in tracks]), 90) if tracks else 0.0
    glow = np.zeros((frames, FINE), "f4")
    for t, p, v in tracks:
        if p.mean() > 49:                               # An overtone of one that is there already.
            continue
        print("   glides at %6.2f s for %.2f s, %4.0f to %4.0f Hz, %3.0f dB" % (t[0] / 100, (t[-1] - t[0]) / 100, 100 * 2 ** (p[0] / 12), 100 * 2 ** (p[-1] / 12), v.mean() - top_v))
        s = np.arange(t[0] / 100 * 60, t[-1] / 100 * 60)
        at, lv = np.interp(s, t * 0.6, p), np.interp(s, t * 0.6, v)
        for x, h, l in zip(s, at, lv):
            c = np.clip((h - 15) / (49 - 15), 0, 1) * (FINE * 0.74) + FINE * 0.13
            j, e = int(c), np.clip(1.0 + (l - top_v) / 24, 0.15, 1.1)
            e *= min(1.0, (x - s[0]) / 8, (s[-1] - x) / 8 + 0.1)
            i = min(int(x), frames - 1)
            for q, w in ((j, 1 - (c - j)), (j + 1, c - j)):
                glow[i, q] = max(glow[i, q], e * w)
    lift = gaussian_filter(glow, (3.5, 5.0))
    glow = gaussian_filter(glow, (0.8, 0.6))
    if place["leads"] == "tune":                        # Each held tone is a ridge at its pitch, as long as it sounds.
        tracks = held(part["other"])
        for a, b, tone, v in tracks:
            x = np.arange(a * 0.6, b * 0.6)
            v = np.interp(x, np.arange(a, b) * 0.6, uniform_filter1d(v, 25)) * np.minimum(1, (b * 0.6 - x) / 12)
            v *= 1 + 0.5 * np.exp(-(x - x[0]) / 14)     # It is struck, and then held.
            c = np.interp(tone, [9, 36], [FINE * 0.14, FINE * 0.86])
            j = int(c)
            for i, e in zip(x.astype(int), v):
                if i < frames:
                    for q, w in ((j, 1 - (c - j)), (j + 1, c - j)):
                        glow[i, q] = max(glow[i, q], e * w)
        lift = gaussian_filter(glow, (2.0, 2.6))
        glow = gaussian_filter(glow, (0.7, 0.45))
    if place["leads"] == "bass":
        glow = gaussian_filter(river, (1.0, 0.55))

    # High notes, each for itself: squares further out, by pitch.
    s, f = spectrum(rest, 4096)
    tones = np.arange(24, 60)
    hz = 65.406 * 2 ** (tones / 12)
    bands = np.log1p(np.stack([s[:, (f > h * 2 ** (-1 / 24)) & (f < h * 2 ** (1 / 24))].max(1) for h in hz], 1) * 3)
    rise = np.maximum(0, bands[4:] - bands[:-4])
    rise = np.pad(rise, ((2, 2), (0, 0)))
    usual = np.percentile(rise, 99.6)
    for r in range(rows):
        i = int(r * row * 100)
        part_ = rise[max(0, i - 4):i + 6].max(0)
        for k in np.argsort(-part_)[:3]:
            if part_[k] > usual * 1.15 and part_[k] == part_[max(0, k - 2):k + 3].max():
                count["high"] = count.get("high", 0) + 1
                light(high, r, int(np.interp(k, [0, len(tones) - 1], [3, LANES - 4])), "high", min(1.0, 0.6 + 0.5 * (part_[k] / usual - 1.15)))

    mix = sum(part.values())
    heard = np.interp(np.arange(frames) / 60, np.arange(len(loudness(mix))) / 100, uniform_filter1d(loudness(mix, 0.3), 30))
    heard = np.clip(1 + 20 * np.log10(heard / np.percentile(heard, 80) + 1e-6) / 34, 0, 1.1)
    print("squares lit:", count, "in", rows, "rows; glides:", len(tracks))

    planet = place.get("planet")
    names, path, moons, takes, lon, wide = voyage(Path(tables), frames, planet, place["part"]) if planet else crossing(Path(tables), frames)
    middle = float((lon[0] + lon[-1]) / 2)
    heading = [float(lon[0] - place["aside"][0]), float(lon[-1] - place["aside"][1])] if "aside" in place else [middle, middle]
    path.tofile(out / "path.bin")
    np.stack([dent / dent.max(), lift / max(lift.max(), 1e-6), glow / max(glow.max(), 1e-6), np.repeat(heard[:, None], FINE, 1).astype("f4")], 2).astype("<f4").tofile(out / "sheet.bin")
    near.astype("<f4").tofile(out / "near.bin")
    high.astype("<f4").tofile(out / "high.bin")
    json.dump({"length": length, "beat": beat, "rows": rows, "lanes": LANES, "fine": FINE, "frames": frames, "rate": 60, "lead": lead, "columns": names, "planets": [planet] if planet else [], "moons": moons, "takes": [takes] if takes else [], "place": place,
               "heading": heading}, open(out / "theremin.json", "w", encoding="utf-8"))
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", f"{begin - first:.6f}", "-t", f"{length:.6f}", "-i", music, "-af", f"afade=t=in:d=0.5,afade=t=out:st={length - 1.6:.3f}:d=1.6", "-c:a", "pcm_s16le", str(out / "song.wav")], check=True)
    print("%.2f s from %d:%05.2f of the mix" % (length, begin // 60, begin % 60))


if __name__ == "__main__":
    main(*[a for a in sys.argv[1:] if not a.startswith("--")], **{a[2:].split("=")[0]: a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--")})
