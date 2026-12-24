# Titania exceptions

- The exported client ABI is the original ABI 1. Its protobuf messages and result handles are retained for programs that already use them. The C caller and the original round-trip tests cover that contract. The Qt view model uses the statically linked internal C header with borrowed views and typed values.
- Audio decoding and device output use an app-local LGPL libmpv DLL loaded by the Rust core. The console harness is the headless interface for playback diagnosis, corpus tests and timing.
