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

The journey through the Beastie Boys mix is built, from Eris to the Sun and out again: `docs/solar-system.md`. `Beastie-Boys-Mix.wav` in this folder is the new mix, `Solar-system.jpg` a sheet of pictures along the way; Git ignores both. To watch it, with the song folder made as `mix/README.md` says:

```powershell
& "$env:LOCALAPPDATA\Programs\Godot-4.8-TubeCity\Godot_v4.8-stable_win64.exe" --path D:\titania\mka-desktop\canvases -- --song=D:/titania/mka-desktop/build/beasties/song
```

- The installed player does not have it yet.
- This is the fifth version of the ride, made on 2026-12-24. Ian answered "Not yet" to the fourth: the lights lit up only as we crossed them, the movement was disorienting, and the ride did not follow the drama of the music. Ian added that where nothing happens in the music, nothing should happen in the ride. Ian has not seen this version yet.
- The flight tests pass over all 41:31, and on the test song, Xanadu and three made-up maps. The host test passes.
- The lights come on about a second of travel ahead and are gone before we reach them.
- The view turns by 11 degrees a second in the middle, against 34 in the fourth version, and is tipped by more than 60 degrees for 4.7% of the time, against 23.2%. There are 46 rolls and loops, against 162.
- The ride follows how full the song is (`canvases/space_time/drama.gd`): 727 units a second and 701 high in the calm parts, 1,235 and 165 in the middle ones, 1,672 and 166 in the full ones.
- Of 41 kick-ins in the mix, we land on 31. The first, at 0:23, is met still falling; of the others missed, most lie inside a planet's stretch or in the long flight after Jupiter. Of 44 falls, 28 throw us. Of 140 landings, 137 are on a measure; of 40 in Xanadu, 38.
- We come back to a well 16 times, against about 40 in the fourth version. Returns that would force the speed away from the music are dropped (`let_go` in `flight.gd`). This is less of the swimming pool Ian asked for.
- Of 95 drum hits measured in the mix, 90 change the picture, by 1.2 to 1.9% of it in the middle. Not seen: 0:40.8, 11:56.4, 13:10.9, 13:50.1 and 38:56.0.
- The floor is half see-through (Ian, 2026-12-24): stars and worlds show through it, the squares of light stay whole. `solid` in `sheet.gdshader` sets it. Rings, air and comet tails still end where they pass behind the floor.
- Flashing is up. The whole mix, counted before the floor changed, has 163 of 149,452 frames where more than a quarter of the picture changes brightness, against 75 in the fourth version. The nearest squares were then faded sooner. With that and the new floor, four of the worst stretches (0:20 to 2:25, 5:10 to 7:30, 25:10 to 25:50 and 29:10 to 30:20) have 37 of 22,500, the worst 47% at 25:23.7, where a comet comes past. The whole mix has not been counted again.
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
| Beastie Boys mix, 41:31, in 20 s | 6.94 ms | 7.89 ms | 8.89 ms | 6.47 ms | 0.94 ms |
| Xanadu, in 20 s | 6.94 ms | 8.33 ms | 8.59 ms | 6.44 ms | 0.43 ms |

These are of the fifth version. The fourth took 7.58 ms in the middle for both. Before the last change, two of three Xanadu runs had one frame of 38 and 48 ms; the last run had none. The cause is not known. A frame has 16.67 ms at 60 Hz. The card slows as it warms, so compare versions turn about, in the same minutes.

Getting the mix ready takes 7 s for the flight alone and up to 12 s with every test running at once, and Xanadu about 3 s: the flight is worked out as a whole before the song begins. The player should do this while something else is shown.

## Kept

- `installer/app.ps1`: the AppId and AppUserModelID, which must never change.
- `third_party/README.md`: which libmpv build is in the ignored `third_party/libmpv`.

## On this computer

Version 0.6.0 is installed over 0.5.0, with its settings and history kept. The videos and pictures of the first version are still in this folder, ignored by Git. `BPM-backup` holds the original chapter data of the music library from before tempo tags were written. Do not delete it.
