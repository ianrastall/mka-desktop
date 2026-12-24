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

Git does not keep Godot's import settings. In a fresh clone, import once, set `compress/mode=2`, `compress/high_quality=true`, `mipmaps/generate=true` and `detect_3d/compress_to=0` in every `.import` file in `space_time/surfaces`, and import again. `space_time/sky/milky_way.jpg` needs the same, but no mipmaps.

## Test

```powershell
uv run --offline --no-project python canvases/tests/test_host.py GODOT D:/titania/mka-desktop/build/test-song
godot --headless --path canvases -s res://tests/test_space_time.gd
godot --path canvases --resolution 640x360 -s res://tests/measure_sound.gd -- D:/titania/mka-desktop/build/beasties/song 3 160
godot --path canvases --disable-vsync --resolution 512x288 -s res://tests/measure_flashes.gd -- D:/titania/mka-desktop/build/xanadu 0 160
```

The first line checks the commands and the clock of `host.tscn`, without a window; `GODOT` is the path of Godot itself, not of its console version. The second flies through five maps and fails on a jump, a sudden turn, a dip under the sheet or under the rings of Saturn, a world or a rock too close, or worlds out of order; `made`, `song` or `film` after `--` rides only those. The third counts how much of the picture a hit in the sound changes. After `--` it takes a song folder, the hit to start from and how many to step over. `mix FOLDER FROM TO` rides one stretch of a long map; run the stretches of a whole mix side by side. The last draws every frame between two times and lists where more than a quarter of the picture changes brightness within four frames.

## Parts

| File | Holds |
| --- | --- |
| `song_map.gd` | Reads a map. Every canvas gets the same one. |
| `main.gd` | A stand that plays a song and shows a canvas. It is not the player. |
| `host.gd` | Shows a canvas inside the player's window and follows the player's clock |
| `space_time/flight.gd` | The flight, worked out from any map: the wells, the way through them, when we leave one and land in the next on the beat, the speed, and the rolls and loops in the air |
| `space_time/drama.gd` | The ups and downs of the song, from its sound: how full it is at every moment, where it kicks in, where it falls back, and where there is nothing |
| `space_time/solar.gd` | The solar system: its measurements, and where in the song each planet is passed |
| `space_time/world.gdshader`, `air.gdshader`, `surfaces/` | The worlds as they look, from pictures, with relief, the light of the Sun and air where there is some |
| `space_time/ring.gdshader`, `saturn_rings.gdshader`, `belts.gdshader`, `comet.gdshader`, `rock.gdshader`, `dust.gdshader` | Rings, the Van Allen belts, comets, rocks, and the dust that shows our speed. `sky.gdshader` draws the Sun and the Milky Way, `stars.gdshader` the stars. |
| `space_time/lights.gdshaderinc`, `noise.gdshaderinc` | The squares of light, for the sheet and for the rings of Saturn; noise for rocks and ground |
| `space_time/land.gd`, `sheet.gdshader` | The shape of the sheet. Both hold the same sums; change them together. |
| `space_time/space_time.gd` | Builds the place once, then draws any moment |
| `tools/make_test_song.py` | Makes the test song and its exact map |
| `tools/make_surfaces.py`, `tools/make_maps.py` | Make the pictures in `space_time/surfaces` from the originals in `third_party/planets` |
| `tools/add_sound.py` | Adds the sound of `song.wav` to `map.json`: how loud each of 16 bands is, 60 times a second. The squares of light show it. |
| `tools/make_sky.gd` | Makes `space_time/sky` from the star list and the Milky Way in `third_party/stars` |
| `tools/licenses.gd` | Writes the licences of Godot and its parts for the installer |
| `tools/map_from_film.py` | Makes a song folder from the events recorded for the Xanadu film in `D:\rush-mix-viz`. It only reads that folder, and copies no lyrics. |

## What a canvas promises

- `prepare(map)` once for a song, then `show_at(seconds)` for any moment, in any order. What it shows depends on the map and the time alone.
- It reads no files, plays no sound and analyses nothing.

`map.json` is a draft, not the cue file format. That is a later step in MKA Studio's plan.

## The solar system

The ride goes from Eris in to the Sun, once in every song, past Neptune, Uranus, Saturn, Jupiter, Mars, Earth, Venus and Mercury in their order. A short song leaves out some of the small bodies.

| What | True | Changed so that it can be seen |
| --- | --- | --- |
| Distance from the Sun | The order in which we first meet the planets; the spacing follows the logarithm | Stretched between, and moved so that each planet is met on a beat |
| Size | Roughly the order | A world is no larger than leaves our way clear, so some large ones are smaller here than their order says |
| Shape of a well | A round floor inside, 1/r outside, as the potential of a ball has | Led to nothing at 4.5 radii, so that the wells do not add up to one great hollow |
| The Sun's well | It lies under everything and grows steeper on the way in | The true one would hide every planet, so its slope is chosen: 3 units down for every 100 in, and more towards the end |
| Depth of a well | | Every well is as deep as it is wide, so that its wall throws us. How wide it is follows from the music. |
| Where bodies stand | The order in which we first meet them | Each stands in a well we circle, and its size is made to fit. Wells of our own have no body in them. |
| Orbits | | Worlds stand still in their wells while we are among them |
| Moons | Each near its own planet in the song | Each stands in a well of its own |
| Turning | Periods against each other, tilt, direction | An Earth day is 70 s |
| Rings | Their distances in radii of the planet, and the gaps in Saturn's | Brightness |
| Stars, Milky Way | Place, order of brightness and color of the 9,096 stars the naked eye sees | A little brighter. We always look the way the Sun stands from the Earth on 24 December, towards the middle of the Milky Way. |
| Belts | Where the asteroids and the outer belt lie. Rocks are thickest there. | How many, and a few everywhere |
| Comets | They are faster than we are, and their tails point away from the Sun | Real ones have tails only inside about 6 au. How near they come. |
| Van Allen belts | Two shells along the lines of the Earth's field, reaching 2.0 and 4.8 radii, tilted 9.4 degrees; protons drift west and electrons east | How fast, and that they can be seen at all |

**The sky holds only what is there** (Ian, 2026-12-24): the charted stars, the Milky Way, the Sun with its corona, and the planets. No colored haze. The light of the music stays on the sheet and on the rings of Saturn.

### What is not photographed

Nothing on a world is painted, but these pictures are not all of that world:

- **Filled in.** No spacecraft has seen all of these. The share that was photographed: Io 99%, Pluto 78%, Miranda 36%, Umbriel 34%, Oberon 32%, Ariel 31%, Titania 29%, Triton 22%. The rest is other ground of the same world, turned round.
- **Borrowed.** There is no map of Eris, Makemake or Haumea; they wear those of Rhea, Callisto and Tethys, in their own tint. Vesta wears that of Phobos.
- **Light.** The Sun lights every world, but part of the light comes from our side, so that we do not pass a black disc: 35% of the way for the Earth, 75% for the others.

The planets do not stand where they are today: each is passed as the ride crosses its orbit. The numbers are from JPL Solar System Dynamics (ssd.jpl.nasa.gov).

## A map with a route

A map may hold `route`, for a journey through a whole mix; `flight.gd` describes it at the top. Then the song has a place for every stop: moons with wells of their own, the rings of Saturn to fly over, a stretch thrown clear, and a swing round the Sun and out past every planet. `mix/make_map.py` writes one for the Beastie Boys mix.

## The flight

- It is a ship on a joyride, not pictured. Gravity does the work: we fall into a well, swing round and are thrown off its far wall, and the pull there sets how high we go.
- It uses the solar system like an empty pool. We come back to a world up to three times, across it another way each time, and then go on.
- The landing is on the first beat of a measure, and the arc and the speed are worked out backwards from it: 134 of 136 in the mix. The other two are the one that opens Pass The Mic and the plunge to the Sun, whose lowest point is on the beat instead.
- In the air the ship rolls, corkscrews, loops and tumbles. The turning starts and stops softly and is done before we land.

## How Space-time answers a song

| In the map | In the picture |
| --- | --- |
| Sound | Squares of light on the sheet, in 16 lanes: bass in the middle, high notes at the edges, left and right as in the recording. A row lights up about a second of travel ahead of us, at the moment it is heard; we ride towards it, and it goes out before we reach it. Beyond, what is to come glows faintly. All that is lit beats with what sounds now in its lane. |
| How full the song is | How fast we are, how long and slow the flights are, and how bright the sheet, the squares and the dust are. A quiet part floats long and dim; a full one is fast, tight and bright. |
| It kicks in | We land on that beat where the flight allows it, the speed steps up, and a larger ripple runs over the sheet |
| It falls back | We are thrown into a long, slow flight |
| Nothing plays | Nothing happens: no squares, no beat, hardly any light on the sheet, and we slow down. Before the music starts we only drift. |
| Section | A color of its own, on a floor that is half see-through |
| Kick | The view widens by about a degree for a moment |
| Measures | They time the flight: into a well, round it, off its wall, and down in the next one on a first beat |
| Turns in the air | Rolls and loops only in full parts, at least 24 s apart |
| A stronger section | A comet overtakes us during a flight |
| How far through the song | How close the Sun is, and how fast we are |

A map without `sound` gets rows made from its drums and notes.
