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
- This is the sixth version of the ride, made on 2026-12-24. The fifth was the first that mesmerized Ian. What Ian asked for next: planets and not small bodies, wider and much faster, and a display with lyrics and deadpan announcements. Ian called it fantastic, and will supply the real lyrics.
- Planets are visited 44 times on the way to the Sun, against once each before. Of the dwarf planets only Pluto is left on the way in.
- Everything is three times as large and three times as fast (`SCALE` in `flight.gd`): 2,225 units a second in the calm parts, 3,733 in the middle ones, 5,055 in the full ones, 9,939 at most. As the display counts, that is up to 195 times the speed of light.
- The view is as steady as in the fifth version: it turns by 11 degrees a second in the middle, and is tipped by more than 60 degrees for 4.9% of the time. There are 46 rolls and loops.
- Of 41 kick-ins in the mix, we land on 32. Of 44 falls, 28 throw us. Of 140 landings, 137 are on a measure; of 40 in Xanadu, 38.
- The display (`canvases/hud.gd`) is in the stand and in the host. H switches it off. 102 announcements are in `mix/notices.py`; the lengths and counts in them were measured.
- The lyrics, 758 lines over all 14 songs, were heard by Whisper in the separated voices, on this computer. Some words are wrong. Ian supplies the real ones as plain text in `lyrics/`, and `mix/time_words.py` places them: done for Three MCs and One DJ and for Heart Attack Man. The other 12 still show what was heard.
- The flight tests pass over all 41:31, and on the test song, Xanadu and three made-up maps. The host test and the display test pass.
- At this speed we flew through a rock at 27:41, because rocks were kept clear of points on our way that lay too far apart. They are now kept clear of the line between them.
- Of 95 drum hits measured in the mix, 90 change the picture, by 1.2 to 1.6% of it in the middle. Not seen: 0:40.8, 11:56.4, 25:56.2, 35:24.5 and 38:09.0.
- The floor is half see-through: `solid` in `sheet.gdshader` sets it. Rings, air and comet tails still end where they pass behind the floor.
- Flashing: 91 of 149,452 frames changed more than a quarter of the picture, against 163 in the fifth version. The two worst (79%, at 25:18.6 and 28:46.7) came from passing through Saturn's rings; the rings now thin out sooner, and neither is left. Of the others counted again, these are: 13:05.8 (45%), 13:48.3 (43%), 40:03.4 (40%), 13:31, 25:51.8, 26:48.3, 13:13.6 and 5:16.4. The whole mix has not been counted again.
- The last pass, once Ian calls the video ready, is the authenticity check: `docs/solar-system.md`.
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
| Beastie Boys mix, 41:31, in 20 s | 6.94 ms | 8.33 ms | 10.20 ms | 6.48 ms | 1.03 ms |
| Xanadu, in 20 s | 6.94 ms | 7.92 ms | 12.82 ms | 6.44 ms | 0.44 ms |

These are of the sixth version, with the display on. The fifth took the same in the middle, and 8.89 and 8.59 ms at the longest. In the fifth, two of three Xanadu runs had one frame of 38 and 48 ms; the last run had none. The cause is not known. A frame has 16.67 ms at 60 Hz. The card slows as it warms, so compare versions turn about, in the same minutes.

Getting the mix ready takes 7 s for the flight alone and up to 12 s with every test running at once, and Xanadu about 3 s: the flight is worked out as a whole before the song begins. The player should do this while something else is shown.

## Kept

- `installer/app.ps1`: the AppId and AppUserModelID, which must never change.
- `third_party/README.md`: which libmpv build is in the ignored `third_party/libmpv`.

## On this computer

Version 0.6.0 is installed over 0.5.0, with its settings and history kept. The videos and pictures of the first version are still in this folder, ignored by Git. `BPM-backup` holds the original chapter data of the music library from before tempo tags were written. Do not delete it.
