# Canvases

A Godot 4.8 project that holds the canvases. `docs/canvases.md` in the repository says what is planned; this says how what exists works.

## Run

Godot on this computer is `%LOCALAPPDATA%\Programs\Godot-4.8-TubeCity\Godot_v4.8-stable_win64_console.exe`, called `godot` below. Run from the repository's root.

```powershell
uv run --no-project --with numpy --with scipy python canvases/tools/make_test_song.py build/test-song
godot --headless --path canvases --import
godot --path canvases
```

Space pauses, the left and right arrows move five seconds, F fills the screen and Escape closes. After `--`, `--song=FOLDER` plays another folder with a `map.json` and a `song.wav`, `--at=SECONDS` starts later, and `--measure=15` runs through the song in 15 s and prints how long frames take.

`host.tscn` is what the player starts: it draws in a window the player gives it and takes commands from its input. `host.gd` lists them, and `experiments/godot-window` shows it at work. An exported canvas program opens it by itself.

## Test

```powershell
uv run --offline --no-project python canvases/tests/test_host.py GODOT D:/titania/mka-desktop/build/test-song
godot --headless --path canvases -s res://tests/test_space_time.gd
godot --path canvases --resolution 640x360 -s res://tests/measure_notes.gd
godot --path canvases --disable-vsync --resolution 512x288 -s res://tests/measure_flashes.gd -- D:/titania/mka-desktop/build/xanadu 0 160
```

The first line checks the commands and the clock of `host.tscn`, without a window; `GODOT` is the path of Godot itself, not of its console version. The second rides four maps and fails on a jump, a sudden turn or a dip under the sheet. The third counts how much of the picture each note changes. After `--` it takes a song folder, the note to start from and how many to step over. The last draws every frame between two times and lists where more than a quarter of the picture changes brightness within four frames.

## Parts

| File | Holds |
| --- | --- |
| `song_map.gd` | Reads a map. Every canvas gets the same one. |
| `main.gd` | A stand that plays a song and shows a canvas. It is not the player. |
| `host.gd` | Shows a canvas inside the player's window and follows the player's clock |
| `space_time/ride.gd` | The default score: speed, tricks, the bowl and the string, worked out from any map |
| `space_time/land.gd`, `sheet.gdshader` | The shape of the sheet. Both hold the same sums; change them together. |
| `space_time/space_time.gd` | Builds the place once, then draws any moment |
| `tools/make_test_song.py` | Makes the test song and its exact map |
| `tools/map_from_film.py` | Makes a song folder from the events recorded for the Xanadu film in `D:\rush-mix-viz`. It only reads that folder, and copies no lyrics. |

## What a canvas promises

- `prepare(map)` once for a song, then `show_at(seconds)` for any moment, in any order. What it shows depends on the map and the time alone.
- It reads no files, plays no sound and analyses nothing.

`map.json` is a draft, not the cue file format. That is a later step in MKA Studio's plan.

## How Space-time answers a song

| In the map | In the picture |
| --- | --- |
| Section | A color of its own, seen ahead before it is reached. A held speed. |
| Note | A block of light rises ahead, left to right by pitch, and its squares of the sheet light |
| Kick, snare, crash | Lines across the way, passed on the beat |
| Fill | Short lines stepping one way across |
| Big moment | A ring of light closes in for 1.15 s, and a trick lands on it: a tumble forward with the board flipping, a spin, a backflip, a roll. The view makes a whole turn in each. Tricks are at least 6 s apart, the strongest moments first. The last of the strongest gets a double spin, high up. |
| A calm stretch without words, in the middle | Circles inside a great well, round a black hole. A long song may have two. |
| A busy stretch without words, in the second half, a solo above all | A grind along a cosmic string that shakes with each note |
| Voice | The worlds in the wells brighten |
