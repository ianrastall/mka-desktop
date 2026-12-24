# MKA Desktop, second version

2026-12-23: the first version's code was cleared for a fresh start. [The vision](docs/vision.md) says what the second version is, the rules it follows and what is still open. The player itself is not started: it comes next. The first canvas is built, and drawing it inside a Qt window is tested. The program that makes the cue data is `D:\titania\mka-studio`.

## Canvases

Space-time runs in Godot 4.8, in `canvases/`, whose `README.md` says how to run and test it. It plays a whole made-up song of 160 s. `Space-time.mp4` in this folder is that song filmed, and Git ignores it.

- It also rides the whole of Xanadu (10:40), from the events recorded for the second Rush film. `canvases/tools/map_from_film.py` makes that song folder in `build/xanadu`; the sound and the map stay out of Git. `Space-time Xanadu.mp4` in this folder is the ride filmed. Maps made by MKA Studio are still to come.
- The Xanadu map holds 2,308 notes, 1,512 drum hits and 45 big moments, and 94% of the 708 clear events that a separate listener found from 1:52 on.
- It also runs inside a Qt window, tested in `experiments/godot-window`: 60 frames a second, within 10 ms of the song on the screen. That folder's `README.md` has the numbers, how it works and what the player must still take care of.
- Ian said yes to the Xanadu ride on 2026-12-24, and then asked for the view to turn in every trick. Seven of its 28 had turned only the board; the view now goes head over heels in them: at 1:26, 2:30, 3:36, 5:07, 6:40, 7:16 and 8:44. `Space-time Xanadu.mp4` shows this; `Space-time.mp4`, the test song, was filmed before it.
- Of 330 Xanadu notes measured, 314 change the picture. Most of the rest fall in a trick, when the view is turned away.
- In Xanadu, outside big moments and tricks, 0.4% of frames change the brightness of more than a quarter of the picture. The three strongest were looked at: they are notes landing and lines passing, not flashes.
- In Xanadu the solo and the choruses are the brightest parts and the opening the darkest. The quiet parts in the wells are still about as light as the verses.

### Performance

GeForce GTX 1660 Ti, the Godot 4.8 editor program, the whole test song run through in 15 s without waiting for the screen, 2026-12-24:

| Size | Frame, middle | 99% under | Graphics | Script |
| --- | --- | --- | --- | --- |
| 1920 × 1080 | 2.96 ms | 3.33 ms | 2.49 ms | 0.27 ms |
| 3840 × 2119 | 8.42 ms | 9.52 ms | 7.80 ms | 0.28 ms |

Xanadu run through in 20 s, same day:

| Size | Frame, middle | 99% under | Longest | Script |
| --- | --- | --- | --- | --- |
| 1920 × 1080 | 3.03 ms | 3.70 ms | 4.25 ms | 0.40 ms |
| 3840 × 2119 | 8.80 ms | 10.40 ms | 11.78 ms | 0.38 ms |

Getting Xanadu ready takes about 1.3 s.

## Kept

- `installer/app.ps1`: the AppId and AppUserModelID, which must never change.
- `third_party/README.md`: which libmpv build is in the ignored `third_party/libmpv`.

## Worth reading in commit `ba4fff2`

Working, tested code that may be brought back into the Rust core: `core/domain/src/matroska.rs` (MKA reading), `player.rs` and `mpv.rs` (gapless playback), `store.rs` (resume). The release numbers and tests of the first version are in its `HANDOFF.md`.

## On this computer

Version 0.5.0 is still installed, and its installer, videos and pictures are still in this folder, ignored by Git. `BPM-backup` holds the original chapter data of the music library from before tempo tags were written. Do not delete it.
