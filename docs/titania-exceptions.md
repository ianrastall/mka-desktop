# Titania exceptions

- Audio decoding and device output use an app-local LGPL libmpv DLL loaded by the C17 core. Carried over from the first version.
- Godot 4.8 draws the canvases, written in GDScript and shaders. The shell, view models and core stay C++, Qt and C17. The canvases are a separate program that draws in a child window of the player and is told the time over its input, which departs from `stack.md` §1 (one process, no message passing) for the picture alone. Tested on 2026-12-24 in `experiments/godot-window`: 60 frames a second without a miss, the picture within 10 ms of the song on the screen, and a canvas that crashes leaves the player running. It adds about 28 MB to the installer. The player does this since 0.6.0 in `services/src/canvas.cpp`.

## Oberon

C17 owns the engine, CLI and ABI 1. The x64 MASM scanner uses baseline SSE2. C++23 and Qt 6 provide the shell through Titania UI. Installer identities, the user data folder, the SQLite v1 schema and protobuf field numbers remain stable. The pinned libmpv DLL loads beside the executable. There is no runtime engine selection.
