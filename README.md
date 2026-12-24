# MKA Desktop

A Windows music player whose picture is driven by timed lyrics and cue data stored in the music file.

Version 0.6.0 plays an album and shows Space-time, a ride through the solar system that follows the song. See [the vision](docs/vision.md) and [the canvases](canvases/README.md).

The cue data is a file attached to the MKA, or lies beside it as `ALBUM.cues.json`. Its form is a draft. A file without cues plays without a picture.

Build, test and package inside `D:\titania\toolchain\Enter-Toolchain.ps1`:

```powershell
cmake --preset windows-msvc-release
cmake --build --preset windows-msvc-release
ctest --preset windows-msvc-release
.\installer\build.ps1
```

The build needs Godot 4.8 and its Windows export template.

The first version, 0.5.0, is complete in commit `ba4fff2`.
