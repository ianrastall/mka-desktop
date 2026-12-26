"""Films a ride, in pieces side by side, and puts the song under it.

    python canvases/tools/film.py GODOT SONG_FOLDER OUT.mp4 [--canvas=voyager|theremin] [--from=0] [--to=SECONDS] [--size=3840x2160] [--at-once=3] [--crf=20] [--rate=60] [--keep=FOLDER]

A canvas shows any moment by itself, so each piece is filmed on its own and the pieces join without a seam.
The project films in 4K whatever the window. For another size this puts an override.cfg beside project.godot while it works: film one size at a time.
The flight of Voyager 2 (--canvas=voyager) has no song: then any folder will do, and the film has no sound.
The pieces stay in build/film, so that a film that was stopped goes on where it was: empty that folder after a change to the ride.
To keep the black windows of the canvas out of the way, run it through quiet.py: python canvases/tools/quiet.py python canvases/tools/film.py ...
Needs ffmpeg, and about 12 GB for the pieces being worked on. Three at once is as many as a graphics card with 6 GB holds in 4K: with four all of them crawl.
"""
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

PIECE = 900                      # Frames in 4K. An AVI file may not grow past 4 GB, and 900 of them are up to three.


def main(godot, song, out, **ask):
    rate = int(ask.get("rate", 60))
    song, out = Path(song).resolve(), Path(out).resolve()
    canvases = Path(__file__).resolve().parents[1]
    begin, end = float(ask.get("from", 0)), float(ask["to"])
    canvas = [f"--canvas={ask['canvas']}"] if "canvas" in ask else []
    size, folder = ask.get("size", "3840x2160"), Path(ask.get("keep", canvases.parent / "build" / "film")).resolve()
    folder.mkdir(parents=True, exist_ok=True)
    across, down = map(int, size.split("x"))
    piece = min(3600, PIECE * 3840 * 2160 // (across * down))
    frames = round((end - begin) * rate)
    count, start = -(-frames // piece), time.time()
    smaller = canvases / "override.cfg"
    if smaller.exists():
        sys.exit(f"{smaller} is there: another film is being made, or was stopped. Remove it if none is.")

    def one(k):
        done, raw = folder / f"{k:03}.mp4", folder / f"{k:03}.avi"
        if done.exists():
            return ""
        n = min(piece, frames - k * piece)
        first = begin + k * piece / rate            # The clock moves on by a frame before the first one is drawn.
        log = subprocess.run([godot, "--path", str(canvases), "--resolution", size, "--fixed-fps", str(rate), "--disable-vsync", "--audio-driver", "Dummy", "--write-movie", str(raw),
                              "--", *canvas, f"--song={song.as_posix()}", f"--window={size}", f"--at={first - 1 / rate:.6f}", f"--to={first + (n + 2) / rate:.6f}"], capture_output=True, text=True, timeout=1500)
        wrong = [line for line in (log.stdout + log.stderr).splitlines() if "ERROR" in line and "leaked" not in line]
        part = folder / f"{k:03}.part.mp4"
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(raw), "-an", "-vf", "scale=out_color_matrix=bt709:out_range=tv,format=yuv420p", "-frames:v", str(n), "-c:v", "libx264", "-preset", "faster",
                        "-crf", ask.get("crf", "20"), "-g", str(rate), "-threads", "5", "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", str(part)], check=True)
        got = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v", "-show_entries", "stream=width,height,nb_frames", "-of", "csv=p=0", str(part)], capture_output=True, text=True).stdout.strip()
        if got != "%s,%d" % (size.replace("x", ","), n):
            wrong.append(f"it is {got}, not {size} and {n} frames")
        else:
            part.rename(done)
            raw.unlink()
        print("%d of %d after %.0f s" % (k + 1, count, time.time() - start), *wrong[:3], flush=True)
        return wrong

    try:
        if size != "3840x2160":
            smaller.write_text(f"[display]\nwindow/size/viewport_width.movie={across}\nwindow/size/viewport_height.movie={down}\n", encoding="utf-8")
        with ThreadPoolExecutor(int(ask.get("at_once", 3))) as pool:
            if any(list(pool.map(one, range(count)))):
                sys.exit("Something went wrong: see above.")
    finally:
        if size != "3840x2160":
            smaller.unlink(missing_ok=True)
    names = folder / "list.txt"
    names.write_text("".join(f"file '{k:03}.mp4'\n" for k in range(count)), encoding="utf-8")
    joined = ["ffmpeg", "-v", "error", "-y", "-f", "concat", "-safe", "0", "-i", str(names)]
    if ask.get("canvas") == "voyager":
        subprocess.run([*joined, "-c", "copy", "-movflags", "+faststart", str(out)], check=True)
        print("%s, %d frames, %.0f s" % (out.name, frames, time.time() - start))
        return
    subprocess.run([*joined, "-ss", str(begin), "-t", str(frames / rate), "-i", str(song / "song.wav"), "-map", "0:v", "-map", "1:a",
                    "-c:v", "copy", "-af", f"afade=t=out:st={frames / rate - 0.25}:d=0.25", "-c:a", "aac", "-b:a", "320k", "-movflags", "+faststart", str(out)], check=True)
    print("%s, %d frames, %.0f s" % (out.name, frames, time.time() - start))


if __name__ == "__main__":
    main(*[a for a in sys.argv[1:] if not a.startswith("--")], **{a[2:].split("=")[0].replace("-", "_"): a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--")})
