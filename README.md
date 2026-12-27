# Strophe

A Windows music player whose picture is driven by cue data stored in the music file. Until version 0.8.1 it was called MKA Desktop, and this repository keeps that name.

It plays Strophe files (`.strophe`), which hold the music, its timed lyrics and its cues, and other Matroska audio albums (`.mka`) with their chapters, lyrics and notes, and shows a picture that follows the song. There are two, and a song says which it wants:

- **Space-time**, a ride through the solar system. The planets, moons, rings, stars and distances are the true ones. The bass runs along the ground as a line of fire, drums and high notes light squares, and each lights up ahead of you at the moment it sounds.
- **Tube City**, a ride through a tube 1,600 meters across that the music lights in sections. Each measure is a round chamber with its notes inside, the drums are built into the tube, and the speed follows the song.

See [the canvases](canvases/README.md) and [the vision](docs/vision.md).

A file without cues plays without a picture. No tool makes cues for any song yet; the scripts in `mix/` made them for the mixes this was built with. [The Strophe file](docs/strophe-file.md) says what such a file holds, and `mix/pack_strophe.py` makes one.

## Install

Run `StropheSetup.exe` from the [releases](https://github.com/ianrastall/mka-desktop/releases) on 64-bit Windows 10 (1809 or later) or Windows 11. Setup installs for the current user without administrator rights and adds **Strophe** to Start. Over an older version of MKA Desktop it is an update and keeps your settings and places. The picture needs a graphics card with Vulkan.

## Build

Inside the Titania toolchain (MSVC, Qt 6.12, CMake, Ninja, vcpkg), with Rust from rustup:

```powershell
cmake --preset windows-msvc-release
cmake --build --preset windows-msvc-release
ctest --preset windows-msvc-release
.\installer\build.ps1
```

The build needs libmpv as [third_party/README.md](third_party/README.md) says, and Godot 4.8 with its Windows export template. In a fresh clone, set up Godot's imports first: see [canvases/README.md](canvases/README.md).

Strophe is licensed under the [MIT License](LICENSE). [Third-party parts](THIRD_PARTY.md) have their own licenses.
