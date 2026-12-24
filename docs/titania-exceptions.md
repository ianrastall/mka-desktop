# Titania exceptions

- Audio decoding and device output use an app-local LGPL libmpv DLL loaded by the Rust core. Carried over from the first version.
- Godot 4.8 draws the canvases, written in GDScript and shaders. The shell, view models and core stay C++, Qt and Rust. The canvases are a separate program that draws in a child window of the player and is told the time over its input, which departs from `stack.md` §1 (one process, no message passing) for the picture alone. Tested on 2026-12-24 in `experiments/godot-window`: 60 frames a second without a miss, the picture within 10 ms of the song on the screen, and a canvas that crashes leaves the player running. It adds about 28 MB to the installer. The player does this since 0.6.0 in `services/src/canvas.cpp`.
