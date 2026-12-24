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

On 2026-12-24 Ian asked for Space-time to be the solar system itself. That is built: `canvases/README.md` says what is true in it and what is not. Ian has not seen it yet. The two films in this folder show the ride from before that.

The journey through the Beastie Boys mix is built, from Eris to the Sun and out again: `docs/solar-system.md`. `Beastie-Boys-Mix.wav` in this folder is the new mix, `Solar-system.jpg` a sheet of pictures along the way; Git ignores both. To watch it, with the song folder made as `mix/README.md` says:

```powershell
& "$env:LOCALAPPDATA\Programs\Godot-4.8-TubeCity\Godot_v4.8-stable_win64.exe" --path D:\titania\mka-desktop\canvases -- --song=D:/titania/mka-desktop/build/beasties/song
```

- The installed player does not have it yet.
- The ride tests pass over all 41:31, and on the test song, Xanadu and the made-up maps.
- Ian watched the first journey on 2026-12-24 and found no interesting energy in it, and none at all in the second, which whipped round small wells and only spun. Ian then set three steps: a scale larger by a degree of magnitude with slower movements, varied real-looking maneuvers, and panels and small bits that light up to different cues. That is this version; Ian has not seen it yet. `docs/solar-system.md` says what it does.
- Notes are comets, and in a trick they fly through what we face at that moment. Of 63 measured in the mix, 12 change less than 0.1% of the picture; in the test song 15 of 84.
- In the whole mix, outside big moments and tricks, 60 of 149,452 frames change the brightness of more than a quarter of the picture, against 288 in the version before. The strongest, 38% at 6:15, is a line of the sheet passing close under us; nothing flashes. The view never turns faster than 170 degrees a second, but for the one greatest trick at 27:33, which reaches 227.

Space-time runs in Godot 4.8, in `canvases/`, whose `README.md` says how to run and test it. It plays a whole made-up song of 160 s. `Space-time.mp4` in this folder is that song filmed, and Git ignores it.

- It also rides the whole of Xanadu (10:40), from the events recorded for the second Rush film. `canvases/tools/map_from_film.py` makes that song folder in `build/xanadu`; the sound and the map stay out of Git. `Space-time Xanadu.mp4` in this folder is the ride filmed. Maps made by MKA Studio are still to come.
- The Xanadu map holds 2,308 notes, 1,512 drum hits and 45 big moments, and 94% of the 708 clear events that a separate listener found from 1:52 on.
- It also runs inside a Qt window, tested in `experiments/godot-window`: 60 frames a second, within 10 ms of the song on the screen. That folder's `README.md` has the numbers, how it works and what the player must still take care of.
- Ian said yes to the Xanadu ride on 2026-12-24, and then asked for the view to turn in every trick. Seven of its 28 had turned only the board; the view now goes head over heels in them: at 1:26, 2:30, 3:36, 5:07, 6:40, 7:16 and 8:44. `Space-time Xanadu.mp4` shows this; `Space-time.mp4`, the test song, was filmed before it.
- Of 93 Xanadu notes measured in the solar system, without the ramps, 90 change the picture, against 87 of the same 93 before it. Most of the rest fall in a trick, when the view is turned away.
- In Xanadu, outside big moments and tricks, 0.1% of frames change the brightness of more than a quarter of the picture. The three strongest were looked at: they are notes landing and lines passing, not flashes.
- In Xanadu the solo and the choruses are the brightest parts and the opening the darkest. The quiet parts in the wells are still about as light as the verses.

### Performance

GeForce GTX 1660 Ti, 3840 x 2160, the Godot 4.8 editor program, a whole song run through without waiting for the screen, 2026-12-24, with the solar system:

| Song | Frame, middle | 99% under | Longest | Graphics | Script |
| --- | --- | --- | --- | --- | --- |
| Beastie Boys mix, 41:31, in 20 s | 9.26 ms | 12.01 ms | 15.49 ms | 8.87 ms | 0.78 ms |
| Xanadu, in 20 s | 9.68 ms | 13.70 ms | 16.26 ms | 9.25 ms | 0.64 ms |

These are with the large wells and the lit panels. The version before took 7.41 ms in both, with 10.06 and 10.50 ms at the longest, so the light on the sheet costs about 2 ms. No frame missed the 16.67 ms of 60 Hz, but the longest in Xanadu came near. The card slows as it warms, so compare versions turn about, in the same minutes: measured so, the version with the Sun's well took 9.09 and 9.26 ms in Xanadu, against 10.42 and 10.61 ms for the one before it. The gain is from drawing the Sun's spots only where the Sun is. A frame has 16.67 ms at 60 Hz.

Getting the whole mix ready takes 3 to 4 s, Xanadu about 0.5 s without a window.

## Kept

- `installer/app.ps1`: the AppId and AppUserModelID, which must never change.
- `third_party/README.md`: which libmpv build is in the ignored `third_party/libmpv`.

## On this computer

Version 0.6.0 is installed over 0.5.0, with its settings and history kept. The videos and pictures of the first version are still in this folder, ignored by Git. `BPM-backup` holds the original chapter data of the music library from before tempo tags were written. Do not delete it.
