# Titania exceptions

- Audio decoding and device output use an app-local LGPL libmpv DLL loaded by the Rust core. Carried over from the first version.
- **Proposed:** Godot draws the canvases. The first one, `canvases/space_time`, is written in GDScript and shaders and runs outside the player. The shell, view models and core stay C++, Qt and Rust. How Godot is embedded, and what it costs, must be tested and recorded here before anything is built on it.
