"""Makes the test song for the canvases: a recording and its exact map.

    uv run --with numpy --with scipy python make_test_song.py OUTPUT_FOLDER

The music is made here, note by note, so the map is true by construction and nobody else's
recording is needed. The map's layout is a draft: MKA Studio has yet to settle the cue file.
"""
import json
import sys
import wave
from pathlib import Path

import numpy as np
from scipy.signal import butter, fftconvolve, sosfilt

RATE = 48000
BEAT = 0.5
BAR = 4 * BEAT
rng = np.random.default_rng(7)

# name, bars, intensity, voice
FORM = [("intro", 8, .15, False), ("verse", 8, .5, True), ("build", 2, .6, False), ("chorus", 8, .9, True),
        ("verse", 8, .55, True), ("build", 2, .6, False), ("chorus", 8, .9, True), ("bridge", 8, .35, False),
        ("solo", 8, .8, False), ("build", 2, .65, False), ("last", 12, 1.0, True), ("outro", 6, .15, False)]
CHORDS = {"intro": [45, 41, 48, 43], "verse": [45, 41, 48, 43], "build": [43, 40], "chorus": [41, 43, 45, 48],
          "bridge": [38, 45, 38, 40], "solo": [45, 43, 41, 40], "last": [41, 43, 45, 48], "outro": [45, 41, 48, 45]}
RIFF = [0, 12, 7, 12, 0, 10, 7, 5]
PENT = [57, 60, 62, 64, 67, 69, 72, 74, 76, 79, 81]

bars = sum(f[1] for f in FORM)
LENGTH = bars * BAR
N = int((LENGTH + 3) * RATE)
tracks = {k: np.zeros(N) for k in ("drums", "bass", "guitar", "synth", "voice")}
song = {"title": "Canvas test song", "length": LENGTH, "measures": [i * BAR for i in range(bars)],
        "beats": [i * BEAT for i in range(bars * 4)], "sections": [], "drums": [], "notes": [], "voice": [], "big": []}


def put(track, t, sound):
    i = int(round(t * RATE))
    n = min(len(sound), N - i)
    tracks[track][i:i + n] += sound[:n]


def span(length):
    return np.arange(int(length * RATE)) / RATE


def hz(midi):
    return 440 * 2 ** ((midi - 69) / 12)


def saw(freq, t):
    return sum(np.sin(2 * np.pi * freq * k * t) / k for k in range(1, max(2, min(24, int(9000 / freq)))))


def passes(kind, cut, x, order=2):
    return sosfilt(butter(order, cut, kind, fs=RATE, output="sos"), x)


def make_drums():
    t = span(.35)
    kick = np.sin(2 * np.pi * (46 * t + 5.5 * (1 - np.exp(-t * 32)))) * np.exp(-t * 11) + .25 * np.exp(-t * 500)
    t = span(.3)
    snare = passes("high", 1200, rng.normal(size=len(t))) * np.exp(-t * 19) * .5 + np.sin(2 * np.pi * 188 * t) * np.exp(-t * 24) * .6
    t = span(.07)
    hat = passes("high", 7500, rng.normal(size=len(t))) * np.exp(-t * 70) * .22
    t = span(2.4)
    crash = passes("high", 3800, rng.normal(size=len(t))) * np.exp(-t * 2.1) * .42
    return {"kick": kick, "snare": snare, "hat": hat, "crash": crash}


KIT = make_drums()


def tom(pitch):
    t = span(.4)
    return np.sin(2 * np.pi * (pitch * t + 2.4 * (1 - np.exp(-t * 22)))) * np.exp(-t * 9) + .1 * rng.normal(size=len(t)) * np.exp(-t * 60)


def drum(t, kind, power=1.0, pitch=100):
    put("drums", t, (tom(pitch) if kind == "fill" else KIT[kind]) * power)
    if kind != "hat":
        song["drums"].append([round(t, 4), kind, round(power, 2)])


def bass(t, midi, length):
    s = span(length)
    put("bass", t, passes("low", 700, saw(hz(midi - 12), s)) * np.minimum(1, s * 200) * np.exp(-s * 2.2) * np.minimum(1, (length - s) * 60) * .55)


def note(t, midi, length, power, instrument):
    s = span(length)
    edge = np.minimum(1, s * 250) * np.minimum(1, (length - s) * 40)
    if instrument == "guitar":
        x = saw(hz(midi), s) + .8 * saw(hz(midi + 7) * 1.002, s) + .5 * saw(hz(midi + 12) * .998, s)
        x = passes("low", 4200, np.tanh(x * 2.6)) * np.exp(-s * 1.6) * .34
    elif instrument == "lead":
        x = saw(hz(midi), s + 1.2e-4 * np.sin(2 * np.pi * 5.6 * s) * np.minimum(1, s * 3))
        x = passes("low", 5000, np.tanh(x * 3)) * np.exp(-s * .9) * .36
    else:
        x = (np.sin(2 * np.pi * hz(midi) * s) + .35 * np.sin(4 * np.pi * hz(midi) * s) + .12 * np.sin(6 * np.pi * hz(midi) * s)) * np.exp(-s * 2.2) * .4
    put("guitar" if instrument != "synth" else "synth", t, x * edge * power)
    song["notes"].append([round(t, 4), round(length, 3), int(midi), round(power, 2), instrument])


def pad(t, midi, length, power):
    s = span(length)
    edge = np.minimum(1, s / .7) * np.minimum(1, (length - s) / .7)
    x = sum(saw(hz(midi + 12 + i) * d, s) for i in (0, 7, 12) for d in (.997, 1.004))
    put("synth", t, passes("low", 1100, x) * edge * power * .07)


def sing(t, notes):
    """A line of open vowels. notes is a list of (length, midi)."""
    total = sum(n[0] for n in notes)
    s = span(total)
    pitch = np.concatenate([np.full(int(round(l * RATE)), float(m)) for l, m in notes])
    pitch = np.resize(pitch, len(s)) if len(pitch) < len(s) else pitch[:len(s)]
    glide = np.exp(-np.arange(int(.12 * RATE)) / (.03 * RATE))
    pitch = fftconvolve(np.concatenate([np.full(len(glide), pitch[0]), pitch]), glide / glide.sum())[len(glide):len(glide) + len(s)]
    phase = 2 * np.pi * np.cumsum(hz(pitch + .22 * np.sin(2 * np.pi * 5.2 * s) * np.minimum(1, s * 1.5))) / RATE
    source = sum(np.sin(phase * k) / k ** .8 for k in range(1, 22))
    x = sum(g * sosfilt(butter(1, (f * .9, f * 1.1), "band", fs=RATE, output="sos"), source) for f, g in ((760, 1), (1180, .7), (2700, .3)))
    put("voice", t, x * np.minimum(1, s * 14) * np.minimum(1, (total - s) * 7) * .5)
    song["voice"].append([round(t, 4), round(t + total, 4)])


bar = 0
for index, (name, count, intensity, voice) in enumerate(FORM):
    start = bar * BAR
    song["sections"].append({"start": start, "end": start + count * BAR, "intensity": intensity, "voice": voice, "alike": name, "name": name})
    chords = CHORDS[name]
    for b in range(count):
        t = start + b * BAR
        root = chords[b % len(chords)] if name != "build" else chords[b]
        if name in ("intro", "outro"):
            pad(t, root, BAR, .8)
            for beat, step in ((0, 0), (1.5, 7), (3, 12 if b % 2 else 10)):
                note(t + beat * BEAT, root + 12 + step, 1.4, .55, "synth")
        elif name == "verse":
            for beat in (0, 2, 2.5) if b % 2 else (0, 2):
                drum(t + beat * BEAT, "kick", .9)
            for beat in (1, 3):
                drum(t + beat * BEAT, "snare", .8)
            for i in range(8):
                drum(t + i * BEAT / 2, "hat", .7)
                bass(t + i * BEAT / 2, root, .24)
            for i in (0, 3, 4, 6):
                note(t + i * BEAT / 2, root + RIFF[(i + b) % 8], .42, .7, "guitar")
            pad(t, root, BAR, .5)
        elif name == "build":
            for i in range(4):
                drum(t + i * BEAT, "kick", .9)
            pad(t, root, BAR, .8)
            if b == count - 1:
                for i in range(16):
                    drum(t + i * BEAT / 4, "fill", .5 + i / 32, 210 - i * 8)
            else:
                for i in range(8):
                    note(t + i * BEAT / 2, root + 12 + i, .24, .6 + i * .04, "guitar")
        elif name in ("chorus", "last"):
            if b in (0, 4, 8):
                drum(t, "crash", 1)
            for beat in (0, 1.5, 2):
                drum(t + beat * BEAT, "kick")
            for beat in (1, 3):
                drum(t + beat * BEAT, "snare")
            if b % 4 == 3:
                for i in range(6):
                    drum(t + (2.5 + i / 4) * BEAT, "fill", .6 + i * .06, 200 - i * 16)
            for i in range(8):
                drum(t + i * BEAT / 2, "hat", 1)
                bass(t + i * BEAT / 2, root, .24)
                note(t + i * BEAT / 2, root + ([0, 0, 12, 0, 7, 0, 10, 12] if b % 2 else [0, 0, 7, 0, 12, 0, 7, 5])[i], .24, 1 if i in (0, 2, 4, 6) else .8, "guitar")
            pad(t, root, BAR, .8)
        elif name == "bridge":
            drum(t, "kick", .8)
            drum(t + 2 * BEAT, "snare", .55)
            pad(t, root, BAR, 1)
            bass(t, root, 1.8)
            for i, step in enumerate((0, 7, 12, 15, 19, 15, 12, 7)):
                note(t + i * BEAT / 2, root + 12 + step, .6, .6, "synth")
        elif name == "solo":
            if b == 0:
                drum(t, "crash", 1)
            for beat in (0, 1.5, 2):
                drum(t + beat * BEAT, "kick", .95)
            for beat in (1, 3):
                drum(t + beat * BEAT, "snare", .95)
            for i in range(8):
                drum(t + i * BEAT / 2, "hat", .9)
                bass(t + i * BEAT / 2, root, .24)
            pad(t, root, BAR, .6)
            spot = 3 + b % 4
            at = 0.0
            while at < 4:
                step = float(rng.choice([.25, .5, .5, 1])) if b % 2 else float(rng.choice([.25, .25, .5]))
                step = min(step, 4 - at)
                spot = int(np.clip(spot + rng.integers(-2, 3), 0, len(PENT) - 1))
                note(t + at * BEAT, PENT[spot], max(.12, step * BEAT * .95), .95, "lead")
                at += step
        if voice and b % 2 == 0:
            up = 0 if name == "verse" else 5
            line = [(.5, 64 + up), (.5, 67 + up), (1.0, 69 + up), (.75, 67 + up)] if b % 4 == 0 else [(.75, 62 + up), (.5, 64 + up), (1.4, 60 + up)]
            sing(t + BEAT, line)
    if name in ("chorus", "last", "solo", "bridge"):
        song["big"].append([start, {"chorus": .8, "last": 1.0, "solo": .7, "bridge": .5}[name]])
        for b in (4, 8):
            if name in ("chorus", "last") and b < count:
                song["big"].append([start + b * BAR, .6 if b == 4 else .75])
    bar += count

song["drums"].sort()
song["notes"].sort()
mix = tracks["drums"] * .85 + tracks["bass"] * .7 + tracks["guitar"] * .5 + tracks["synth"] * .8 + tracks["voice"] * .6
t = span(1.6)
sides = []
for side in range(2):
    room = passes("low", 5200, rng.normal(size=len(t))) * np.exp(-t * 4.2)
    wet = fftconvolve(tracks["voice"] * .6 + tracks["synth"] * .7 + tracks["guitar"] * .22 + tracks["drums"] * .12, room / np.sqrt((room ** 2).sum()))[:N]
    sides.append(np.tanh((mix + wet * .35) * .85))
stereo = np.stack(sides, 1)
stereo *= .89 / np.abs(stereo).max()
folder = Path(sys.argv[1])
folder.mkdir(parents=True, exist_ok=True)
with wave.open(str(folder / "song.wav"), "wb") as out:
    out.setnchannels(2)
    out.setsampwidth(2)
    out.setframerate(RATE)
    out.writeframes((stereo * 32767).astype("<i2").tobytes())
(folder / "map.json").write_text(json.dumps(song), encoding="utf-8", newline="\n")
print(f"{LENGTH:.0f} s, {len(song['drums'])} drum hits, {len(song['notes'])} notes, {len(song['big'])} big moments")
