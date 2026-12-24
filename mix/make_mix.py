"""Makes the Beastie Boys mix from its songs.

    uv run --with numpy --with scipy python mix/make_mix.py FOLDER_WITH_SONGS OUTPUT.wav

Every song keeps the place it has in the first mix, to the millisecond, and with it every overlap.
Each gets one steady gain that brings it to its loudness. Two very quiet openings are lifted.
One limiter keeps the true peak under -1 dBTP; nothing else is done to the sound.
The songs are only read.
"""
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
from scipy.ndimage import minimum_filter1d, uniform_filter1d
from scipy.signal import resample_poly

RATE = 48000
CEILING = -1.2          # dB, a little under what is promised.
BLOCK = 32

# start (s), loudness (LUFS), lift of the opening (dB, held to, gone by), file
SONGS = [
    (0.000, -16, (10, 19, 25), "02-beastie_boys-three_mcs_and_one_dj_(live_video_version)_stretched.wav"),
    (152.591, -16, (5, 20, 26), "1994-05-23 - Beastie Boys - Ill Communication - 16 - Heart Attack Man_0.wav"),
    (286.907, -16, None, "1992-04-21 - Beastie Boys - Check Your Head - 06 - Finger Lickin' Good_0.wav"),
    (505.703, -16, None, "1989-07-25 - Beastie Boys - Paul's Boutique - 06 - The Sound Of Science_7.wav"),
    (701.283, -16, None, "1986-11-15 - Beastie Boys - Licensed To Ill - 08 - No Sleep Till Brooklyn_14.wav"),
    (915.221, -16, None, "1998-07-06 - Beastie Boys - Hello Nasty - 07 - Intergalactic_8.wav"),
    (1127.131, -20, None, "1992-04-21 - Beastie Boys - Check Your Head - 11 - The Blue Nun_0.wav"),
    (1153.840, -16, None, "1992-04-21 - Beastie Boys - Check Your Head - 03 - Pass The Mic_8.wav"),
    (1387.132, -16, None, "1994-05-23 - Beastie Boys - Ill Communication - 13 - Flute Loop.wav"),
    (1501.856, -16, None, "1989-07-25 - Beastie Boys - Paul's Boutique - 02 - Shake Your Rump_5.wav"),
    (1676.329, -16, None, "1992-04-21 - Beastie Boys - Check Your Head - 18 - Professor Booty_0.wav"),
    (1924.989, -17, None, "1994-05-23 - Beastie Boys - Ill Communication - 08 - Sabrosa_4.wav"),
    (2091.075, -18, None, "1994-05-23 - Beastie Boys - Ill Communication - 18 - Shambala.wav"),
    (2302.598, -16, None, "1994-05-23 - Beastie Boys - Ill Communication - 19 - Bodhisattva Vow.wav"),
]


def loudness(path):
    said = subprocess.run(["ffmpeg", "-nostats", "-i", str(path), "-af", "ebur128", "-f", "null", "-"],
                          capture_output=True, text=True, encoding="utf-8", errors="replace").stderr
    return float(re.search(r"I:\s+(-?[\d.]+) LUFS", said[said.rindex("Summary:"):]).group(1))


def load(song):
    _, target, lift, name = song
    path = folder / name
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-af", f"aresample={RATE}:resampler=soxr:precision=28",
                          "-ac", "2", "-f", "f32le", "-"], capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.float32).reshape(-1, 2).copy()
    gain = target - loudness(path)
    x *= 10 ** (gain / 20)
    if lift:
        db, held, gone = lift
        t = np.arange(min(len(x), gone * RATE), dtype=np.float32) / RATE
        u = np.clip((t - held) / (gone - held), 0, 1)
        x[:len(t)] *= (10 ** (db * (1 - u * u * (3 - 2 * u)) / 20)).astype(np.float32)[:, None]
    edge = np.linspace(0, 1, RATE // 200, dtype=np.float32)[:, None]      # 5 ms, so that no file begins or ends with a click.
    x[:len(edge)] *= edge
    x[-len(edge):] *= edge[::-1]
    return x, gain


def limiter(x):
    """The gain for each block of samples, looking 5 ms ahead, with a release of 150 ms."""
    blocks = -(-len(x) // BLOCK)
    peak = np.zeros(blocks, np.float32)
    step, side = BLOCK * 15000, 64

    def one(a):
        lo, hi = max(0, a - side), min(len(x), a + step + side)
        up = np.abs(resample_poly(x[lo:hi], 4, 1, axis=0)).max(1)[(a - lo) * 4:]
        n = min(step, len(x) - a) * 4
        up = np.pad(up[:n], (0, -n % (BLOCK * 4)))
        peak[a // BLOCK:a // BLOCK + len(up) // (BLOCK * 4)] = up.reshape(-1, BLOCK * 4).max(1)
    with ThreadPoolExecutor(6) as pool:
        list(pool.map(one, range(0, len(x), step)))
    need = np.minimum(0, CEILING - 20 * np.log10(peak + 1e-9))
    ahead = minimum_filter1d(need, 17)
    keep, last, out = np.exp(-BLOCK / RATE / 0.150), 0.0, ahead.tolist()
    for i, v in enumerate(out):
        last = v if v < last * keep else last * keep
        out[i] = last
    return uniform_filter1d(np.array(out, np.float32), 9)


folder, target = Path(sys.argv[1]), Path(sys.argv[2])
with ThreadPoolExecutor(5) as pool:
    ready = list(pool.map(load, SONGS))
mix = np.zeros((max(int(s[0] * RATE) + len(x) for s, (x, _) in zip(SONGS, ready)), 2), np.float32)
for song, (x, gain) in zip(SONGS, ready):
    a = round(song[0] * RATE)
    mix[a:a + len(x)] += x[:len(mix) - a]
    print("%8.3f  %+5.1f dB  %s" % (song[0], gain, song[3]))
del ready
db = limiter(mix)
print("limiter: at work %.2f%% of the time, over 1 dB %.2f%%, at most %.1f dB" % (100 * np.mean(db < -.05), 100 * np.mean(db < -1), -db.min()))
for a in range(0, len(mix), RATE * 60):
    part = mix[a:a + RATE * 60]
    at = np.arange(a, a + len(part)) / BLOCK - .5
    part *= (10 ** (np.interp(at, np.arange(len(db)), db) / 20)).astype(np.float32)[:, None]
part = target.with_name(target.stem + ".part.wav")
with subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", "-", "-c:a", "pcm_s24le", str(part)], stdin=subprocess.PIPE) as out:
    for a in range(0, len(mix), RATE * 60):
        out.stdin.write(mix[a:a + RATE * 60].tobytes())
    out.stdin.close()
if out.returncode:
    sys.exit("FFmpeg could not write " + str(part))
part.replace(target)
print("%s: %.2f s" % (target, len(mix) / RATE))
