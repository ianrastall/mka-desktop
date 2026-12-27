# MKA Desktop

A Windows music player whose picture is driven by cue data stored in the music file.

It plays Matroska audio albums (`.mka`) with their chapters, lyrics and notes, and shows a picture that follows the song. There are two, and a song says which it wants:

- **Space-time**, a ride through the solar system. The planets, moons, rings, stars and distances are the true ones. The bass runs along the ground as a line of fire, drums and high notes light squares, and each lights up ahead of you at the moment it sounds.
- **Tube City**, a ride through a tube 1,600 meters across that the music lights in sections. Each measure is a round chamber with its notes inside, the drums are built into the tube, and the speed follows the song.

See [the canvases](canvases/README.md) and [the vision](docs/vision.md).

A file without cues plays without a picture. No tool makes cues for any song yet; the scripts in `mix/` made them for the mixes this was built with. Cues are a file attached to the MKA, or lie beside it as `ALBUM.cues.json`. Their form is a draft: [the cue file](docs/cue-file.md).

## Install

Run `MKADesktopSetup.exe` from the [releases](https://github.com/ianrastall/mka-desktop/releases) on 64-bit Windows 10 (1809 or later) or Windows 11. Setup installs for the current user without administrator rights and adds **MKA Desktop** to Start. The picture needs a graphics card with Vulkan.

## Build

Inside the Titania toolchain (MSVC, Qt 6.12, CMake, Ninja, vcpkg), with Rust from rustup:

```powershell
cmake --preset windows-msvc-release
cmake --build --preset windows-msvc-release
ctest --preset windows-msvc-release
.\installer\build.ps1
```

The build needs libmpv as [third_party/README.md](third_party/README.md) says, and Godot 4.8 with its Windows export template. In a fresh clone, set up Godot's imports first: see [canvases/README.md](canvases/README.md).

MKA Desktop is licensed under the [MIT License](LICENSE). [Third-party parts](THIRD_PARTY.md) have their own licenses.
