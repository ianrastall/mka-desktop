"""Turns the events recorded for the Xanadu film into a song folder for the canvases.

    uv run --offline --no-project --with numpy --with scipy python tools/map_from_film.py D:/rush-mix-viz ../build/xanadu

It reads the film's folder and writes only to the second one. Times, pitches and strengths are
the film's own; no lyrics are copied, only when there is singing. FFmpeg makes the sound file.
"""
import json
import os
import subprocess
import sys
from pathlib import Path

import numpy as np

film, folder = Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve()
sound = film / "rush-xanadu-5pct.flac"
os.chdir(film / "xanadu/ride")

# The first half of the film's score chooses the notes, bars and great moments. It only reads.
score = Path("score.py").read_text(encoding="utf-8").split("# HOW MUCH EACH PART")[0]
assert "tofile" not in score and "np.save" not in score
f = {}
exec(compile(score, "score.py", "exec"), f)
hits = np.load("drum-hits.npz")
CH, BELL, HITS = f["CH"], f["BELL"], f["HITS"]
RIFF, SOLO7, BAND7, TURN, LONG, VERSE = (f[k] for k in ("RIFF", "SOLO7", "BAND7", "TURN", "LONG", "VERSE"))
SEV1, FALL, CHO1, TURN2, INST, V2, Q2, CHO2, DROP, SOLO, OUT7, STILL, LAST, STOP = (
    f[k] for k in ("SEV1", "FALL", "CHO1", "TURN2", "INST", "V2", "Q2", "CHO2", "DROP", "SOLO", "OUT7", "STILL", "LAST", "STOP"))
length = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(sound)],
                              capture_output=True, text=True, check=True).stdout)

parts = [  # start, how strong, sung, which kind
    (0, .0, "opening"), (BELL[0], .14, "bells"), (CH[0], .42, "chords"), (RIFF - 1.4, .80, "riff"), (SOLO7, .48, "alone"),
    (BAND7, .80, "sevens"), (LONG, .40, "held"), (VERSE, .64, "verse"), (SEV1, .70, "verse"), (FALL, .16, "quiet"), (358.5, .24, "quiet verse"),
    (CHO1, .88, "chorus"), (INST, .92, "instrumental"), (V2, .70, "verse"), (Q2, .20, "quiet"), (CHO2, .92, "chorus"),
    (DROP, .60, "drop"), (SOLO, 1.0, "solo"), (OUT7, .78, "sevens"), (STILL, .16, "quiet"), (LAST, .84, "last"), (STOP, .10, "end")]
voice = []
for w in json.loads((film / "xanadu/lyrics/xanadu-words.json").read_text(encoding="utf-8")):
    if voice and w["in"] - voice[-1][1] < .35:
        voice[-1][1] = w["out"]
    else:
        voice.append([w["in"], w["out"]])
sections = []
for (a, level, kind), b in zip(parts, [p[0] for p in parts[1:]] + [length]):
    sung = sum(max(0, min(b, y) - max(a, x)) for x, y in voice)
    sections.append(dict(start=a, end=b, intensity=level, voice=bool(sung > .2 * (b - a)), alike=kind, name=kind))

# The quiet notes, then the guitar, then the solo. The riff notes left out are the ones the film left out.
notes = [[t, float(np.clip(d, .1, 3)), float(p), float(np.clip(.5 + (loud - 12) / 52, .5, 1)), "synth"] for t, d, p, loud in f["keep"]]
notes += [[t, 2.0, 76 + 2 * k, 1.0, "synth"] for k, t in enumerate(BELL)]
riff = f["R"]
low, high = np.percentile(riff[:, 2], [2, 98])
last = 0
for t, v, p in riff:
    inside = RIFF - .1 < t < SOLO7 - .2 or f["MEL"] < t < LONG - .1 or VERSE - .1 < t < STOP + .2
    if t - last < .15 or not inside or f["part_of"](t) == "quiet" and t > VERSE:
        continue
    last = t
    notes.append([float(t), .5, float(np.clip(p, low, high)), float(.6 + .4 * min(v, .5) / .5), "lead" if SOLO - .1 < t < OUT7 else "guitar"])
for t in f["stab"]:
    if min(abs(n[0] - t) for n in notes if n[4] == "guitar") > .1:
        notes.append([t, .5, float(np.clip(riff[np.abs(riff[:, 0] - t).argmin(), 2], low, high)), 1.0, "guitar"])

drums = [[float(t), kind, float(min(1, v / 1.1))] for kind in ("kick", "snare", "fill", "crash") for t, v in hits[kind]]
big = [[t, .42 if k else .55] for k, t in enumerate(BELL)] + [[t, .45 + .02 * k] for k, t in enumerate(CH)]
big += [[RIFF, .85], [SOLO7, .6], [BAND7, .85], [TURN, .6], [LONG, .8], [VERSE, .8]]
strong = {CHO1: .9, INST: .85, CHO2: .9, SOLO: .95, LAST: 1.0}
for t in HITS:
    big.append([t, next((v for k, v in strong.items() if abs(k - t) < .2), .6)])

song = dict(title="Xanadu", length=length, measures=[float(b[0]) for b in f["bars"]], beats=[float(t) for t in f["BT"]],
            sections=sections, drums=sorted(drums), notes=sorted(notes), voice=voice, big=sorted(big))
folder.mkdir(parents=True, exist_ok=True)
(folder / "map.json").write_text(json.dumps(song, default=float), encoding="utf-8", newline="\n")
if not (folder / "song.wav").exists():
    subprocess.run(["ffmpeg", "-v", "error", "-i", str(sound), "-ac", "2", "-ar", "48000", "-c:a", "pcm_s16le", str(folder / "song.wav")], check=True)
print({k: len(v) for k, v in song.items() if isinstance(v, list)}, {k: sum(n[4] == k for n in notes) for k in ("synth", "guitar", "lead")})
for s in sections:
    print("%6.1f %5.2f %-13s %s" % (s["start"], s["intensity"], s["name"], "sung" if s["voice"] else ""))

# How many of the clear events, found by a listener that knew nothing of the film, are in the map.
heard = np.load(film / "xanadu/audio/cues-all.npz")["R"]
heard = heard[(heard[:, 0] > 112) & (heard[:, 1] >= 100)]
marks = np.sort([n[0] for n in notes] + [d[0] for d in drums] + [b[0] for b in big])
print("clear events in the map: %.0f%% of %d" % (100 * np.mean([np.abs(marks - t - .04).min() < .06 for t in heard[:, 0]]), len(heard)))
