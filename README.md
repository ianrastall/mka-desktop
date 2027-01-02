# Sophia

A Windows music player whose picture is driven by cue data stored in the music file. Earlier versions were called MKA Desktop (through 0.8.1) and Strophe (0.9.0). Sophia opens only `.sofi` albums.

A playable Sophia album (`.sofi`) contains one stereo 24-bit 96 kHz FLAC stream in Matroska, matching chapters and an embedded `studio.sofi` project. Optional cover art must be a 1000 by 1000 PNG. Use Sophia Studio to edit a project or add audio. It holds the music, chapters, timed lyrics and cues for the picture. Each song can select one of two pictures.

- **Space-time**, a ride through the solar system. The planets, moons, rings, stars and distances are the true ones. The bass runs along the ground as a line of fire, drums and high notes light squares, and each lights up ahead of you at the moment it sounds.
- **Tube City**, a ride through a tube 1,600 meters across that the music lights in sections. Each measure is a round chamber with its notes inside, the drums are built into the tube, and the speed follows the song.

See [the canvases](canvases/README.md) and [the vision](docs/vision.md).

A file without cues plays without a picture. Sophia Studio can produce cues. The scripts in `mix/` made them for the mixes this was built with. [The Sophia file](docs/sophia-file.md) says what such a file holds, and `mix/pack_sophia.py` makes one.

## Install

Run `SophiaSetup.exe` from the [releases](https://github.com/ianrastall/sophia/releases) on 64-bit Windows 10 (1809 or later) or Windows 11. Setup installs for the current user without administrator rights and adds **Sophia** to Start. Setup preserves existing settings and saved positions. Only .sofi albums appear in Open recent. The picture needs a graphics card with Vulkan.

## Source layout

The C17 engine in `core/src` owns validation, playback and SQLite history. The x64 MASM text scanner has a portable C implementation selected by `-DSOPHIA_PORTABLE=ON`. The C17 CLI and Qt view models use the same engine. The separate `core_c` DLL implements ABI 1. The C++23 desktop shell is in `app`, presentation state in `viewmodels`, and canvas process management in `services`. See [compatibility notes](docs/titania-exceptions.md).

## Build

From PowerShell 7 inside the Titania toolchain (MSVC, Qt 6.12, CMake, Ninja, vcpkg), with Python 3.12 or newer and FFmpeg including ffprobe for tests.

```powershell
. D:\titania\toolchain\Enter-Toolchain.ps1
cmake --preset windows-msvc-release
cmake --build --preset windows-msvc-release
ctest --preset windows-msvc-release
.\installer\build.ps1
```

The build needs libmpv as [third_party/README.md](third_party/README.md) says, and Godot 4.8 with its Windows export template. In a fresh clone, set up Godot's imports first: see [canvases/README.md](canvases/README.md).

Sophia is licensed under the [MIT License](LICENSE). [Third-party parts](THIRD_PARTY.md) have their own licenses.
