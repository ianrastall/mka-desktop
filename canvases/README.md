# Canvases

A Godot 4.8 project that holds the canvases. `docs/canvases.md` in the repository says what is planned; this says how what exists works.

## Run

Godot on this computer is `%LOCALAPPDATA%\Programs\Godot-4.8-TubeCity\Godot_v4.8-stable_win64_console.exe`, called `godot` below. Run from the repository's root.

```powershell
uv run --no-project --with numpy --with scipy python canvases/tools/make_test_song.py build/test-song
godot --headless --path canvases --import
godot --path canvases
```

Space pauses, the left and right arrows move five seconds, F fills the screen, H takes the display away and brings it back, and Escape closes. After `--`, `--song=FOLDER` plays another folder with a `map.json` and a `song.wav`, `--at=SECONDS` starts later, and `--measure=15` runs through the song in 15 s and prints how long frames take. `--hud=off` starts without the display.

`host.tscn` is what the player starts: it draws in a window the player gives it and takes commands from its input. `host.gd` lists them, and `experiments/godot-window` shows it at work. An exported canvas program opens it by itself.

Git does not keep Godot's import settings. In a fresh clone, import once, set `compress/mode=2`, `compress/high_quality=true`, `mipmaps/generate=true` and `detect_3d/compress_to=0` in every `.import` file in `space_time/surfaces`, and import again. `space_time/sky/milky_way.jpg` needs the same, but no mipmaps.

## Test

```powershell
uv run --offline --no-project python canvases/tests/test_host.py GODOT D:/titania/mka-desktop/build/test-song
godot --headless --path canvases -s res://tests/test_space_time.gd
godot --headless --path canvases -s res://tests/test_hud.gd -- D:/titania/mka-desktop/build/test-song
godot --path canvases --resolution 640x360 -s res://tests/measure_sound.gd -- D:/titania/mka-desktop/build/beasties/song 3 160
godot --path canvases --disable-vsync --resolution 512x288 -s res://tests/measure_flashes.gd -- D:/titania/mka-desktop/build/xanadu 0 160
```

The first line checks the commands and the clock of `host.tscn`, without a window; `GODOT` is the path of Godot itself, not of its console version. The second flies through five maps and fails on a jump, a sudden turn, a dip under the sheet or under the rings of Saturn, a world or a rock too close, or worlds out of order; `made`, `song` or `film` after `--` rides only those. The third checks how lyrics are read, and the figures and notices of the display through the songs it is given. The fourth counts how much of the picture a hit in the sound changes. After `--` it takes a song folder, the hit to start from and how many to step over. `mix FOLDER FROM TO` rides one stretch of a long map; run the stretches of a whole mix side by side. The last draws every frame between two times and lists where more than a quarter of the picture changes brightness within four frames.

## Parts

| File | Holds |
| --- | --- |
| `song_map.gd` | Reads a map. Every canvas gets the same one. |
| `main.gd` | A stand that plays a song and shows a canvas. It is not the player. |
| `host.gd` | Shows a canvas inside the player's window and follows the player's clock |
| `hud.gd` | The display in front of the canvas: see below |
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
- `readings(seconds)`, after `show_at` for the same moment, tells the display the color of now, the speed, the distances and where the next world stands in the picture.

`map.json` is a draft, not the cue file format. That is a later step in MKA Studio's plan.

## The solar system

The planets stand where they truly stood on 24 December 2026, and between two of them we cross the whole true distance. `space_time/journey.gd` works that out. In a song without a route of its own the ride goes in towards the Sun past as many planets as there is time for, about one a minute. In the Beastie Boys mix the route decides: each planet is met once on the way in, one to a song or two.

| What | True | Changed so that it can be seen |
| --- | --- | --- |
| Distances | From planet to planet, from planet to moon, and from the Sun, in kilometers, all along the way | |
| Speed | How fast those kilometers go by. Close to a world it is thousands of kilometers a second, between the inner planets up to some ten times the speed of light, between the outer ones up to about a hundred, and at the edge up to about 1,460. | We gain speed for 14 seconds after a world and lose it before the next. Nothing real goes faster than light, and the view shows none of what that would do. |
| Way | | We go straight from one to the next, while the picture swings from well to well with the music |
| Size | As large as it looks from that distance. We pass every world at the same height, about 20,000 km, so Jupiter fills more than half the view and the Moon is a small ball. | Saturn we pass at the height that its rings ask for |
| Shape of a well | A round floor inside, 1/r outside, as the potential of a ball has | Led to nothing at 4.5 radii, so that the wells do not add up to one great hollow |
| The Sun's well | It lies under everything and grows steeper on the way in | The true one would hide every planet, so its slope is chosen: 3 units down for every 100 in, and more towards the end |
| Depth of a well | | Every well is as deep as it is wide, so that its wall throws us. How wide it is follows from the music. |
| Where bodies stand | Their distances | Each stands in a well we pass; the wells between, which carry the ride, hold nothing. Which way a planet stands from us in the picture is not its true direction, and where a moon is on its orbit is left open. |
| Orbits | Shape, tilt and place of the planets on that day, from JPL's approximate elements | Everything stands still |
| Moons | Those over 700 km in radius that there is time for, each where it stood on that day. They come in the order in which their planet is never in our way. | Each stands in a well of its own |
| Turning | Periods against each other, and the poles where the IAU gives them, among the stars. Venus and Uranus turn backwards. A moon keeps one face to its planet. | An Earth day is 70 s, while nothing moves along its orbit. Saturn, whose rings we fly over, leans as the flight needs it. |
| Light | It comes from where the Sun is, so every world has its true phase and season for where the picture puts us | The night side is lifted to about a tenth, as in a long exposure |
| Colors | The Sun is white. Neptune is nearly as pale as Uranus, Venus a yellowish white, Titan a dull orange. | A screen cannot show how much brighter the Sun is |
| Rings | Their distances and widths, and the gaps in Saturn's; those of the others are thin and dark | A line too fine for the screen is drawn one dot wide |
| Stars, Milky Way | Place, order of brightness and color of the 9,096 stars the naked eye sees. Behind the Sun stand the stars that are there, seen from where we are. | A little brighter. The Sun hangs 17 degrees over the sheet, and the sky leans with it. |
| Belts | Where the asteroids lie. Rocks are met only there. | Far too many |
| Comets | We overtake them, their tails point away from the Sun, and none has one beyond 6 au | How near they come. They are no particular comets. |
| Van Allen belts | Two shells along the lines of the Earth's field, reaching 2.0 and 4.8 radii, tilted 9.4 degrees; protons drift west and electrons east | How fast, and that they can be seen at all |

**The sky holds only what is there** (Ian, 2026-12-24): the charted stars, the Milky Way, the Sun with its corona, and the planets. No colored haze. The music lights the sheet, and through it what is there: see "How Space-time answers a song".

**One exception: the man** (Ian, 2026-12-24, for a friend). On two of the moons, and on Mercury, a man stands on the ground, far off, smiles and waves. He would be four to six hundred kilometers tall, or he could not be seen; else he stands as a man would, is lit from where the Sun is, and turns with his moon. He is meant to be missed. `--guy=off` leaves him out. `choose_guy()` in `space_time.gd` finds the places: three in the Beastie Boys mix.

### What is not photographed

Nothing on a world is painted, but these pictures are not all of that world:

- **Filled in.** No spacecraft has seen all of these. The share that was photographed: Io 99%, Pluto 78%, Miranda 36%, Umbriel 34%, Oberon 32%, Ariel 31%, Titania 29%, Triton 22%. The rest is other ground of the same world, turned round.
- **Borrowed.** There is no map of Eris, Makemake or Haumea; they wear those of Rhea, Callisto and Tethys, in their own tint. Vesta wears that of Phobos.

The numbers are from JPL Solar System Dynamics (ssd.jpl.nasa.gov).

## The display

`hud.gd` lies in front of a canvas, in the stand and in the player's window. Its color is that of the grid lines now, only lighter, and changes with them. Behind the letters it is a little darker, so that they can be read over anything. It is not there before the music starts or after it ends. It holds nothing but what is useful: no messages and no jokes (Ian, 2026-12-24).

- **Upper left.** The song, its number and the time.
- **Upper right.** Our true speed: in multiples of the speed of light, or below a tenth of it in kilometers a second.
- **Foot.** The distance from the Sun; a line from the Sun to Neptune with our place on it; and the next world with its distance and the time to it, or our height above the one we are at.
- **In the picture.** A circle where we are heading, the true horizon, and brackets round the next world.
- **Words.** Off, because they made the ride too literal (Ian, 2026-12-24). `--words=on` shows them at the top, from `lyrics.lrc` beside `map.json`.

## A map with a route

A map may hold `route`, for a journey through a whole mix; `flight.gd` describes it at the top. Then the song has a place for every stop: moons with wells of their own, the rings of Saturn to fly over, a stretch thrown clear, and a swing round the Sun and out again. `mix/make_map.py` writes one for the Beastie Boys mix.

## The flight

- It is a ship on a joyride, not pictured. Gravity does the work: we fall into a well, swing round and are thrown off its far wall, and the pull there sets how high we go.
- We are on our way: past each world once and on, with gentle bends between, never back to the same well.
- The landing is on the first beat of a measure, and the arc and the speed are worked out backwards from it: 135 of 138 in the mix. One of the others is the plunge to the Sun, whose lowest point is on the beat instead.
- `SCALE` in `flight.gd` sets how large and fast everything is. The flight is worked out small and made that many times larger at the end, so its shape and its times stay the same.
- In the air the ship rolls, corkscrews, loops and tumbles. The turning starts and stops softly and is done before we land.

## How Space-time answers a song

| In the map | In the picture |
| --- | --- |
| Sound | Squares of light on the sheet, in 16 lanes: bass in the middle, high notes at the edges, left and right as in the recording. They are what the viewer looks at. A row lights up 1.6 seconds of travel ahead of us, at the moment it is heard, and comes towards us; it dims over the second half of the way and is out when it reaches us. Beyond, what is to come glows faintly. A quiet part is raised, by up to 2.2 times, so that it does not go dark. The view never looks far away from them (`LIT_WITHIN` in `space_time.gd`), but in rolls and loops. Over the rings of Saturn they lie on the rings. |
| How full the song is | How fast we are, how long and slow the flights are, and how bright the sheet, the squares and the dust are. A quiet part floats long and dim; a full one is fast, tight and bright. |
| It kicks in | We land on that beat where the flight allows it, the speed steps up, and a larger ripple runs over the sheet |
| It falls back | We are thrown into a long, slow flight |
| Nothing plays | Nothing happens: no squares, no beat, hardly any light on the sheet, and we slow down. Before the music starts we only drift. |
| Section | A color of its own, on a floor that is half see-through |
| Kick | The wells light up from the bottom, along lines of the same depth. The nearest worlds are lit from below by the sheet, their air glows, and so do the Van Allen belts and the corona. The view widens by about a degree. |
| Snare | The rims of the wells light up, the thin rings glint, the rocks are lit, and the dust takes the color of the section |
| Snares and fills | Another sixth of the stars answers each |
| Tones | Seen from further off, the rings of Saturn are a record: each groove shines with its tone, bass inside and high outside |
| How fast we truly are | The dust draws longer streaks and the view widens |
| Measures | They time the flight: into a well, round it, off its wall, and down in the next one on a first beat |
| Turns in the air | Rolls and loops only in full parts, at least 24 s apart |
| A stronger section | We overtake a comet during a flight |
| How far through the song | How close the Sun is, and how fast we are |

A map without `sound` gets rows made from its drums and notes.
