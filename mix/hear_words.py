"""Hears the words of the mix in its separated voices, for the display to show: lyrics.lrc beside the map.

    uv run --with-requirements ../mka-studio/listen/requirements.txt python mix/hear_words.py STEMS SONG_FOLDER [SONG NUMBER ...]

Whisper hears each voice by itself, in stretches cut where the voice rests. Every line has its time, and every word in it
its own. The words belong to their writers: the file stays in the ignored song folder, and this script prints none of them.
Nothing is downloaded; the model must be there. A song that is heard already is skipped.
"""
import json
import os
import re
import sys
from pathlib import Path

import numpy as np
import torch
import whisper
from scipy.signal import resample_poly

MODEL = "large-v3-turbo"
HOP = 0.02
WINDOW = 28.0
stems, folder = Path(sys.argv[1]), Path(sys.argv[2])
only = [int(v) for v in sys.argv[3:]]
here = Path(__file__).parent
STARTS = [float(v) for v in re.findall(r'^    \(([\d.]+), .*"[^"]+"\),$', (here / "make_mix.py").read_text(encoding="utf-8"), re.M)]
TAKES = [float(v) for v in re.findall(r'\("[^"]+", [\d.]+, ([\d.]+)\)', (here / "make_map.py").read_text(encoding="utf-8"))] + [2490.877]
assert len(STARTS) == 14 and len(TAKES) == 15


def windows(level):
    sung = np.flatnonzero(level > -30)
    if not len(sung):
        return []
    breaks = np.flatnonzero(np.diff(sung) > 0.7 / HOP)
    pieces, limit = [], int(WINDOW / HOP)
    for a, b in zip(np.r_[sung[0], sung[breaks + 1]].tolist(), (np.r_[sung[breaks], sung[-1]] + 1).tolist()):
        while b - a > limit:
            half = a + limit // 2
            cut = half + int(np.argmin(np.convolve(level[half:a + limit], np.ones(9), "same")))
            pieces.append([a, cut])
            a = cut
        pieces.append([a, b])
    joined = []
    for a, b in pieces:
        if joined and b - joined[-1][0] <= limit and (a - joined[-1][1]) * HOP < 3:
            joined[-1][1] = b
        else:
            joined.append([a, b])
    return [(a * HOP, b * HOP) for a, b in joined if (b - a) * HOP > 0.25]


def hear(k, model):
    data = np.load(stems / f"{k:02}.npz")
    voice = data["vocals"].astype("f4") / 32768
    rate, hop = int(data["rate"]), int(int(data["rate"]) * HOP)
    power = np.convolve((voice[:len(voice) // hop * hop].reshape(-1, hop) ** 2).mean(1), [.25, .5, .25], "same")
    level = 10 * np.log10(power + 1e-12)
    level -= np.percentile(level, 98)
    sound = resample_poly(voice, 160, 441).astype("f4") if rate == 44100 else None
    sound /= np.abs(sound).max() + 1e-6
    words = []
    for a, b in windows(level):
        off = max(0, a - .3)
        said = model.transcribe(sound[int(off * 16000):int((b + .3) * 16000)], language="en", word_timestamps=True, fp16=torch.cuda.is_available(), condition_on_previous_text=False)
        for s in said["segments"]:
            if s["compression_ratio"] > 2.6 or s["avg_logprob"] < -1.2:      # It repeats itself, or guesses.
                continue
            for n, w in enumerate(s["words"]):
                i, j = int((off + w["start"]) / HOP), int((off + w["end"]) / HOP) + 1
                if w["word"].strip() and level[i:j].max(initial=-99) > -34:
                    words.append([off + w["start"], off + w["end"], w["word"].strip(), n == 0, w["probability"]])
    return words


model = None
for k in only or range(14):
    done = stems / f"words-{k:02}.json"
    if done.exists() and not only:
        continue
    if model is None:
        beside = Path(os.environ.get("HF_HOME", Path.home() / ".cache/huggingface")).parent / "whisper"
        home = beside if beside.is_dir() else Path.home() / ".cache/whisper"
        if not (home / f"{MODEL}.pt").is_file():
            sys.exit(f"{MODEL}.pt is not in {home}")
        model = whisper.load_model(MODEL, device="cuda" if torch.cuda.is_available() else "cpu", download_root=str(home))
        print("on", model.device, flush=True)
    words = hear(k, model)
    done.write_text(json.dumps(words), encoding="utf-8")
    print("song %d: %d words, sure of them %.0f%% in the middle" % (k, len(words), 100 * np.median([w[4] for w in words] or [0])), flush=True)

stamp = lambda t: "%02d:%05.2f" % (t // 60, t % 60)
lines = []
for k in range(14):
    path = stems / f"words-{k:02}.json"
    row = []
    for a, b, text, new, sure in (json.loads(path.read_text(encoding="utf-8")) if path.exists() else []) + [[1e9, 1e9, "", True, 1]]:
        a, b = a + STARTS[k], b + STARTS[k]
        if row and (a - row[-1][1] > .55 or len(row) >= 9 or new and len(row) >= 3 or row[-1][2][-1] in ".?!" and len(row) >= 2 or sum(len(w[2]) + 1 for w in row) + len(text) > 46):
            lines.append(row)
            row = []
        if text and TAKES[k] <= a < TAKES[k + 1]:
            row.append((a, b, text))
lines.sort(key=lambda r: r[0][0])
with open(folder / "lyrics.lrc", "w", encoding="utf-8", newline="\n") as f:
    for i, row in enumerate(lines):
        f.write("[%s]%s <%s>\n" % (stamp(row[0][0]), " ".join("<%s>%s" % (stamp(a), w) for a, _, w in row), stamp(row[-1][1])))
print(len(lines), "lines,", sum(map(len, lines)), "words")
