# Canvases

A Godot 4.8 project that holds the canvases. `docs/canvases.md` in the repository says what is planned; this says how what exists works.

## Run

Godot on this computer is `%LOCALAPPDATA%\Programs\Godot-4.8-TubeCity\Godot_v4.8-stable_win64_console.exe`, called `godot` below. Run from the repository's root.

```powershell
uv run --no-project --with numpy --with scipy python canvases/tools/make_test_song.py build/test-song
godot --headless --path canvases --import
godot --path canvases
```

Space pauses, the left and right arrows move five seconds, F fills the screen, and Escape closes. After `--`, `--song=FOLDER` plays another folder with a `map.json` and a `song.wav`, `--at=SECONDS` starts later, and `--measure=15` runs through the song in 15 s and prints how long frames take. `--hud=off` starts without the display.

A song says in its map which canvas it wants; `--canvas=tube_city` or `--canvas=space_time` shows it in another.

`--canvas=voyager` shows the flight of Voyager 2 instead, which has no song. `--canvas=theremin` shows space-time as a theremin; its song folder is made by `mix/make_orb.py`.

`host.tscn` is what the player starts: it draws in a window the player gives it and takes commands from its input. `host.gd` lists them. `next FOLDER` has the coming song made ready while the present one goes on. And `experiments/godot-window` shows it at work. An exported canvas program opens it by itself.

Git does not keep Godot's import settings. In a fresh clone, import once, set `compress/mode=2`, `compress/high_quality=true`, `mipmaps/generate=true` and `detect_3d/compress_to=0` in every `.import` file in `space_time/surfaces`, and import again. `space_time/sky/milky_way.jpg` needs the same, but no mipmaps.

## Test

```powershell
uv run --offline --no-project python canvases/tests/test_host.py GODOT D:/titania/mka-desktop/build/test-song D:/titania/mka-desktop/build/tube-city/tomsawyer
godot --headless --path canvases -s res://tests/test_tube_city.gd
godot --headless --path canvases -s res://tests/test_tube_city.gd -- D:/titania/mka-desktop/build/tube-city/tomsawyer
godot --headless --path canvases -s res://tests/test_space_time.gd
godot --headless --path canvases -s res://tests/test_journey.gd -- D:/titania/mka-desktop/build/test-song
godot --headless --path canvases -s res://tests/test_music_way.gd
godot --headless --path canvases -s res://tests/test_voyager.gd
godot --headless --path canvases -s res://tests/test_theremin.gd -- D:/titania/mka-desktop/build/orb/whole
godot --path canvases --resolution 640x360 -s res://tests/measure_sound.gd -- D:/titania/mka-desktop/build/beasties/song 3 160
godot --path canvases --disable-vsync --resolution 512x288 -s res://tests/measure_flashes.gd -- D:/titania/mka-desktop/build/xanadu 0 160
```

`test_tube_city.gd` rides through made-up maps, or through the song folders given to it, and fails on a jump, a sudden turn, a step back, or a drum or chamber out of place. The other lines, in their order: the first checks the commands and the clock of `host.tscn`, without a window, and with a second song that wants Tube City the change from one canvas to the other; `GODOT` is the path of Godot itself, not of its console version. The second flies through five maps and fails on a jump, a sudden turn, a dip under the sheet or under the rings of Saturn, a world too close, or worlds out of order; `made`, `song` or `film` after `--` rides only those. The third checks where we are in the solar system and how far from each world, and that a beat lights up well ahead of us and is out when it gets here. The fourth paints a small song whose every note is known. The fifth holds the flight of Voyager 2 against the days and distances NASA gives. The sixth goes through a flight laid out for a mix: the beat never runs back, the view turns slowly, nothing jumps, and the planets are passed as near as they were. The seventh counts how much of the picture a hit in the sound changes. After `--` it takes a song folder, the hit to start from and how many to step over. `mix FOLDER FROM TO` rides one stretch of a long map; run the stretches of a whole mix side by side. The last draws every frame between two times and lists where more than a quarter of the picture changes brightness within four frames.

## Parts

| File | Holds |
| --- | --- |
| `song_map.gd` | Reads a map. Every canvas gets the same one. |
| `main.gd` | A stand that plays a song and shows a canvas. It is not the player. |
| `host.gd` | Shows a canvas inside the player's window and follows the player's clock |
| `canvases.gd` | Which canvases a song may ask for |
| `tube_city/ride.gd`, `held.gd` | The ride through Tube City, worked out from any map |
| `tube_city/looks.gd` | The eleven looks of the Rush video. A song without looks of its own gets some of them. |
| `tube_city/tube_city.gd`, `*.gdshader` | Draw it: the tube, the greater one outside, the trusses between, and the frequency bars |
| `space_time/flight.gd` | The flight, worked out from any map: the wells, the way through them, when we leave one and land in the next on the beat, the speed, and the rolls and loops in the air |
| `space_time/drama.gd` | The ups and downs of the song, from its sound: how full it is at every moment, where it kicks in, where it falls back, and where there is nothing |
| `space_time/solar.gd` | The solar system: its measurements, and where in the song each planet is passed |
| `space_time/world.gdshader`, `air.gdshader`, `surfaces/` | The worlds as they look, from pictures, with relief, the light of the Sun and air where there is some |
| `space_time/ring.gdshader`, `saturn_rings.gdshader` | The rings. `sky.gdshader` draws the Sun and the Milky Way, `stars.gdshader` the stars. |
| `space_time/beats.gdshaderinc`, `noise.gdshaderinc` | The beats along our way, for the sheet and the rings of Saturn; noise for ground and ice |
| `space_time/land.gd`, `sheet.gdshader` | The shape of the sheet. Both hold the same sums; change them together. |
| `space_time/space_time.gd` | Builds the place once, then draws any moment |
| `theremin/theremin.gd`, `sheet.gdshader` | Space-time as a theremin, on the flight of Voyager 2 |
| `space_time/music_way.gd`, `music_way.gdshader` | The music painted on the ground along our way |
| `space_time/ground.gdshaderinc` | How deep space-time lies at a place, for the sheet and for that strip |
| `tools/hear.py` | Hears strikes, the line of the bass, gliding and held tones in the separated instruments of a song |
| `voyager/voyager.gd`, `hud.gd` | The flight of Voyager 2 from the Earth to Neptune in 64 seconds, and the display over it |
| `voyager/voyage.bin`, `voyage.json` | That flight, 60 rows a second: where everything is, seen from the craft, how fast it goes and where we look |
| `tools/read_voyager.py`, `make_voyage.py` | Read the flight from JPL's Horizons, and make those two files from it |
| `tools/make_test_song.py` | Makes the test song and its exact map |
| `tools/make_surfaces.py`, `tools/make_maps.py` | Make the pictures in `space_time/surfaces` from the originals in `third_party/planets` |
| `tools/add_sound.py` | Adds the sound of `song.wav` to `map.json`: how loud each of 16 bands is, 60 times a second. `drama.gd` reads the ups and downs of the song from it. |
| `tools/make_sky.gd` | Makes `space_time/sky` from the star list and the Milky Way in `third_party/stars` |
| `tools/licenses.gd` | Writes the licences of Godot and its parts for the installer |
| `tools/film.py` | Films a ride, or a part of it, in 4K or smaller, with its sound. It films pieces side by side and joins them. |
| `tools/map_from_film.py` | Makes a song folder from the events recorded for the Xanadu film in `D:\rush-mix-viz`. It only reads that folder, and copies no lyrics. |

## What a canvas promises

- `prepare(map)` once for a song, then `show_at(seconds)` for any moment, in any order. What it shows depends on the map and the time alone.
- It reads no files, plays no sound and analyses nothing.
- `plan(map)` may run on another thread before `prepare(map, plan)`. The player does that, as a long mix takes seconds to lay out.

`map.json` is one map of those in `docs/strophe-file.md`.

## Tube City

A tube 1,600 meters across inside a greater one, with trusses between them, lit in sections. The look and the ride are those of the last eleven songs of the Rush video. A new canvas needs `plan(map)`, `prepare(map, plan)` and `show_at(seconds)`, and a line in `canvases.gd`.

| In the map | In the picture |
| --- | --- |
| Measures | Each is a round chamber. The notes of a measure light up in the chamber ahead, each at its own place in the bar, and we fly in as the next measure starts. |
| Kick, snare, crash | A bar across the road, a riveted hoop, a white ring, seen ahead at the moment they are played |
| Fills | Plates, each a step further round the tube, so that a roll is a spiral |
| Sections | Their intensity sets the light, how far the tube opens, and how high we fly. The tint changes with each. |
| How intense the song is | Speed, 3,500 to 14,000 km/h, in levels that are held. It steps up as something kicks in and sinks only where the song mellows for a good while. |
| Big moments | A ring of light comes up the tube and is with us on the moment, and brings a color of its own |
| `bars` | The frequency bars along the bottom, at 60% opacity |

We circle the tube one way only. `measure_flashes.gd` finds where too much of the picture flashes three times in a second, which is the rule of the broadcasters; hold the light back there with `calm`.

## The solar system

The planets stand where they truly stood on 24 December 2026, and between two of them we cross the whole true distance. `space_time/journey.gd` works that out. In a song without a route of its own the ride goes in towards the Sun past as many planets as there is time for, about one a minute. In the Beastie Boys mix the route decides: each planet is met once on the way in, one to a song or two.

| What | True | Changed so that it can be seen |
| --- | --- | --- |
| Distances | From planet to planet, from planet to moon, and from the Sun, in kilometers, all along the way | |
| Speed | How fast those kilometers go by. Close to a world it is thousands of kilometers a second, between the inner planets up to some ten times the speed of light, between the outer ones up to about a hundred, and at the edge up to about 1,460. | We gain speed for 14 seconds after a world and lose it before the next. Nothing real goes faster than light, and the view shows none of what that would do. |
| Way | | We go straight from one to the next, while the picture swings from well to well with the music |
| Size | As large as it looks from that distance. We pass every world at the same height, about 20,000 km, so Jupiter fills more than half the view and the Moon is a small ball. Moons under 700 km in radius would be points from there: those we pass at about 5,000 km. | Saturn we pass at the height that its rings ask for |
| Shape of a well | A round floor inside, 1/r outside, as the potential of a ball has | Led to nothing at 4.5 radii, so that the wells do not add up to one great hollow |
| The Sun's well | It lies under everything and grows steeper on the way in | The true one would hide every planet, so its slope is chosen: 3 units down for every 100 in, and more towards the end |
| Depth of a well | Where a route says which world we are at, the wells of the worlds are in their true order: the harder a world is to get away from, the deeper (`DEEP` in `land.gd`) | How much deeper is not true: the Sun's would be 4,000 times as deep as that of Mimas. The wells with nothing in them are as deep as they are wide, which follows from the music. They have no lines of depth. |
| Where bodies stand | Their distances | Each stands in a well we pass; the wells between, which carry the ride, hold nothing. Which way a planet stands from us in the picture is not its true direction, and where a moon is on its orbit is left open. |
| Orbits | Shape, tilt and place of the planets on that day, from JPL's approximate elements | Everything stands still |
| Moons | All 18 that are large enough to be round, but for Pluto's, each where it stood on that day. They come in the order of the route if their planet is not in our way there, or else in the order that keeps it furthest from us. | Each stands in a well of its own |
| Turning | Periods against each other, and the poles where the IAU gives them, among the stars. Venus and Uranus turn backwards. A moon keeps one face to its planet. | An Earth day is 70 s, while nothing moves along its orbit. Saturn, whose rings we fly over, leans as the flight needs it. |
| Light | It comes from where the Sun is, so every world has its true phase and season for where the picture puts us | The night side is lifted, to about a tenth and on worlds of cloud to half of that, as in a long exposure. Near the edge of the picture, where a wide view draws a ball out like an egg, worlds are drawn round. |
| Colors | The Sun is white. Neptune is nearly as pale as Uranus, Venus a yellowish white, Titan a dull orange. | A screen cannot show how much brighter the Sun is |
| Rings | Their distances and widths, and the gaps in Saturn's; those of the others are thin and dark | A line too fine for the screen is drawn one dot wide |
| Stars, Milky Way | Place, order of brightness and color of the 9,096 stars the naked eye sees. Behind the Sun stand the stars that are there, seen from where we are. | A little brighter. The Sun hangs 17 degrees over the sheet, and the sky leans with it. |

**Only what is there, and the sheet** (Ian, 2026-12-24): the charted stars, the Milky Way, the Sun with its corona, the planets, their rings and their moons, and the wireframe of space-time. Nothing else is in the picture, and only the wireframe answers the music, and the rings of Saturn where they hide it.

### What is not photographed

Nothing on a world is painted, but these pictures are not all of that world:

- **Filled in.** No spacecraft has seen all of these. The share that was photographed: Io 99%, Pluto 78%, Miranda 36%, Umbriel 34%, Oberon 32%, Ariel 31%, Titania 29%, Triton 22%. The rest is other ground of the same world, turned round.
- **Borrowed.** There is no map of Eris, Makemake or Haumea; they wear those of Rhea, Callisto and Tethys, in their own tint. Vesta wears that of Phobos.

The numbers are from JPL Solar System Dynamics (ssd.jpl.nasa.gov).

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
| Drums | Each strike lights the lines of the sheet 1.6 s of travel ahead of us. The place lies still on the sheet, so the light comes towards us; it dims over the last part of the way and is out when it gets here. The kick lights the great lines before us in the color of the section. The snare, fills and crashes light the great and the fine lines, whiter and further out to the sides; other drums light the fine ones faintly, and so do the notes where no drum plays; there the bass strikes as the kick does. Over the rings of Saturn, which hide the sheet, the beats run through the narrow rings themselves. `show_beats()` in `space_time.gd` lays them out, `sheet.gdshader` draws them. |
| How full the song is | How fast we are, how long and slow the flights are, and how bright the sheet is. A quiet part floats long and dim; a full one is fast, tight and bright. |
| It kicks in | We land on that beat where the flight allows it, the speed steps up, and a larger ripple runs over the sheet |
| It falls back | We are thrown into a long, slow flight |
| Nothing plays | Nothing happens: hardly any light on the sheet, and we slow down. Before the music starts we only drift. |
| Section | A color of its own, on a floor that is half see-through |
| How fast we truly are | The view widens |
| Measures | They time the flight: into a well, round it, off its wall, and down in the next one on a first beat |
| Turns in the air | Rolls and loops only in full parts, at least 24 s apart |
| How far through the song | How close the Sun is, and how fast we are |

A map without `sound` gets rows made from its drums and notes.

## The music on our way

A map with `show` has names, numbers and words written over the picture: `space_time/labels.gd` says what may be in it. The name of the world we come to, how far off its ground is and how wide it is, one world at a time; how fast we truly go, and how many times the speed of light that is; words that are spoken in the music; and a fade from black and to black. Words belong to their writers: keep them out of Git.

A map with `beats` and `bass` (`mix/make_orb_ride.py` writes one) has its music painted on the ground of the ride. `docs/strophe-file.md` says what the map holds. `space_time/music_way.gd` lays a strip along the way we shall go, over the wells and over the rings of Saturn; `music_way.gdshader` draws it.

- What sounds now lights up six beats ahead of us and lies still there. We ride over it, and over the line of each beat on a beat.
- The fire is the bass and nothing else, by one rule for the whole mix: every half tone is the same step to the side, low to the left and high to the right. A held note runs straight, a slide bends, a new note is a step. Without a bass there is no fire. `bass_path` in `tools/hear.py` follows the pitch.
- The drums, the high notes and the beginnings of the bass notes light squares of their own.
- The strikes in the lines of the sheet itself are dimmed to 0.3, so that nothing is said twice.
- `mix/orb_route.json` says when we are at which world, and the colors of each part.

## Space-time as a theremin

- The sheet scrolls at the tempo of the music and nothing changes that: a line for each beat, a stronger one for each bar.
- The drums, the bass and the high notes light squares, each in its own place and at its own moment. A square lights up 2.5 s ahead of us (high notes 4.1 s) and dims on its way here.
- The bass presses the sheet down where its pitch is, low to the left and high to the right, as deep as it is loud. Tones that glide lift it, along the curve they glide, and shine.
- Everything on the sheet is counted in beats, so the tempo may change. Where there is no beat it slows down and coasts, and a square strikes at its own moment, not on a line.
- Something else leads in each part (`PARTS` in `mix/make_orb.py`). On the way to Uranus it is the tune: every held note is a ridge at its pitch, as long as it sounds. At Jupiter it is the bass, which slides: a shining river in a canyon, the deep drum presses down the whole sheet, and a long swelling sound lifts both sides. In the plane of Saturn's rings the drums bend the sheet themselves.
- The place of the craft at each second is in `WAY`, where we look in `LOOK`, and how high, how wide and how steeply in `HEIGHT`, `VIEW` and `DOWN`.
- True: every planet, moon and ring, the stars and the Sun, seen from where Voyager 2 was, from the Earth in 1977 to Neptune in 1989. Jupiter is seen in a narrow view, as Voyager 2 stayed far away. The pace, where we look and how wide the view is are ours. Not true: the size of the sheet and that sound bends it.

## The flight of Voyager 2

A short of its own, not a canvas for songs. Every distance and speed on the display, and the place and light of every planet and moon in the picture, are those of the real flight, from Horizons. Not from the flight are:

- The pace. Next to a planet minutes or hours go by in a second, between two of them months.
- Where we look and how wide the view is. The craft's own cameras were narrower.
- How far each planet has turned. It turns at its true speed as we pass it, but which side it showed is not known here. The clouds are those of the maps, not of those days.
- The night sides, which are lifted as in the ride, and the sky, which is brighter than the eye would see it beside a planet.
