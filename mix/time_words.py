"""Gives the real words of a song their times, and writes lyrics.lrc anew.

    uv run --with-requirements ../mka-studio/listen/requirements.txt --with scipy python mix/time_words.py LYRICS STEMS SONG_FOLDER [SONG NUMBER ...]

LYRICS holds a plain text for each song, "01 Title.txt" and so on, as pasted. Lines like [Chorus] and (Laughing) are left out.
line_times.py holds the lines that have to be put in their place by hand.
What hear_words.py heard shows roughly where each line is; then Whisper is given the right words and shows where in the voice
each one falls. Prints how sure that is, and no words. The texts belong to their writers and stay out of Git.
"""
import json
import re
import sys
import unicodedata
from difflib import SequenceMatcher
from pathlib import Path

import numpy as np

import lyrics_file
from line_times import LINE_TIMES

LONGEST = 24.0       # Seconds of voice at a time; Whisper hears 30.
NOT_SUNG = re.compile(r"^\((laugh\w*|instrumental|scratch\w*|music|spoken|intro|outro)\)$", re.I)


def read(path):
    text = unicodedata.normalize("NFKC", path.read_text(encoding="utf-8-sig"))
    for a, b in [("\u2019", "'"), ("\u2018", "'"), ("\u201c", '"'), ("\u201d", '"'), ("\u2014", " - "), ("\u2013", " - "), ("\u200b", "")]:
        text = text.replace(a, b)
    lines = [" ".join(line.split()) for line in text.splitlines()]
    return [line.split() for line in lines if line and not re.fullmatch(r"\[.*\]", line) and not NOT_SUNG.match(line)]


def bare(word):
    return re.sub(r"[^a-z0-9]", "", word.lower())


def matched(ours, heard):
    """Which heard word each of ours is, if any, in order."""
    n, m = len(ours), len(heard)
    alike = np.zeros((n, m))
    for i, a in enumerate(ours):
        for j, b in enumerate(heard):
            alike[i, j] = SequenceMatcher(None, a, b).ratio() if a and b else 0
    best = np.zeros((n + 1, m + 1))
    for i in range(n - 1, -1, -1):
        for j in range(m - 1, -1, -1):
            best[i, j] = max(best[i + 1, j + 1] + (alike[i, j] - .55) * (1 + .15 * len(ours[i])), best[i + 1, j], best[i, j + 1])
    found, i, j = {}, 0, 0
    while i < n and j < m:
        if best[i, j] == best[i + 1, j]:
            i += 1
        elif best[i, j] == best[i, j + 1]:
            j += 1
        else:
            if alike[i, j] > .7:
                found[i] = j
            i, j = i + 1, j + 1
    return found


def rough(lines, heard, end, fixed):
    """Roughly when each line begins, and whether we know it or only guess between two that we know."""
    words = [bare(w) for line in lines for w in line]
    found = matched(words, [bare(w[2]) for w in heard])
    begins, known, n = [], [], 0
    for line in lines:
        hits = [(i, heard[found[n + i]][0]) for i in range(len(line)) if n + i in found]
        n += len(line)
        sure = len(hits) >= max(1, .4 * len(line))
        begins.append(hits[0][1] - .28 * hits[0][0] if sure else np.nan)
        known.append(sure)
    for i, t in fixed.items():
        for k in range(len(lines)):          # What we heard gives way where it does not fit.
            if known[k] and (k < i and begins[k] >= t or k > i and begins[k] <= t):
                begins[k], known[k] = np.nan, False
    for i, t in fixed.items():
        begins[i], known[i] = t, True
    at = np.arange(len(lines) + 1)
    values = np.array(begins + [end])
    if np.isnan(values[0]):
        values[0] = heard[0][0]
    good = ~np.isnan(values)
    return np.maximum.accumulate(np.interp(at, at[good], values[good])), known


def pieces(begins, known, fixed):
    """Lines to be placed together: they start where we know the time, and are as long as Whisper can take.
    A line whose time was given is placed by itself, or the same words before and after it would mix it up."""
    out, first = [], 0
    while first < len(known):
        last = first + 1 if first in fixed else None
        for k in range(first + 1, len(known) + 1):
            if first in fixed or begins[k] - begins[first] > LONGEST and last:
                break
            if k == len(known) or known[k]:
                last = k
            if k in fixed:
                break
        out.append((first, last))
        first = last
    return out


def spread(words, a, b, sung):
    """The words of a line one after another over the time that there is a voice between a and b: for one that Whisper cannot follow."""
    voiced = sung[(sung >= a) & (sung < b)]
    if len(voiced) < 10:
        voiced = np.arange(a, b, .02)
    share = np.cumsum([0] + [len(bare(w)) + 1.5 for w in words])
    at = [float(voiced[min(int(x / share[-1] * len(voiced)), len(voiced) - 1)]) for x in share]
    return [[at[i], max(at[i + 1], at[i] + .06), w] for i, w in enumerate(words)]


def place(model, tokenizer, sound, words):
    """When each word is sung in a stretch of at most 30 seconds."""
    import torch
    import whisper
    from whisper.timing import find_alignment
    tokens = [tokenizer.encode(" " + w) for w in words]
    mel = whisper.log_mel_spectrogram(sound, model.dims.n_mels, padding=whisper.audio.N_SAMPLES)
    frames = min(mel.shape[-1] - whisper.audio.N_FRAMES, whisper.audio.N_FRAMES)
    with torch.no_grad():
        found = find_alignment(model, tokenizer, [t for w in tokens for t in w], whisper.pad_or_trim(mel, whisper.audio.N_FRAMES).to(model.device), frames)
    of = [f for f in found for _ in f.tokens]
    out, n = [], 0
    for w in tokens:
        mine = of[n:n + len(w)]
        out.append((float(mine[0].start), float(mine[-1].end), float(np.mean([f.probability for f in mine]))))
        n += len(w)
    return out


def main():
    import whisper
    from scipy.signal import resample_poly
    from hear_words import load, loudness, HOP
    texts, stems, folder = map(Path, sys.argv[1:4])
    model = None
    for path in sorted(texts.glob("[0-9][0-9] *.txt")):
        k = int(path.name[:2]) - 1
        if sys.argv[4:] and str(k + 1) not in sys.argv[4:]:
            continue
        lines = read(path)
        if not lines:                  # Nothing is sung in it.
            (stems / f"timed-{k:02}.json").write_text("[]", encoding="utf-8")
            continue
        heard = json.loads((stems / f"words-{k:02}.json").read_text(encoding="utf-8"))
        data = np.load(stems / f"{k:02}.npz")
        voice, rate = data["vocals"].astype("f4") / 32768, int(data["rate"])
        level = loudness(voice, rate)
        sound = resample_poly(voice, 160, rate // 100).astype("f4")
        sound /= np.abs(sound).max() + 1e-6
        sung = np.flatnonzero(level > -30) * HOP
        fixed = {n - 1: t - lyrics_file.STARTS[k] for n, t in LINE_TIMES.get(k + 1, {}).items()}
        begins, known = rough(lines, heard, min(len(voice) / rate, sung[-1] + .3), fixed)
        if model is None:
            model = load()
            tokenizer = whisper.tokenizer.get_tokenizer(True, num_languages=model.num_languages, language="en", task="transcribe")
        timed, unsure = [], []
        for first, last in pieces(begins, known, fixed):
            a, b = max(0, begins[first] - .4), min(begins[last] + .3, begins[first] + 29.5)
            if known[last - 1]:        # Not on into a long rest after it.
                b = min(b, begins[last - 1] + 2 + .9 * len(lines[last - 1]))
            part = lines[first:last]
            at = place(model, tokenizer, sound[int(a * 16000):int(b * 16000)], [w for line in part for w in line])
            n = 0
            for i, line in enumerate(part):
                row = [[a + s, a + max(e, s + .06), w] for (s, e, _), w in zip(at[n:n + len(line)], line)]
                sure = float(np.mean([p for _, _, p in at[n:n + len(line)]]))
                n += len(line)
                if first + i in fixed:
                    until = min(begins[first + i + 1], begins[first + i] + 1.5 + .7 * len(line))
                    if sure < .2 or abs(row[0][0] - begins[first + i]) > .7 or row[-1][1] > until + .5 or row[-1][1] - row[0][0] < .2 * (until - begins[first + i]):
                        row = spread(line, begins[first + i], until, sung)
                later = sung[sung >= row[0][0] - .05]           # A first word is often put into the silence before it.
                if len(later) and row[0][0] < later[0] < row[0][1] + .4:
                    row[0][0] = float(later[0])
                    row[0][1] = max(row[0][1], row[0][0] + .06)
                for word in row:                               # A word before a rest is often drawn out through it.
                    rests = np.flatnonzero(np.diff(sung[(sung >= word[0]) & (sung <= word[1] + .5)]) > .5)
                    if word[1] - word[0] > 1 and len(rests):
                        word[1] = float(sung[sung >= word[0]][rests[0]]) + .1
                if sure < .12 or known[first + i] and abs(row[0][0] - begins[first + i]) > 1.5:
                    unsure.append((first + i + 1, round(float(lyrics_file.STARTS[k] + row[0][0]), 1), round(sure, 2)))
                timed.append(row)
        (stems / f"timed-{k:02}.json").write_text(json.dumps(timed), encoding="utf-8")
        print("song %d: %d lines, %d of them heard before; to be checked (line, time in the mix, how sure): %s" % (k + 1, len(lines), sum(known), unsure), flush=True)
    lyrics_file.write(stems, folder)


if __name__ == "__main__":
    main()
