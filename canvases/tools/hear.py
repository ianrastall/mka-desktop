"""Listens to music for the theremin canvas: strikes, loudness, the line of the bass, tones that glide and tones that are held. mix/make_orb.py uses it."""
import numpy as np
from scipy.ndimage import median_filter, uniform_filter1d

RATE, HOP = 44100, 441                 # The sound is looked at 100 times a second.
LANES = 32                             # Squares across. The middle of the sheet is between 15 and 16.
FINE = 128                             # Places across the sheet, for its height.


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


def bass_path(x, top=36):
    """The pitch of the bass at every moment, in half tones over 32.7 Hz, as one line that only moves when the bass does; how sure that is; and how loud.

    The trouble with a bass is the octave: its second partial is often louder than its first. What tells them apart are the odd partials of the
    lower one. And a line rather stays than leaps, so the likeliest whole way through is taken, not the likeliest pitch at each moment."""
    n, wide = 6144, 24576
    w = np.hanning(n).astype("f4")
    cut = np.lib.stride_tricks.sliding_window_view(np.pad(x, (n // 2, n // 2)), n)[::HOP]
    keep = int(2400 / (RATE / wide))              # Above the eighth partial of the highest tone.
    s = np.concatenate([np.abs(np.fft.rfft(part * w, wide, axis=1))[:, :keep].astype("f4") for part in np.array_split(cut, max(1, len(cut) // 1000))])
    tones = np.arange(0, top + 0.01, 0.25)
    at = 32.703 * 2 ** (tones / 12) * wide / RATE
    part = np.zeros((9, len(s), len(tones)), "f4")
    for k in range(1, 9):
        i = np.minimum((at * k).astype(int), keep - 2)
        part[k] = s[:, i] * (1 - (at * k - i)) + s[:, i + 1] * (at * k - i)
    odd, even = part[1] + 0.7 * part[3] + 0.4 * part[5], 0.8 * part[2] + 0.5 * part[4] + 0.3 * part[6]
    between = np.zeros_like(odd)                         # What lies halfway between its partials speaks for the octave below.
    for k, much in ((0.5, 0.8), (1.5, 0.8), (2.5, 0.5)):
        i = np.minimum((at * k).astype(int), keep - 2)
        between += much * (s[:, i] * (1 - (at * k - i)) + s[:, i + 1] * (at * k - i))
    score = odd + np.minimum(even, 1.5 * odd) - 0.55 * between
    score = score / np.maximum(score.max(1, keepdims=True), np.percentile(score.max(1), 95) * 0.05 + 1e-9)
    far = np.abs(tones[:, None] - tones[None, :])
    cost = np.minimum(0.10 * far, 0.55 + 0.004 * far) + 0.35 * (np.abs(far - 12) < 0.6)
    best, came = score[0].copy(), np.zeros(score.shape, "i2")
    for i in range(1, len(score)):
        way = best[None, :] - cost
        came[i] = way.argmax(1)
        best = way[np.arange(len(tones)), came[i]] + score[i]
        best -= best.max()
    line = np.zeros(len(score), int)
    line[-1] = best.argmax()
    for i in range(len(score) - 1, 0, -1):
        line[i - 1] = came[i][line[i]]
    return tones[line], score[np.arange(len(score)), line], np.resize(loudness(x), len(score))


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


def held(x, least=-200.0):
    """Tones that are held: lists of (first moment, last moment, half tones over 100 Hz, strength at each moment)."""
    s, f = spectrum(x, 8192)
    tones = np.arange(9, 42)                            # 168 to 1070 Hz
    s = 20 * np.log10(s + 1e-4)
    level = np.stack([s[:, (f > 100 * 2 ** ((k - 0.45) / 12)) & (f < 100 * 2 ** ((k + 0.45) / 12))].max(1) for k in tones], 1)
    level = uniform_filter1d(level, 9, axis=0)
    beside = np.maximum(np.pad(level, ((0, 0), (1, 0)), constant_values=-99)[:, :-1], np.pad(level, ((0, 0), (0, 1)), constant_values=-99)[:, 1:])
    top = max(np.percentile(level, 99.5), least)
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
