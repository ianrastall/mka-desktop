"""Hears on every beat who of the three is on, also when several are, and puts it into the map as `men`:
[time, Ad-Rock, Mike D, MCA, Mix Master Mike], each from 0, not on, to 1, leading.

    python mix/hear_men.py STEMS SONG_FOLDER VOICE_MODEL [LIST]

turns.py says who leads each line. This looks inside the lines: is another man there too, for a word or all along? Does the lead
change before the line ends? Is there a voice between the lines? VOICE_MODEL is voxceleb_resnet34_LM.onnx of WeSpeaker, which turns
a second of voice into a print of it. What a man sounds like is taken from his own lines in the same song. How two at once sound is
learned from the voices of the KNOWN songs laid over each other. Tested so, on songs that it had not learned from, it hears 33 to
73 of 100 second voices as loud as the first, 37 to 86 of 100 single words of another man, and about 6 in 100 that are not there.
On a beat with no voice in it the DJ has the floor. Run turns.py first. Needs numpy, scipy and onnxruntime. The first time it learns,
which takes about two minutes, and keeps that beside the stems; after that it is about a minute and a half.
"""
import json
import os
import sys
import time
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

for name in ("OPENBLAS_NUM_THREADS", "MKL_NUM_THREADS", "OMP_NUM_THREADS"):
    os.environ.setdefault(name, "1")         # The songs run side by side: more threads in each only get in the way.
import numpy as np
import onnxruntime
from scipy.signal import resample_poly

from lyrics_file import STARTS, TAKES
from turns import letters_of

RATE = 16000
WINDOW = 1.1                      # Seconds of voice for a print. Shorter ones say little.
MEN = "ADM"
LEARN = (1, 8, 9, 11)             # Songs in which the leaders are sure, and all three rap.
_net = None


def mel_bank(n=80, size=512, low=20, high=8000):
    mel = lambda f: 1127 * np.log(1 + f / 700)
    e = np.linspace(mel(low), mel(high), n + 2)
    f = mel(np.arange(size // 2 + 1) * RATE / size)
    return np.maximum(0, np.minimum((f - e[:-2, None]) / (e[1:-1] - e[:-2])[:, None], (e[2:, None] - f) / (e[2:] - e[1:-1])[:, None])).T


BANK, WEIGH = mel_bank(), np.hamming(400)


def prints(pieces, model):
    """One voice print for each piece: the middle of three, of the whole and of either end, which is steadier."""
    global _net
    if _net is None:
        o = onnxruntime.SessionOptions()
        o.intra_op_num_threads = 1
        _net = onnxruntime.InferenceSession(str(model), o, providers=["CPUExecutionProvider"])
    out = 0
    for cut in (slice(None), slice(None, -3200), slice(3200, None)):
        rows = []
        for x in pieces:
            x = x[cut] * 32768
            f = x[np.arange(400) + 160 * np.arange(1 + (len(x) - 400) // 160)[:, None]]
            f = f - f.mean(1, keepdims=True)
            f = np.concatenate([f[:, :1] * .03, f[:, 1:] - .97 * f[:, :-1]], 1) * WEIGH
            f = np.log(np.maximum(np.abs(np.fft.rfft(f, 512)) ** 2 @ BANK, 1.19e-7))
            rows.append(f - f.mean(0))
        rows = np.array(rows, "f4")
        e = np.concatenate([_net.run(None, {_net.get_inputs()[0].name: rows[i:i + 32]})[0] for i in range(0, len(rows), 32)])
        out = out + unit(e) / 3
    return out


def unit(x):
    return x / (np.linalg.norm(x, axis=-1, keepdims=True) + 1e-9)


def power(x):
    return np.sqrt((x ** 2).mean() + 1e-9)


def load(stems, k):
    z = np.load(Path(stems) / f"{k:02}.npz")
    rows = json.loads((Path(stems) / f"timed-{k:02}.json").read_text(encoding="utf-8"))
    return resample_poly(z["vocals"].astype("f4") / 32768, 160, 441).astype("f4"), [(r[0][0], max(w[1] for w in r)) for r in rows]


def own_voices(x, lines, letters, model):
    """Pieces from inside the lines that one man leads, whose they are, and the mean print of each man."""
    pieces, whose, size = [], [], int(WINDOW * RATE)
    for (a, b), c in zip(lines, letters):
        if c in MEN:
            for s in np.arange(a - .1, max(a + .01, b - WINDOW * .6), .4):
                y = x[max(0, int(s * RATE)):][:size]
                if len(y) == size and power(y) > 1e-3:
                    pieces.append(y)
                    whose.append(MEN.index(c))
    e, whose = prints(pieces, model), np.array(whose)
    return pieces, whose, e, {c: e[whose == c].mean(0) for c in range(3) if (whose == c).sum() > 3}


def signs(e, men, lead, other):
    """How much of `other` is in prints that `lead` leads."""
    P = {c: unit(v) for c, v in men.items()}
    mid = np.mean(list(men.values()), 0)
    near = {c: unit(e - mid) @ unit(men[c] - mid) for c in men}
    like = {c: e @ P[c] for c in men}
    share = dict(zip(men, np.linalg.lstsq(np.array(list(men.values())).T, e.T, rcond=None)[0]))
    third = [c for c in men if c not in (lead, other)]
    left = unit(e - (e @ P[lead])[:, None] * P[lead])              # What is left without the leader.
    along = lambda c: left @ unit(P[c] - (P[c] @ P[lead]) * P[lead])
    zero = np.zeros(len(e))
    f = []
    for v in (near, like, share):
        f += [v[other], v[lead], v[third[0]] if third else zero]
    return np.stack(f + [along(other), along(third[0]) if third else zero, np.linalg.norm(e - mid, axis=1)], 1)


def examples(args):
    """Known voices, alone and laid over each other."""
    stems, k, letters, model = args
    x, lines = load(stems, k - 1)
    pieces, whose, e, men = own_voices(x, lines, letters, model)
    rng, mixed, who_is = np.random.default_rng(5), [], []
    for _ in range(500):
        who = rng.permutation(3)
        many = 3 if rng.random() < .2 else 2
        base = pieces[rng.choice(np.flatnonzero(whose == who[0]))]
        y, quiet = base.copy(), [1, .5][rng.integers(2)]
        word = many == 2 and rng.random() < .4
        for d in who[1:many]:
            o = pieces[rng.choice(np.flatnonzero(whose == d))]
            o = o * power(base) / power(o)
            if word:
                h = int(rng.uniform(.4, .6) * RATE)
                a = (len(y) - h) // 2
                y[a:a + h] = .15 * y[a:a + h] + o[a:a + h]
            else:
                y = y + o * quiet
        mixed.append(y)
        who_is.append((who[0], set(who[:many].tolist())))
    m = prints(mixed, model)
    F, there, weight = [], [], []
    for lead in range(3):
        alone, two = e[whose == lead], [i for i, w in enumerate(who_is) if w[0] == lead]
        for other in range(3):
            if other != lead:
                F += [signs(alone, men, lead, other), signs(m[two], men, lead, other)]
                there += [np.zeros(len(alone)), np.array([other in who_is[i][1] for i in two], float)]
                weight += [np.full(len(alone), 500 / len(e)), np.ones(len(two))]
    return np.concatenate(F), np.concatenate(there), np.concatenate(weight)


def learn(F, there, weight):
    mean, spread = F.mean(0), F.std(0) + 1e-6
    G = bent((F - mean) / spread)
    b = np.zeros(G.shape[1])
    for _ in range(25):
        p = 1 / (1 + np.exp(-np.clip(G @ b, -30, 30)))
        H = (G * (weight * p * (1 - p))[:, None]).T @ G + np.eye(len(b)) * .001 * len(G)
        b += np.linalg.solve(H, G.T @ (weight * (there - p)) - .001 * len(G) * b)
    return mean, spread, b


def bent(Z):
    return np.c_[Z, Z ** 2, np.ones(len(Z))]


def chance(F, rule):
    return 1 / (1 + np.exp(-np.clip(bent((F - rule[0]) / rule[1]) @ rule[2], -30, 30)))


def hear(args):
    """For each beat of a song in which somebody raps: how much of Ad-Rock, Mike D, MCA, and of a voice that is none of theirs."""
    stems, k, letters, model, rule, beats = args
    x, lines = load(stems, k)
    single = [c if c in MEN else "-" for c in letters]
    _, whose, e, men = own_voices(x, lines, single, model)
    alone = len(men) == 1
    hop = RATE // 50
    loud = np.sqrt(np.convolve((x[:len(x) // hop * hop].reshape(-1, hop) ** 2).mean(1), np.ones(5) / 5, "same"))
    usual = np.percentile(loud, 90)
    size, out, where, pieces = int(WINDOW * RATE), np.zeros((len(beats), 4)), [], []
    ends = np.r_[beats[1:], beats[-1] + np.median(np.diff(beats))]
    voiced = np.array([(loud[int(a * 50):max(int(a * 50) + 1, int(b * 50))] > usual * .22).mean() if a * 50 < len(loud) else 0 for a, b in zip(beats, ends)])
    for i, (a, b) in enumerate(zip(beats, ends)):
        s = int(((a + b) / 2 - WINDOW / 2) * RATE)
        if voiced[i] > .25 and s >= 0 and s + size <= len(x):
            where.append(i)
            pieces.append(x[s:s + size])
    where, E = np.array(where), prints(pieces, model)
    # Who leads by the lines, for each beat: the line that has the most of it.
    share = lambda i, a, b: max(0, min(ends[i], b) - max(beats[i], a)) / (ends[i] - beats[i])
    line = [max(((share(i, *l), n) for n, l in enumerate(lines)), default=(0, 0)) for i in range(len(beats))]
    if not alone:
        mid = np.mean(list(men.values()), 0)
        near = np.stack([unit(E - mid) @ unit(men[c] - mid) if c in men else np.full(len(E), -9.) for c in range(3)], 1)
    own = np.array([(e[whose == c] @ unit(men[c])).mean() for c in men]).mean()
    row = {i: n for n, i in enumerate(where)}
    for i in range(len(beats)):
        much, n = line[i]
        letter = letters[n] if much > .25 else ""
        r = row.get(i)
        if letter in ("*", "B", "G"):
            for c in {"*": (0, 1, 2), "B": (1, 2), "G": (3,)}[letter]:
                out[i, c] = 1
            continue
        if r is None:
            if letter and much > .4:
                out[i, MEN.index(letter)] = 1
            continue
        if alone:
            if letter or E[r] @ unit(men[next(iter(men))]) > own * .6:
                out[i, next(iter(men))] = 1
            continue
        if letter:
            lead = MEN.index(letter)
            # Inside a line the lead goes over to another only if two beats say so clearly.
            best = int(near[r].argmax())
            beside = [row[j] for j in (i - 1, i + 1) if j in row and line[j][1] == n]
            if best != lead and near[r, best] - near[r, lead] > .45 and any(near[q, best] - near[q, lead] > .25 for q in beside):
                lead = best
        else:
            lead = int(near[r].argmax())
            if E[r] @ unit(men[lead]) < own * .62:        # None of the three: a cut or a voice from a record.
                out[i, 3] = 1
                continue
        out[i, lead] = 1
        for other in men:
            if other != lead:
                p = chance(signs(E[r:r + 1], men, lead, other), rule)[0]
                if p > .55:
                    out[i, other] = round(float(.45 + .5 * (p - .55) / .45), 2)
    return k, out, voiced


def main(stems, folder, model, by_hand=None):
    path = Path(folder) / "map.json"
    song = json.loads(path.read_text(encoding="utf-8"))
    letters = letters_of(by_hand)
    beats = np.array(song["beats"])
    with ProcessPoolExecutor(8) as pool:
        kept, start = Path(stems) / "two_voices.npz", time.time()      # How two at once sound: learned once.
        if kept.exists():
            rule = [np.load(kept)[n] for n in ("mean", "spread", "rule")]
        else:
            F, there, weight = (np.concatenate(v) for v in zip(*pool.map(examples, [(stems, k, letters[k], model) for k in LEARN])))
            rule = learn(F, there, weight)
            np.savez(kept, mean=rule[0], spread=rule[1], rule=rule[2])
        print("learned after %.0f s" % (time.time() - start), flush=True)
        jobs = []
        for k in range(14):
            if set(letters.get(k + 1, "")) & set(MEN):
                mine = beats[(beats >= TAKES[k]) & (beats < TAKES[k + 1])]
                jobs.append((stems, k, letters[k + 1], model, rule, mine - STARTS[k]))
        on = np.zeros((len(beats), 4))
        for t in song["turns"]:                 # Where nobody raps, and for the songs without the three: as turns.py has it.
            if t[2] == "Mix Master Mike":
                on[(beats >= t[0] - .02) & (beats < t[1] - .1), 3] = 1
        for k, heard, voiced in pool.map(hear, jobs):
            here = (beats >= TAKES[k]) & (beats < TAKES[k + 1])
            heard[~heard.any(1), 3] = 1
            on[here] = heard
            rap = heard[:, :3] > 0
            print("%2d: %d beats, rapped %d, by two or more %d (%.0f%%); leading: %s; the DJ %d" % (k + 1, len(heard), rap.any(1).sum(), (rap.sum(1) > 1).sum(),
                  100 * (rap.sum(1) > 1).sum() / max(1, rap.any(1).sum()), " ".join("%s %d" % (MEN[c], (heard[:, c] == 1).sum()) for c in range(3)), (heard[:, 3] > 0).sum()), flush=True)
    print("heard after %.0f s" % (time.time() - start))
    song["men"] = [[round(float(t), 3), *map(float, row)] for t, row in zip(beats, on) if row.any()]
    path.write_text(json.dumps(song), encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main(*sys.argv[1:])
