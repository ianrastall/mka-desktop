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
godot --path canvases --resolution 640x360 -s res://tests/measure_notes.gd
godot --path canvases --disable-vsync --resolution 512x288 -s res://tests/measure_flashes.gd -- D:/titania/mka-desktop/build/xanadu 0 160
```

The first line checks the commands and the clock of `host.tscn`, without a window; `GODOT` is the path of Godot itself, not of its console version. The second rides five maps and fails on a jump, a sudden turn, a dip under the sheet, a planet too close or planets out of order; `made`, `song` or `film` after `--` rides only those. The third counts how much of the picture each note changes. After `--` it takes a song folder, the note to start from and how many to step over. `mix FOLDER FROM TO` rides one stretch of a long map; run the stretches of a whole mix side by side. The last draws every frame between two times and lists where more than a quarter of the picture changes brightness within four frames.

## Parts

| File | Holds |
| --- | --- |
| `song_map.gd` | Reads a map. Every canvas gets the same one. |
| `main.gd` | A stand that plays a song and shows a canvas. It is not the player. |
| `host.gd` | Shows a canvas inside the player's window and follows the player's clock |
| `space_time/ride.gd` | The default score: speed, the wells we whip round, the jumps between them, the great wells and the string, worked out from any map |
| `space_time/tricks.gd` | What each maneuver does to the view, from takeoff to landing. There is no rider or vehicle in the picture. |
| `space_time/solar.gd` | The solar system: its measurements, and where in the song each planet is passed |
| `space_time/planet.gdshader`, `ring.gdshader`, `comet.gdshader`, `belts.gdshader` | How the planets, their rings, the comets and the Van Allen belts are drawn. `sky.gdshader` draws the Sun and the Milky Way, `stars.gdshader` the stars. |
| `space_time/surface.gdshader`, `saturn_rings.gdshader`, `surfaces/` | Jupiter, Saturn, the Earth, the Moon and Mars as they look, from pictures. The other worlds are drawn in lines. |
| `space_time/land.gd`, `sheet.gdshader` | The shape of the sheet. Both hold the same sums; change them together. `string.gdshader` repeats those of the Sun's well. |
| `space_time/space_time.gd` | Builds the place once, then draws any moment |
| `tools/make_test_song.py` | Makes the test song and its exact map |
| `tools/make_coast.py` | Makes `space_time/coast.png`, the coasts of the Earth, from Natural Earth |
| `tools/make_surfaces.py` | Makes the pictures in `space_time/surfaces` from the originals in `third_party/planets` |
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
| Distance from the Sun | The order; the spacing follows the logarithm | Stretched between so that a planet fits a great well, and moved up to 8 s to where a section begins |
| Size | The order | About the square root |
| Shape of a well | A round floor inside, 1/r outside, as the potential of a ball has | Led to nothing at 7 radii, so that the wells do not add up to one great hollow |
| The Sun's well | It lies under everything and grows steeper on the way in: about 3% at the start, 20 to 30% at the end, with a pit under the Sun | The true one would hide every planet, so its slope is chosen |
| Depth of a well | From the speed needed to escape the body | The logarithm, so that small bodies make a dip at all |
| Where bodies stand | The order of the planets | A small body or a moon is put into the well we are about to circle, and its size is made to fit. Wells of our own have no body in them. |
| Orbits | Direction, and faster nearer the Sun, for planets, asteroids and the outer belt alike | Speed on the sheet |
| Moons | Order, and their periods against each other | The innermost goes round in 45 s |
| Turning | Periods against each other, tilt, direction | An Earth day is 70 s |
| Rings | Their distances in radii of the planet, and the gaps in Saturn's | Brightness |
| Stars, Milky Way | Place, order of brightness and color of the 9,096 stars the naked eye sees | A little brighter. We always look the way the Sun stands from the Earth on 24 December, towards the middle of the Milky Way. |
| Belts | Where the asteroids and the outer belt lie. Loose rocks are drawn only there. | How many |
| Comets | They are faster than what goes round, their tails point away from the Sun, and one that overtakes us close by pulls us along | Real ones have tails only inside about 6 au. These carry the music, so they have them everywhere. How near they come, and how much they pull. |
| Van Allen belts | Two shells along the lines of the Earth's field, reaching 2.0 and 4.8 radii, tilted 9.4 degrees; protons drift west and electrons east | How fast, and that they can be seen at all |

**The sky holds only what is there** (Ian, 2026-12-24): the charted stars, the Milky Way, the Sun with its corona, and the planets. No colored haze. The light of the music stays on the sheet and on bodies that pass over it.

The planets do not stand where they are today: each is passed as the ride crosses its orbit. The numbers are from JPL Solar System Dynamics (ssd.jpl.nasa.gov).

## A map with a route

A map may hold `route`, for a journey through a whole mix; `ride.gd` describes it at the top. Then the song has a place for every stop: wells circled one way or the other, moons with wells of their own, the rings of Saturn as a rail, rocks to step on, a stretch thrown clear, and a swing round the Sun and out past every planet. `mix/make_map.py` writes one for the Beastie Boys mix.

## How Space-time answers a song

| In the map | In the picture |
| --- | --- |
| Section | A color of its own, seen ahead before it is reached. A held speed. |
| Note | A comet crosses over the sheet ahead: left to right and low to high by pitch, colored by instrument, and gone before it reaches us. The lines under it shine. |
| A stronger section, or a landing between them | A large comet overtakes us close by and its pull takes us along: up to 1.5 times as fast, spent in several seconds. They are at least 30 s apart. |
| Kick | Large panels of the sheet light up in a ring that runs outward from under us |
| Snare | Panels strewn all over light up and are gone |
| Crash | A wide front crosses the sheet and leaves panels glowing |
| Note, on the sheet | One level all round the walls of the wells lights up: low notes at the bottom, high ones at the rim |
| Drums | Also lines across the way, passed on the beat |
| Fill | The smallest panels, here and there, each hit in a color of its own; and short lines stepping one way across |
| Measures | They time the ride: down into a well, round it, off its rim, a maneuver in the air, and down beside the next well on a first beat. One round takes 14 to 19 s, a jump up to 5.4 s. We circle one way for a whole section and the other way in the next. Now and then we ride along the edge of a well instead of on its wall. |
| Big moment | A ring of light closes in for 1.15 s, and a jump lands on it if one can. The last of the strongest gets a double turn with a flip. |
| How loud a part is | Which maneuvers come: McTwists, tweaks, flips, corks and barrel rolls in the loud parts; long airs, handplants and half turns in the calm ones. None comes twice running. |
| A calm stretch without words, in the middle | Tricks inside a great well: round on its wall, out over the rim and back in, about the planet that lies nearest: Jupiter in the test song, Jupiter and then Earth in Xanadu. A long song may have two. |
| A busy stretch without words, in the second half, a solo above all | A grind along a cosmic string that shakes with each note |
| Voice | The planets brighten, and panels that stay the same all through swell |
| Kick, snare, low notes, high notes, voice | Every small body, moon and stud on the sheet listens to one of these and lights up for it alone. So do pieces of the rings of Saturn. |
| How far through the song | How close the Sun is |
