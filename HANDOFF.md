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
- This is the fourth version of the ride, made on 2026-12-24 after Ian turned down three. Ian asked for a spaceship on a joyride: far larger, at massive speed, thrown by gravity, with acrobatics and no skate tricks, the whole system used like an empty pool, real rendering, and squares of light that come towards us with the music. Ian has not seen it yet. `docs/solar-system.md` has the request, `canvases/README.md` what was made.
- The flight tests pass over all 41:31, and on the test song, Xanadu and three made-up maps. The host test passes.
- Speeds in the mix run from about 600 to 3,050 units a second. We are up to 8,200 units over the sheet, with eyes 14 units high when on it.
- Of 136 landings in the mix, 134 are on a measure; of 36 in Xanadu, 29.
- Of 95 drum hits measured in the mix, 91 change the picture. All 63 on the sheet do, by 3.5% of it in the middle; of 32 in the air, 4 do not show, probably because the view is turned away then.
- In the whole mix, outside big moments and turns in the air, 75 of 149,452 frames change the brightness of more than a quarter of the picture; 70 of them are between 13:05 and 16:38, nearly all while the rings of Saturn sweep past, up to 47%. Squares under us were the cause of about 1,900 before they were faded there.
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
| Beastie Boys mix, 41:31, in 20 s | 7.58 ms | 8.63 ms | 9.86 ms | 6.96 ms | 1.00 ms |
| Xanadu, in 20 s | 7.58 ms | 9.09 ms | 10.79 ms | 7.14 ms | 0.47 ms |

These are of the fourth version, with real surfaces on every world. The third took 9.26 and 9.68 ms, with 15.49 and 16.26 ms at the longest. A frame has 16.67 ms at 60 Hz. The card slows as it warms, so compare versions turn about, in the same minutes.

Getting the mix ready takes 9 to 10 s on this computer, against 3 to 4 s before, and Xanadu about 3 s: the flight is worked out as a whole before the song begins. The player should do this while something else is shown.

## Kept

- `installer/app.ps1`: the AppId and AppUserModelID, which must never change.
- `third_party/README.md`: which libmpv build is in the ignored `third_party/libmpv`.

## On this computer

Version 0.6.0 is installed over 0.5.0, with its settings and history kept. The videos and pictures of the first version are still in this folder, ignored by Git. `BPM-backup` holds the original chapter data of the music library from before tempo tags were written. Do not delete it.
