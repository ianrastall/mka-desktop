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

## Test

```powershell
godot --headless --path canvases -s res://tests/test_space_time.gd
godot --path canvases --resolution 640x360 -s res://tests/measure_notes.gd
```

The first rides four maps and fails on a jump, a sudden turn or a dip under the sheet. The second counts how much of the picture each note changes.

## Parts

| File | Holds |
| --- | --- |
| `song_map.gd` | Reads a map. Every canvas gets the same one. |
| `main.gd` | A stand that plays a song and shows a canvas. It is not the player. |
| `space_time/ride.gd` | The default score: speed, tricks, the bowl and the string, worked out from any map |
| `space_time/land.gd`, `sheet.gdshader` | The shape of the sheet. Both hold the same sums; change them together. |
| `space_time/space_time.gd` | Builds the place once, then draws any moment |
| `tools/make_test_song.py` | Makes the test song and its exact map |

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
| Big moment | A ring of light closes in for 1.15 s, and a trick lands on it: flip, spin, backflip, roll. The last of the strongest gets a double spin, high up. |
| A calm stretch without words, in the middle | Circles inside a great well, round a black hole |
| A busy stretch without words, in the second half | A grind along a cosmic string that shakes with each note |
| Voice | The worlds in the wells brighten |
