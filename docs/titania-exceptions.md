# Titania exceptions

- Audio decoding and device output use an app-local LGPL libmpv DLL loaded by the Rust core. Carried over from the first version.
- **Proposed, not yet relied on:** Godot draws the canvases. The shell, view models and core stay C++, Qt and Rust. How Godot is embedded, and what it costs, must be tested and recorded here before anything is built on it.
