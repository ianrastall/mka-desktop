# Sophia

The app was MKA Desktop through 0.8.1 and Strophe in 0.9.0. Sophia opens and packs only `.sofi` albums. The underlying container is Matroska. Keep the AppId, AppUserModelID, ABI 1 and data folder stable. Read D:\oberon\STANDARDS.md and docs/titania-exceptions.md for the inherited implementation.

- Read `docs/vision.md` first. It holds the decisions, the rules for the picture and the open questions of the second version.
- Follow `D:\titania\AGENTS.md`, `D:\titania\design-specs\stack.md` and `D:\titania\design-specs\style.md`. Record any exception in `docs/titania-exceptions.md`.
- Use C17 for core, core_c and cli, measured x64 MASM with a portable C twin, and C++23 for the Qt 6 shell. Keep Qt out of `core`, `core_c`, `cli` and the core tests. View models link Qt Core and Gui only. Widgets consume view models. Services own the child processes and downloads the user starts or sees; a core may run a helper program it ships with (`stack.md` §1).
- Keep `core_c/include/mka_player_c.h` compatible with existing C clients of ABI 1. The GUI uses `core/include/mkaplayer/core.h` with typed values and borrowed views.
- `canvases/` is a Godot 4.8 project. A canvas draws only, and what it shows depends on the song's map and the time alone. See `canvases/README.md`.
- Measure Release performance for heavy paths and record it in `HANDOFF.md`.
- Build, test and package inside `D:\titania\toolchain\Enter-Toolchain.ps1` with the shipped presets and `installer\build.ps1`. Generated output goes in `build/`; machine settings go in the ignored `CMakeUserPresets.json`.
- `installer\app.ps1` holds the AppId and AppUserModelID. Never change them.
