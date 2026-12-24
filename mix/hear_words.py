"""Hears the words of the mix in its separated voices, for the display to show: lyrics.lrc beside the map.

    uv run --with-requirements ../mka-studio/listen/requirements.txt python mix/hear_words.py STEMS SONG_FOLDER [SONG NUMBER ...]

Whisper hears each voice by itself, in stretches cut where the voice rests. Every line has its time, and every word in it
its own. The words belong to their writers: the file stays in the ignored song folder, and this script prints none of them.
Nothing is downloaded; the model must be there. A song that is heard already is skipped.
"""
import json
import os
import sys
from pathlib import Path

import numpy as np
import torch
import whisper
from scipy.signal import resample_poly

import lyrics_file

MODEL = "large-v3-turbo"
HOP = 0.02
WINDOW = 28.0


def loudness(voice, rate):
    """In dB under the loud parts, every HOP seconds."""
    hop = int(rate * HOP)
    power = np.convolve((voice[:len(voice) // hop * hop].reshape(-1, hop) ** 2).mean(1), [.25, .5, .25], "same")
    level = 10 * np.log10(power + 1e-12)
    return level - np.percentile(level, 98)


def load():
    beside = Path(os.environ.get("HF_HOME", Path.home() / ".cache/huggingface")).parent / "whisper"
    home = beside if beside.is_dir() else Path.home() / ".cache/whisper"
    if not (home / f"{MODEL}.pt").is_file():
        sys.exit(f"{MODEL}.pt is not in {home}")
    model = whisper.load_model(MODEL, device="cuda" if torch.cuda.is_available() else "cpu", download_root=str(home))
    print("on", model.device, flush=True)
    return model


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


def hear(stems, k, model):
    data = np.load(stems / f"{k:02}.npz")
    voice, rate = data["vocals"].astype("f4") / 32768, int(data["rate"])
    level = loudness(voice, rate)
    sound = resample_poly(voice, 160, rate // 100).astype("f4")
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


def main():
    stems, folder = Path(sys.argv[1]), Path(sys.argv[2])
    only = [int(v) for v in sys.argv[3:]]
    model = None
    for k in only or range(14):
        done = stems / f"words-{k:02}.json"
        if done.exists() and not only:
            continue
        model = model or load()
        words = hear(stems, k, model)
        done.write_text(json.dumps(words), encoding="utf-8")
        print("song %d: %d words, sure of them %.0f%% in the middle" % (k, len(words), 100 * np.median([w[4] for w in words] or [0])), flush=True)
    lyrics_file.write(stems, folder)


if __name__ == "__main__":
    main()
