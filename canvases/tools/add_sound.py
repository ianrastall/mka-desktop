"""Adds to a song's map how loud each part of the sound is at every moment, so that a canvas can move with it.

    uv run --no-project --with numpy python add_sound.py SONG_FOLDER

It reads song.wav and writes "sound" into map.json: rate (rows a second), lanes, and the rows themselves, one byte for
each lane, as base64. The first half of the lanes is the left channel from high to low, the second half the right one from
low to high, so that the bass lies in the middle. 0 is what is usual around that moment or less, 255 the hardest attack.
"""
import base64
import json
import sys
import wave
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np

RATE = 60
EDGES = [35, 75, 130, 250, 500, 1100, 2600, 6000, 15000]
SIZE = 2048

folder = Path(sys.argv[1])
sound = wave.open(str(folder / "song.wav"))
hz, channels, frames, wide = sound.getframerate(), sound.getnchannels(), sound.getnframes(), sound.getsampwidth()
assert wide in (2, 3, 4), "16, 24 or 32 bits"
rows = int(frames / hz * RATE)
window = np.hanning(SIZE).astype(np.float32)
bins = [np.searchsorted(np.fft.rfftfreq(SIZE, 1 / hz), e) for e in EDGES]
raw = sound.readframes(frames)
data = {2: lambda: np.frombuffer(raw, "<i2").astype(np.float32) / 2**15, 4: lambda: np.frombuffer(raw, "<i4").astype(np.float32) / 2**31,
        3: lambda: (np.frombuffer(raw, np.uint8).reshape(-1, 3).astype(np.int32) @ np.array([1 << 8, 1 << 16, 1 << 24], np.int64)).astype(np.int32).astype(np.float32) / 2**31}[wide]()
data = data.reshape(-1, channels)
data = np.pad(data, ((SIZE, SIZE), (0, 0)))


def part(k):
    # The window lies a little after the moment, so that a hit is seen when it is heard and not before.
    starts = (np.arange(k, min(k + 4000, rows)) * hz / RATE).astype(np.int64) + SIZE - SIZE // 3
    out = []
    for c in (0, channels - 1):
        power = np.abs(np.fft.rfft(data[:, c][starts[:, None] + np.arange(SIZE)[None]] * window, axis=1)) ** 2
        out.append(np.stack([power[:, a:max(b, a + 1)].sum(axis=1) for a, b in zip(bins, bins[1:])], axis=1))
    return np.stack(out, axis=1)


with ThreadPoolExecutor(6) as pool:
    power = np.concatenate(list(pool.map(part, range(0, rows, 4000))))      # time, channel, band
db = 10 * np.log10(power + 1e-7)


def around(x, seconds, share):
    """What is usual around each moment: a share of the values within so many seconds, in steps of a second."""
    step, half = RATE, int(seconds * RATE / 2)
    marks = np.arange(0, len(x) + step, step)
    kept = np.stack([np.quantile(x[max(0, m - half):m + half + 1:3], share, axis=0) for m in marks])
    return np.stack([np.interp(np.arange(len(x)), marks, kept[:, k]) for k in range(x.shape[1])], axis=1)


both = db.max(axis=1)                      # The same measure for both sides, so that what is on one side stays there.
low, high = around(both, 8, 0.35), around(both, 8, 0.985)
span = np.maximum(high - low, 7.0)
value = (db - low[:, None]) / span[:, None]
rise = np.clip(db - np.concatenate([db[:4], db[:-4]]), 0, None) / span[:, None]      # How much more there is than a fifteenth of a second ago.
value = np.clip(value * 0.62 + rise * 0.75, 0, 1) ** 1.5
loud = 10 * np.log10(np.convolve((data[SIZE:SIZE + frames] ** 2).mean(axis=1)[: rows * (hz // RATE)].reshape(rows, -1).mean(axis=1), np.ones(RATE * 3) / RATE / 3, "same") + 1e-9)
top = np.quantile(loud, 0.95)
value *= np.clip(1 + (loud - top) / 32, 0.12, 1)[:, None, None]      # A quiet song stays a little dimmer.
lanes = np.concatenate([value[:, 0, ::-1], value[:, 1]], axis=1)
out = (lanes * 255).round().astype(np.uint8)
path = folder / "map.json"
song = json.loads(path.read_text(encoding="utf-8"))
song["sound"] = {"rate": RATE, "lanes": out.shape[1], "rows": base64.b64encode(out.tobytes()).decode()}
path.write_text(json.dumps(song, ensure_ascii=False), encoding="utf-8")
print(rows, "rows; mean", out.mean().round(1), "; over 200:", (out > 200).mean().round(3))
# How far the drums of the map lie from the attacks in the sound: it should be near nothing.
attack = rise.sum(axis=(1, 2))
for kind in ("kick", "snare"):
    times = np.array([d[0] for d in song.get("drums", []) if d[1] == kind])
    if len(times):
        score = [attack[np.clip(((times + o) * RATE).round().astype(int), 0, rows - 1)].mean() for o in np.arange(-12, 13) / RATE]
        print(kind, len(times), "attacks are strongest", int((np.argmax(score) - 12) * 1000 / RATE), "ms after the map's time")
