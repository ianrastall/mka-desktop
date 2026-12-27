"""Turns a song of the Rush video into a song folder for the canvas Tube City.

    uv run --no-project --with numpy --with scipy python mix/make_tube_city.py FILM SONGS NAME OUT [FROM-TO...]

FILM is the folder of the video's programs (D:/rush-mix-viz), SONGS that of its songs (F:/rush-playlist-work/songs) and NAME
one of them, such as tomsawyer. Both are only read. What the video's score heard and chose goes into OUT/map.json; the canvas
works out the ride from it. OUT/song.wav is the sound. Then run canvases/tools/add_sound.py on OUT.

The light is held back to 0.62 in the stretches FROM-TO, besides those of the video: canvases/tests/measure_flashes.gd finds
where too much of the picture flashes.
"""
import base64
import json
import os
import subprocess
import sys
from pathlib import Path

import numpy as np

film, songs, name, out = Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve(), sys.argv[3], Path(sys.argv[4]).resolve()
more = [(*map(float, stretch.split("-")), 0.62) for stretch in sys.argv[5:]]
sound = songs / name / "song.flac"
out.mkdir(parents=True, exist_ok=True)
WALLS = ["shards", "honeycomb", "plates", "blades", "waves", "scales"]
BARS, RATE = 96, 30          # The bars along the bottom, and how often a second they are written down.

# The first part of the score hears and chooses; what comes after it draws. It is run without its writing.
sys.path.insert(0, str(film / "songs"))
os.chdir(film / "songs")
score = Path("score.py").read_text(encoding="utf-8")
first, rest = score.split("# HOW MUCH OF THE SPACE IS LIT")
drums = rest.split("# DRUMS, every one")[1].split("ks,ss,cs,fs=soft_(")[0]
flood = next(line for line in rest.splitlines() if line.startswith("flood=np.zeros"))
order = next(line for line in rest.splitlines() if line.startswith("while len(order_)"))
code = first + "\n" + flood + "\n" + order + "\n#" + drums
code = code.replace("os.makedirs(OUT,exist_ok=True);", "")
assert not any(w in code for w in ("tofile", "np.save", "makedirs", "json.dump", "'w'")), "It would write into the video's folder."
f = {}
sys.argv = ["score.py", name]
exec(compile(code, "score.py", "exec"), f)

from songs import SONGS  # noqa: E402  The video's own list.

title = next(s[1] for s in SONGS if s[0] == name)
length = float(f["END"])
look = f["LK"]
spin = dict(spin=[[485, 549, 25]]) if name == "cygnus" else {}      # The one rule of the score for one song: near its end it whirls.
share = lambda x: round(float(np.clip(x, 0, 1)), 4)
at = lambda t: round(float(t), 4)
sections = [dict(start=at(max(s["a"], 0)), end=at(min(s["b"], length)), intensity=share(s["I"]), voice=s["V"], alike=str(s["k"])) for s in f["SEC"]]
hits = [(t, "kick", v / 1.25) for t, v in f["ks"]] + [(t, "snare", v / 1.25) for t, v in f["ss"]]
hits += [(h[0], "fill", h[1] / 1.25) for h in f["fs"]] + [(t, "crash", v / 1.25) for t, v in f["cs"]]
voice = [[s["start"], s["end"]] for s in sections if s["voice"]]
bars = subprocess.run(["ffmpeg", "-v", "error", "-i", str(sound), "-filter_complex",
                       f"[0:a]aresample=48000,aformat=channel_layouts=mono,showfreqs=s={BARS}x255:r={RATE}:mode=bar:ascale=cbrt:fscale=log:win_size=4096:averaging=3:colors=white,format=gray",
                       "-f", "rawvideo", "-"], capture_output=True, check=True).stdout
bars = (np.frombuffer(bars, np.uint8).reshape(-1, 255, BARS) > 100).sum(1).astype(np.uint8)
song = dict(
    title=title, length=length, canvas="tube_city",
    measures=[at(t) for t in f["T"] if 0 <= t < length], beats=[at(t) for t in f["BT"] if 0 <= t < length], sections=sections,
    drums=sorted([at(t), kind, share(v)] for t, kind, v in hits),
    notes=[[at(t), 0.3, round(p, 2), share(g), ("guitar", "synth", "other")[kind]] for t, p, g, kind in f["ALL"]],
    voice=voice, big=[[at(t), share(g)] for t, g in f["HITS"]],
    bars=dict(rate=RATE, lanes=BARS, rows=base64.b64encode(bars.tobytes()).decode()),
    city=dict(
        looks=[dict(wall=WALLS[w], tones=[[round(c / 255, 4) for c in rgb] for rgb in tones[:10]]) for tones, w in look["looks"]],
        when=[[at(t), int(k)] for t, k in f["marks"] if t < length], tints=[[round(c / 2, 4) for c in m] for m in look["moods"]],
        depth=look["depth"], turn=look["orbit"], low=look["low"], **spin, speed=[[at(t), round(float(2**v), 4)] for t, v in f["SP"]],
        floods=[int(k) for k in f["order_"][:len(f["HITS"])]], calm=sorted([a, b, k] for a, b, k in [*f["calm"], *more])))
(out / "map.json").write_text(json.dumps(song, separators=(",", ":"), default=float), encoding="utf-8", newline="\n")
if not (out / "song.wav").exists():
    subprocess.run(["ffmpeg", "-v", "error", "-i", str(sound), "-ac", "2", "-ar", "48000", "-c:a", "pcm_s16le", str(out / "song.wav")], check=True)
print(title, {k: len(v) for k, v in song.items() if isinstance(v, list)}, "bars", bars.shape, "up to", bars.max(), "speed", song["city"]["speed"])
