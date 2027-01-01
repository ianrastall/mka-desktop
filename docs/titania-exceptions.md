# Titania exceptions

- Audio decoding and device output use an app-local LGPL libmpv DLL loaded by the Rust core. Carried over from the first version.
- Godot 4.8 draws the canvases, written in GDScript and shaders. The shell, view models and core stay C++, Qt and Rust. The canvases are a separate program that draws in a child window of the player and is told the time over its input, which departs from `stack.md` ยง1 (one process, no message passing) for the picture alone. Tested on 2026-12-24 in `experiments/godot-window`: 60 frames a second without a miss, the picture within 10 ms of the song on the screen, and a canvas that crashes leaves the player running. It adds about 28 MB to the installer. The player does this since 0.6.0 in `services/src/canvas.cpp`.

## Oberon import, 0.10.0

Sophia retains the tested Rust playback engine, CLI, ABI 1 and in-process C interface from Strophe. The C++23 Qt shell continues to use Titania UI and its installer tools. This is an inherited implementation under Oberon ง7. A C17 rewrite of the engine would need parity tests for playback, cue parsing, file compatibility and recovery of saved positions. The ABI test is a C17 caller.

The C++ namespaces are `sophia`, `sophia::ui`, `sophia::native` and `sophia::services`. Rust uses sophia_core and sophia_native. The external DLL, protobuf package and C header are unchanged. The existing Windows IDs, session lock and playback store remain shared with Strophe and MKA Desktop for in-place upgrades.

MSVC compiles the C and C++ code with /sdl, /guard:cf and /guard:ehcont. The Qt ADS 4.5 target alone suppresses C4995 for Q_ENUMS in its header. The MSVC links use /guard:cf and /CETCOMPAT. Linking /guard:ehcont also works for the docking DLL, C caller and fake canvas. The Rust standard library and prebuilt Catch2 lack the exception continuation metadata required by the linker (LNK2047). Recheck the Sophia executable and Catch2 tests when those dependencies change. Cargo retains its own control-flow guard setting.
