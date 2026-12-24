# MKA Desktop, second version

2026-12-23: the first version's code was cleared for a fresh start. [The vision](docs/vision.md) says what the second version is, the rules it follows and what is still open. The player itself is not started. The first canvas is. The program that makes the cue data is `D:\titania\mka-studio`.

## Canvases

Space-time runs in Godot 4.8, in `canvases/`, whose `README.md` says how to run and test it. It plays a whole made-up song of 160 s. `Space-time.mp4` in this folder is that song filmed, and Git ignores it.

- It has not met a real song. That needs a map made by MKA Studio.
- It runs in a window of its own. Showing it inside the player is not tested (open question 1 in the vision).
- Of 101 notes measured, 97 change the picture. The other four are guitar notes, at least two of them during a spin, when the view is turned away.
- Outside big moments and tricks, 0.15% of frames change the brightness of more than a quarter of the picture at once. The most is 31%, at 140.6 s.
- The loud parts are no brighter on average than the verses. They differ by speed, color and the size of the notes. Ian's rule is that a song bursts into light, so this may need more.

### Performance

GeForce GTX 1660 Ti, the Godot 4.8 editor program, the whole test song run through in 15 s without waiting for the screen, 2026-12-24:

| Size | Frame, middle | 99% under | Graphics | Script |
| --- | --- | --- | --- | --- |
| 1920 × 1080 | 2.96 ms | 3.33 ms | 2.49 ms | 0.27 ms |
| 3840 × 2119 | 8.42 ms | 9.52 ms | 7.80 ms | 0.28 ms |

## Kept

- `installer/app.ps1`: the AppId and AppUserModelID, which must never change.
- `third_party/README.md`: which libmpv build is in the ignored `third_party/libmpv`.

## Worth reading in commit `ba4fff2`

Working, tested code that may be brought back into the Rust core: `core/domain/src/matroska.rs` (MKA reading), `player.rs` and `mpv.rs` (gapless playback), `store.rs` (resume). The release numbers and tests of the first version are in its `HANDOFF.md`.

## On this computer

Version 0.5.0 is still installed, and its installer, videos and pictures are still in this folder, ignored by Git. `BPM-backup` holds the original chapter data of the music library from before tempo tags were written. Do not delete it.
