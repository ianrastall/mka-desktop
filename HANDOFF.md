# MKA Desktop, second version

Version 0.6.0 is the first working player of the second version: it opens an MKA, plays it, and Space-time follows the song in the window or on the full screen. [The vision](docs/vision.md) says what the second version is, the rules it follows and what is still open. The program that makes the cue data is `D:\titania\mka-studio`; it does not write this player's cues yet.

## The player

- `Xanadu with cues.mka` in this folder is the song to try it with. Git ignores it, as it holds a recording.
- The playback, resume and interface code came back from commit `ba4fff2` without the tunnel, tempo and camera parts. New are the song clock (`core/domain/src/player.rs`), the reading of cues (`maps.rs`) and the canvas program's keeper (`services/`).
- Tested in Debug and Release: 10 of 10 in each. Also tried by hand on 2026-12-24: full screen and back, pause, an album of two songs with a cue map each, a canvas killed while playing (a new one after 2.4 s), closing (nothing left running), and the installed copy from Start.
- `tests/stage2_chapters.py`, `stage3_resume.py` and `stage5_window.py` pass: chapters, resume after a kill, exits, closing the window, the space bar. They need albums of an hour or more, given by their full paths. The window closes within 0.24 s.
- The canvas program comes to the front when it opens. `Canvas::keepKeys` keeps the keyboard with the player; `stage5_window.py` fails without it.
- Not tried: a real double-click on the picture, two screens with different scaling, several hours of play.
- The next song's ride is only made ready when that song begins, so its picture can start up to about a second late.
- Picture against sound: 21 ms early, `experiments/live-sync`.
- Playing, the canvas takes 6 to 13% of one processor core and the player under 1%. Paused, the canvas takes about 1%.

## Canvases

On 2026-12-24 Ian asked for Space-time to be the solar system itself. That is built: `canvases/README.md` says what is true in it and what is not. The two films in this folder show the ride from before that.

The journey through the Beastie Boys mix is built, from Neptune to the Sun and out again: `docs/solar-system.md`. `Beastie-Boys-Mix.wav` in this folder is the new mix, `Solar-system.jpg` a sheet of pictures along the way; Git ignores both. To watch it, with the song folder made as `mix/README.md` says:

```powershell
& "$env:LOCALAPPDATA\Programs\Godot-4.8-TubeCity\Godot_v4.8-stable_win64.exe" --path D:\titania\mka-desktop\canvases -- --song=D:/titania/mka-desktop/build/beasties/song
```

- The installed player does not have it yet.
- This is the twelfth version of the ride, made on 2026-12-24. The tenth and the eleventh had a column of light for each of the four men, lit when he was on. Ian took that back: a good idea, but it cannot be done well enough. The lights are now lights, in whatever pattern carries the emotion on (`canvases/space_time/pattern.gd`; `canvases/README.md` says how), and Ian asked for the whole video, song by song. The scripts that heard who was on are in Git up to `4e4b3d8`.
- The planets and moons stand where JPL's Horizons puts them at noon on 24 December 2026 (`canvases/space_time/journey.gd`). Every world is passed at about the same height, 20,000 km (`HEIGHT` in `solar.gd`), so they look as large against each other as they are. Before, small ones were passed much nearer. Checked on 2026-12-24 against orbits, sizes and moon distances written down apart from the code (`build/drawn.py`): the ways between the planets agree to 0.01 au, and each world is drawn as large as it looks from there, within 4% in the middle.
- We come from the heliopause at 120 au and go back out to it. The most is 1,460 times the speed of light. Neptune to Uranus is 26.4 au in six and a half minutes. Each planet is met once on the way in; on the way out the Earth and Jupiter.
- Moons in it: Triton; Titania, Oberon; Titan, Rhea; Ganymede, Callisto, Europa, Io; ours. `order_moons()` keeps their planet out of our way.
- The wells, worlds, rings, rocks, stars, dust, Van Allen belts and corona answer the drums: `canvases/README.md`, "How Space-time answers a song".
- Of 41 kick-ins in the mix, we land on 32. Of 44 falls, 32 throw us. Of 138 landings, 135 are on a measure; of 40 in Xanadu, 38. There are 46 rolls and loops.
- The view turns 10 degrees a second in the middle, 90% of the time under 22. It is tipped more than 60 degrees for 4.8% of the ride. The planets are in the picture for 61 to 92% of the time we are at them, the moons for 46 to 59%. The eyes are 950 above the sheet, not 360, or the outer columns would lie behind the slope.
- The picture shows no words and no figures.
- `mix/film_mix.py` films the mix in 4K, 60 frames a second, one video for each song, `Space-time 01 ....mp4` and so on in this folder, and puts the whole together if there is room on the disk. Git ignores them. It goes on where it was if it is stopped. Fifteen seconds take a little under two minutes, so the whole mix about five hours.
- A tiny man waves from Ganymede, Io and Mercury (`choose_guy()` in `space_time.gd`): a wish of a friend of Ian's.
- All tests of the ride pass: the mix in seven parts, the made-up song, Xanadu and the song without a map of its own. So do those of the journey and of the host.
- The lights fill 5.4% of the picture in the middle. Of 1,190 moments, one every two seconds, they fill less than 1.5% of it in 70 and less than 0.5% in 33: in loops, at the Sun, and where nothing plays. With the four columns it was 3.7%, 162 and 47.
- The floor is half see-through: `solid` in `sheet.gdshader` sets it. Rings, air and comet tails still end where they pass behind the floor.
- Flashing: 2 of 149,452 frames change more than a quarter of the picture, both at 38:24 (35%), as we swing round the Sun. The eighth version had 13.
- The authenticity check has begun (2026-12-24): sunlight, sky, poles, spins, colors, rings and comets are corrected. `docs/solar-system.md` says what was wrong and what is left.
- Seven Godot windows drawing at once made the graphics card drop one of them ("device lost", nvlddmkm event 153). With four the same stretch runs through. A single ride has never done it.

Space-time runs in Godot 4.8, in `canvases/`, whose `README.md` says how to run and test it. It plays a whole made-up song of 160 s. `Space-time.mp4` in this folder is that song filmed, and Git ignores it.

- It also rides the whole of Xanadu (10:40), from the events recorded for the second Rush film. `canvases/tools/map_from_film.py` makes that song folder in `build/xanadu`; the sound and the map stay out of Git. `Space-time Xanadu.mp4` in this folder is the ride filmed. Maps made by MKA Studio are still to come.
- The Xanadu map holds 2,308 notes, 1,512 drum hits and 45 big moments, and 94% of the 708 clear events that a separate listener found from 1:52 on.
- It also runs inside a Qt window, tested in `experiments/godot-window`: 60 frames a second, within 10 ms of the song on the screen. That folder's `README.md` has the numbers, how it works and what the player must still take care of.
- Ian said yes to the Xanadu ride on 2026-12-24, and then asked for the view to turn in every trick. Seven of its 28 had turned only the board; the view now goes head over heels in them: at 1:26, 2:30, 3:36, 5:07, 6:40, 7:16 and 8:44. `Space-time Xanadu.mp4` shows this; `Space-time.mp4`, the test song, was filmed before it.

### Performance

GeForce GTX 1660 Ti, 3840 x 2160, the Godot 4.8 editor program, a whole song run through without waiting for the screen, 2026-12-24, with the solar system:

| Song | Frame, middle | 99% under | Longest | Graphics | Script |
| --- | --- | --- | --- | --- | --- |
| Beastie Boys mix, 41:31, in 20 s | 6.67 ms | 7.58 ms | 8.28 ms | 6.24 ms | 0.77 ms |
| Xanadu, in 20 s | 7.14 ms | 8.33 ms | 8.92 ms | 6.51 ms | 0.65 ms |

These are of the twelfth version. The eleventh took 7.14 ms for both in the middle. A frame has 16.67 ms at 60 Hz. The card slows as it warms, so compare versions turn about, in the same minutes.

Getting the mix ready takes 7 s for the flight alone and up to 12 s with every test running at once, and Xanadu about 3 s: the flight is worked out as a whole before the song begins. The player should do this while something else is shown.

## Kept

- `installer/app.ps1`: the AppId and AppUserModelID, which must never change.
- `third_party/README.md`: which libmpv build is in the ignored `third_party/libmpv`.

## On this computer

Version 0.6.0 is installed over 0.5.0, with its settings and history kept. The videos and pictures of the first version are still in this folder, ignored by Git. `BPM-backup` holds the original chapter data of the music library from before tempo tags were written. Do not delete it.
