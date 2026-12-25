"""Films the whole mix, one video for each song, and then the whole from those.

    python mix/film_mix.py GODOT SONG_FOLDER OUT_FOLDER

A song that has its video is left alone, and a song that was stopped goes on from its last piece: run it again after a stop. After a
change to the ride, take away the videos of the songs that it changes. The songs begin and end on a frame, so that the videos put
together are the mix, to the sample, with the sound of the whole mix under it.
"""
import json
import shutil
import subprocess
import sys
from pathlib import Path

from lyrics_file import TAKES

HERE = Path(__file__).resolve().parent
RATE = 60


def main(godot, song, out, *rest):
    song, out = Path(song).resolve(), Path(out).resolve()
    names = list(dict.fromkeys(s["name"] for s in json.loads((song / "map.json").read_text(encoding="utf-8"))["sections"]))
    ends = [round(t * RATE) / RATE for t in TAKES]
    assert len(names) == len(ends) - 1
    films = []
    for k, name in enumerate(names):
        film, keep = out / f"Space-time {k + 1:02} {name}.mp4", HERE.parent / "build" / f"film-{k + 1:02}"
        films.append(film)
        if film.exists():
            continue
        print(film.stem, flush=True)
        half = film.with_name(film.stem + ".part.mp4")
        subprocess.run([sys.executable, str(HERE.parent / "canvases/tools/film.py"), godot, str(song), str(half), f"--from={ends[k]!r}", f"--to={ends[k + 1]!r}", f"--keep={keep}", *rest], check=True)
        half.rename(film)
        shutil.rmtree(keep)
    size = sum(f.stat().st_size for f in films)
    if shutil.disk_usage(out).free < size + 20e9:
        print("The songs are done. For the whole mix in one file there is not enough room: it takes %.0f GB." % (size / 1e9))
        return
    names = HERE.parent / "build" / "film-list.txt"
    names.write_text("".join("file '%s'\n" % f.as_posix().replace("'", "'\\''") for f in films), encoding="utf-8")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "concat", "-safe", "0", "-i", str(names), "-i", str(song / "song.wav"), "-map", "0:v", "-map", "1:a", "-c:v", "copy", "-c:a", "aac", "-b:a", "320k",
                    "-t", repr(ends[-1]), "-movflags", "+faststart", str(out / "Space-time Beastie Boys Mix.mp4")], check=True)
    print("The whole mix is done.")


if __name__ == "__main__":
    main(*sys.argv[1:])
