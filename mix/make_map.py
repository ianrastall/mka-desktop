"""Listens to the separated songs of the mix and writes the map the canvases read.

    uv run --with numpy --with scipy python mix/make_map.py STEMS OUTPUT_FOLDER [SONG NUMBER ...]

Each song is heard by itself, before it is mixed, so no overlap confuses it. Its events are then
moved to the song's place in the mix. No words are written down, only when a voice is heard.
With song numbers it prints what it hears in those and writes nothing.
"""
import json
import re
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from scipy.ndimage import maximum_filter1d, median_filter, uniform_filter1d
from scipy.signal import stft

from notices import NOTICES

HOP = 256
# title, tempo to look near, where the song takes over in the mix
SONGS = [("Three MCs and One DJ", 97, 0.0), ("Heart Attack Man", 92.7, 152.591), ("Finger Lickin' Good", 105.5, 287.0),
         ("The Sound of Science", 86, 506.5), ("No Sleep Till Brooklyn", 110.3, 704.5), ("Intergalactic", 114.8, 918.0),
         ("The Blue Nun", 102, 1127.131), ("Pass The Mic", 90.7, 1159.4), ("Flute Loop", 104.4, 1391.2),
         ("Shake Your Rump", 108.3, 1501.856), ("Professor Booty", 89.5, 1690.2), ("Sabrosa", 83, 1928.8),
         ("Shambala", 78, 2126.5), ("Bodhisattva Vow", 99.1, 2302.598)]
TALK = 6                  # Speech over a lounge record: no drums to follow.
LENGTH = 2490.877

# The journey, about where in the mix. Each time is moved to where a section or a measure begins.
SUN = 2302.598                      # The lowest point: where the last song comes in at once.
# The planets lead, from the first beat on. Each has its long visit in the song that is its own, and between those we cross
# the whole system again and again, in and out, and drop in on the others.
VISITS = [("Neptune", 36), ("Uranus", 70), ("Saturn", 104), ("Jupiter", 138), ("Mars", 172), ("Earth", 256), ("Jupiter", 288), ("Saturn", 318),
          ("Saturn", 412), ("Jupiter", 444), ("Earth", 474), ("Venus", 506), ("Mars", 540), ("Jupiter", 572),
          ("Neptune", 666), ("Jupiter", 704), ("Uranus", 742), ("Earth", 886), ("Mars", 918), ("Venus", 952), ("Mercury", 984), ("Saturn", 1020),
          ("Mars", 1175), ("Jupiter", 1212), ("Saturn", 1248), ("Neptune", 1284), ("Uranus", 1318), ("Jupiter", 1352), ("Earth", 1392),
          ("Jupiter", 1488), ("Saturn", 1522), ("Mars", 1646), ("Jupiter", 1690), ("Saturn", 1722), ("Earth", 1756),
          ("Mars", 1858), ("Jupiter", 1892), ("Neptune", 1928), ("Saturn", 1964), ("Jupiter", 2076), ("Mars", 2126), ("Earth", 2166), ("Venus", 2206), ("Mercury", 2246)]
ROUTE = [dict(at=t, body=name) for name, t in VISITS] + [
    dict(at=205, to=227, body="Pluto", radius=20),
    dict(at=349, to=382, body="Neptune", radius=24),
    dict(at=601, to=634, body="Uranus", radius=24, turn=-1),
    dict(at=784, to=850, body="Saturn", radius=38, rings=True, gap=820),
    dict(at=1060, to=1104, body="Jupiter", radius=32),
    dict(at=1107, to=1159.4, float=True),
    dict(at=1430, to=1460, body="Mars", radius=20),
    dict(at=1560, to=1590, body="Earth", radius=24), dict(at=1593.5, to=1613, body="Earth", moon="Moon", turn=-1, radius=14),
    dict(at=1790, to=1824, body="Venus", radius=22),
    dict(at=2010, to=2038, body="Mercury", radius=17, turn=-1),
    dict(at=SUN, sun=True, fall=2126.5, out=dict(Mercury=2319, Venus=2331, Earth=2345, Mars=2358, Ceres=2369, Jupiter=2385, Saturn=2402,
                                                  Uranus=2419, Neptune=2434, Pluto=2448, Eris=2463)),
]
STARTS = [float(v) for v in re.findall(r'^    \(([\d.]+), .*"[^"]+"\),$', Path(__file__).with_name("make_mix.py").read_text(encoding="utf-8"), re.M)]


def bands(x, rate, edges):
    """Power over time in each band, and the frequencies' own magnitudes."""
    f, _, z = stft(x, rate, nperseg=2048, noverlap=2048 - HOP, padded=False)
    m = np.abs(z).astype("f4")
    return [np.sqrt((m[(f >= a) & (f < b)] ** 2).sum(0)) for a, b in edges], f, m


def rise(e):
    """How much louder than just before, on a scale that hears quiet and loud alike."""
    l = np.log1p(e / (np.percentile(e, 95) + 1e-9) * 30)
    return np.maximum(0, l - np.maximum(np.r_[[l[0]] * 2, l[:-2]], np.r_[[l[0]] * 3, l[:-3]]))


def peaks(o, least, apart):
    near = maximum_filter1d(o, 2 * apart + 1) == o
    floor = uniform_filter1d(o, 80) * 1.6 + least
    return np.flatnonzero(near & (o > floor))


def beats_of(o, fps, bpm):
    """The beats that hold best to a tempo near the one given (Ellis, 2007)."""
    f = o - uniform_filter1d(o, int(fps))
    n = len(f)
    ac = np.fft.irfft(np.abs(np.fft.rfft(f, 2 * n)) ** 2)[:n]
    tries = np.arange(bpm * .94, bpm * 1.06, .05)
    tempo = tries[np.argmax([sum(np.interp(60 * fps / b * k, np.arange(n), ac) for k in (1, 2, 4, 8)) for b in tries])]
    step = 60 * fps / tempo
    o = uniform_filter1d(o / (o.std() + 1e-9), 3)
    back = np.arange(-int(step * 1.4), -int(step * .7))
    cost = -120 * np.log(-back / step) ** 2
    score, source = o.copy(), np.full(n, -1)
    for i in range(-back[0], n):
        v = score[i + back] + cost
        k = int(v.argmax())
        if v[k] > 0:
            score[i] += v[k]
            source[i] = i + back[k]
    i = n - int(step) + int(score[n - int(step):].argmax())
    out = []
    while i >= 0:
        out.append(i)
        i = source[i]
    return np.array(out[::-1]), tempo


def listen(k):
    data = np.load(stems / f"{k:02}.npz")
    rate = int(data["rate"])
    fps = rate / HOP
    s = {n: data[n].astype("f4") / 32768 for n in ("drums", "bass", "other", "vocals")}
    (low, middle, high, top), _, _ = bands(s["drums"], rate, [(20, 130), (180, 2500), (2500, 8000), (8000, 16000)])
    n = len(low)
    power = {name: np.sqrt(np.maximum(0, uniform_filter1d(bands(x, rate, [(30, 15000)])[0][0][:n].astype("f8") ** 2, int(fps * .1)))) for name, x in s.items()}
    whole = np.sqrt(sum(p ** 2 for p in power.values()))
    loud = np.percentile(whole, 95)

    # Drums: what rises together, named by where most of it lies.
    kick, snare, hats = rise(low), rise(np.hypot(middle, high)), rise(top)
    drums = []
    alive = power["drums"] > .05 * np.percentile(power["drums"], 95)
    for name, o, e, part in (("kick", kick, low, .45), ("snare", snare, np.hypot(middle, high), .50)):
        found = [(i, float(e[i:i + 6].max())) for i in peaks(o, .28, 10) if alive[min(n - 1, i + 4)]]
        usual = np.percentile([v for _, v in found], 88) if found else 1     # The quiet strokes between are left out.
        drums += [[i / fps, name, v] for i, v in found if v > part * usual]
    ring = uniform_filter1d(top, int(fps * .35), origin=-int(fps * .17))     # A crash goes on sounding.
    for i in peaks(rise(ring) + hats * .3, .12, int(fps * .8)):
        if ring[i:i + 20].max() > .75 * np.percentile(ring, 99.3) and ring[i:i + 20].max() > 1.7 * ring[max(0, i - 40):i - 4].mean() if i > 8 else False:
            drums.append([i / fps, "crash", float(ring[i:i + 20].max())])
    for kind in ("kick", "snare", "crash"):
        mine = [d for d in drums if d[1] == kind]
        if mine:
            most = np.percentile([d[2] for d in mine], 90) + 1e-9
            for d in mine:
                d[2] = float(np.clip(d[2] / most, .15, 1))
    drums.sort()
    hits = [d for d in drums if d[1] == "snare"]
    for a in range(len(hits) - 4):                 # Five or more close together are a fill.
        if hits[a + 4][0] - hits[a][0] < .66:
            for d in hits[a:a + 5]:
                d[1] = "fill"

    # Beats and measures.
    pulse = kick + snare + .5 * hats + .4 * rise(power["bass"]) + .4 * rise(power["other"])
    beats, tempo = beats_of(pulse, fps, SONGS[k][1])
    at = lambda o: np.array([o[max(0, b - 4):b + 5].max() for b in beats])
    m = bands(s["bass"] + s["other"], rate, [(0, 1)])[2]
    edges = np.unique(np.geomspace(4, 180, 40).astype(int))
    chroma = np.stack([np.log1p(20 * m[a:b].sum(0)) for a, b in zip(edges[:-1], edges[1:])])
    cells = np.stack([chroma[:, a:b].mean(1) for a, b in zip(beats[:-1], beats[1:])])
    change = np.r_[0, np.linalg.norm(np.diff(cells, axis=0), axis=1), 0]
    norm = lambda v: v / (v.mean() + 1e-9)
    first = norm(at(kick)) + .8 * norm(change[:len(beats)]) - .8 * norm(at(snare))
    phase = int(np.argmax([first[p::4].mean() for p in range(4)]))
    downs = beats[phase::4]

    # Sections: where a measure is unlike the four before it, at least four measures apart.
    per = [np.array([p[a:b].mean() for a, b in zip(downs[:-1], downs[1:])]) for p in power.values()]
    tone = np.stack([chroma[:, a:b].mean(1) for a, b in zip(downs[:-1], downs[1:])])
    tone = (tone - tone.mean(0)) / (tone.std() + 1e-9) / np.sqrt(tone.shape[1])
    level = np.stack([np.log1p(8 * p / (np.percentile(whole, 95))) for p in per], 1) * 2.2
    look = np.hstack([level, tone * .7])
    new = np.array([np.linalg.norm(look[i:i + 4].mean(0) - look[max(0, i - 4):i].mean(0)) if 1 < i < len(look) - 1 else 0 for i in range(len(look))])
    cuts = []
    for i in np.argsort(-new):
        if new[i] > max(.30, np.percentile(new, 70)) and all(abs(i - c) >= 4 for c in cuts) and i >= 2:
            cuts.append(int(i))
    marks = [0.0] + [downs[c] / fps for c in sorted(cuts)] + [n / fps]
    voice_on = median_filter(power["vocals"] > .16 * np.percentile(power["vocals"], 97), 41)
    voice_on &= power["vocals"] > .10 * loud
    sections, kinds = [], []
    for a, b in zip(marks[:-1], marks[1:]):
        i, j = int(a * fps), max(int(a * fps) + 1, int(b * fps))
        strong = 20 * np.log10(np.sqrt((whole[i:j] ** 2).mean()) / loud + 1e-6)
        busy = sum(a <= d[0] < b for d in drums) / (b - a)
        f = np.array([p[i:j].mean() / loud for p in power.values()])
        near = [q for q, g in enumerate(kinds) if np.linalg.norm(f - g) < .16]
        if not near:
            kinds.append(f)
        sections.append(dict(start=a, end=b, intensity=float(np.clip((strong + 24) / 24, 0, 1) * .8 + min(busy, 7) / 7 * .2),
                             voice=bool(voice_on[i:j].mean() > .3), alike="%d-%d" % (k, near[0] if near else len(kinds) - 1)))

    # Notes: what begins in the other instruments and the bass, with its strongest pitch.
    notes = []
    for name, tag, lo, hi, least in (("other", "guitar", 160, 2600, .30), ("bass", "synth", 35, 260, .30)):
        (e,), f, m = bands(s[name], rate, [(lo, 9000)])
        use = np.flatnonzero((f >= lo) & (f <= hi))
        strong = np.percentile(e, 95) + 1e-9
        flux = np.maximum(0, np.log1p(m[:, 2:] / strong * 200) - np.log1p(m[:, :-2] / strong * 200))[: int(9000 / f[1])].mean(0)
        flux = np.r_[0, 0, flux / (np.percentile(flux, 98) + 1e-9)]
        last = -1.0
        for i in peaks(flux, .16, 10):
            peak = e[i:i + 12].max() / strong
            if i + 20 >= len(e) or peak < .12 or power[name][min(n - 1, i + 6)] < .05 * loud or i / fps - last < .14:
                continue
            last = i / fps
            spectrum = (m[use, i + 3:i + 14].mean(1)) / f[use] ** .3
            q = f[use[int(spectrum.argmax())]]
            long = np.argmax(e[i + 6:i + 260] < .35 * e[i:i + 12].max()) / fps
            notes.append([i / fps, float(np.clip(long or 1.5, .1, 2.5)), float(69 + 12 * np.log2(q / 440)), float(np.clip(.45 + .55 * peak, .45, 1)), tag])

    # Great moments: a section that begins stronger, and crashes on a downbeat.
    big = []
    for i, x in enumerate(sections):
        t, j = x["start"], int(x["start"] * fps)
        jump = 20 * np.log10((whole[j:j + int(fps * 1.5)].mean() + 1e-6) / (whole[max(0, j - int(fps * 1.5)):max(1, j - 6)].mean() + 1e-6)) if i else 0
        if i and jump > -1.5:
            big.append([t, float(np.clip(.50 + jump / 24 + .25 * x["intensity"], .45, 1))])
    for d in drums:
        if d[1] == "crash" and all(abs(d[0] - b[0]) > 4 for b in big):
            big.append([d[0], .45 + .15 * d[2]])
    for t in downs[::4] / fps:                       # Every fourth measure where nothing else happens for long.
        if all(abs(t - b[0]) > 7 for b in big) and whole[int(t * fps):int((t + 1) * fps)].mean() > .3 * loud:
            big.append([float(t), .5])
    enters = np.flatnonzero(uniform_filter1d((whole > .4 * loud).astype("f4"), int(fps * 2), origin=-int(fps)) > .9)
    voice, on = [], np.flatnonzero(np.diff(np.r_[0, voice_on.astype(int), 0]))
    for a, b in on.reshape(-1, 2) / fps:
        if voice and a - voice[-1][1] < .35:
            voice[-1][1] = float(b)
        elif b - a > .12:
            voice.append([float(a), float(b)])
    if k == TALK:
        beats, downs, drums, big = beats[:0], downs[:0], [], []
    return dict(song=k, tempo=float(tempo), seconds=n / fps, enters=float(enters[0] / fps) if len(enters) else 0.0, beats=(beats / fps).tolist(), measures=(downs / fps).tolist(),
                sections=sections, drums=drums, notes=notes, voice=voice, big=sorted(big),
                steady=float(np.std(np.diff(beats)) / np.mean(np.diff(beats))) if len(beats) > 2 else 0.0)


def plan(song):
    """The journey with its times on the music."""
    measures, starts = np.array(song["measures"]), np.array([s["start"] for s in song["sections"]])

    def on(t, reach=3.0):
        for marks, near in ((starts, 1.6), (measures, reach)):
            i = int(np.abs(marks - t).argmin())
            if abs(marks[i] - t) < near:
                return float(marks[i])
        return float(t)

    out = []
    for r in ROUTE:
        r = dict(r)
        if "sun" in r:
            r["out"] = {k: on(v) for k, v in r["out"].items()}
        else:
            before = on(r["at"]) if "float" not in r else r["at"]
            if "to" in r:
                r["to"] = r["to"] if "float" in r else on(r["to"])
            r["at"] = before
            if "gap" in r:
                r["gap"] = on(r["gap"])
        out.append(r)
    return out


def show(h):
    kinds = [d[1] for d in h["drums"]]
    print("%02d %-23s %.1f bpm, beats vary %.1f%%, enters %.1f, %s, %d notes, voice %.0f%%, %d big" % (h["song"], SONGS[h["song"]][0], h["tempo"], 100 * h["steady"], h["enters"],
          {k: kinds.count(k) for k in ("kick", "snare", "fill", "crash")}, len(h["notes"]), 100 * sum(b - a for a, b in h["voice"]) / h["seconds"], len(h["big"])))
    print("   ", "  ".join("%.0f:%.2f%s" % (STARTS[h["song"]] + s["start"], s["intensity"], "v" if s["voice"] else "") for s in h["sections"]))


stems = Path(sys.argv[1]) if len(sys.argv) > 1 else None
if __name__ == "__main__":
    out, only = Path(sys.argv[2]), [int(v) for v in sys.argv[3:]]
    with ProcessPoolExecutor(5) as pool:
        heard = list(pool.map(listen, only or range(14)))
    for h in heard:
        show(h)
    if only:
        sys.exit()
    song = dict(title="Beastie Boys mix", length=LENGTH, measures=[], beats=[], sections=[], drums=[], notes=[], voice=[], big=[])
    for k, h in enumerate(heard):
        a, b, off = SONGS[k][2], SONGS[k + 1][2] if k < 13 else LENGTH, STARTS[k]
        mine = lambda t: a <= t + off < b
        for name in ("measures", "beats"):
            song[name] += [t + off for t in h[name] if mine(t)]
        for name in ("drums", "notes", "big"):
            song[name] += [[v[0] + off, *v[1:]] for v in h[name] if mine(v[0])]
        song["voice"] += [[max(a, x + off), min(b, y + off)] for x, y in h["voice"] if y + off > a and x + off < b]
        parts = [dict(s, start=max(a, s["start"] + off), end=min(b, s["end"] + off), name=SONGS[k][0]) for s in h["sections"] if s["end"] + off > a + 3 and s["start"] + off < b - 3]
        parts[0]["start"], parts[-1]["end"] = a, b
        song["sections"] += parts
        if k:
            song["big"] = [v for v in song["big"] if abs(v[0] - a) > 2]
            if k != TALK:
                song["big"].append([a, .85])
    for name in ("measures", "beats", "drums", "notes", "big"):
        song[name].sort()
    song["route"] = plan(song)
    song["notices"] = [list(n) for n in NOTICES]
    for r in song["route"]:
        print("   ", {k: (round(v, 2) if isinstance(v, float) else v) for k, v in r.items() if k != "out"})
    out.mkdir(parents=True, exist_ok=True)
    (out / "map.json").write_text(json.dumps(song), encoding="utf-8", newline="\n")
    print({k: len(v) for k, v in song.items() if isinstance(v, list)})
