# MKA Desktop, second version

2026-12-23: the first version's code was cleared for a fresh start. [The vision](docs/vision.md) says what the second version is, the rules it follows and what is still open. There is nothing to build yet. The program that makes the cue data is `D:\titania\mka-studio`.

## Kept

- `installer/app.ps1`: the AppId and AppUserModelID, which must never change.
- `third_party/README.md`: which libmpv build is in the ignored `third_party/libmpv`.

## Worth reading in commit `ba4fff2`

Working, tested code that may be brought back into the Rust core: `core/domain/src/matroska.rs` (MKA reading), `player.rs` and `mpv.rs` (gapless playback), `store.rs` (resume). The release numbers and tests of the first version are in its `HANDOFF.md`.

## On this computer

Version 0.5.0 is still installed, and its installer, videos and pictures are still in this folder, ignored by Git. `BPM-backup` holds the original chapter data of the music library from before tempo tags were written. Do not delete it.
