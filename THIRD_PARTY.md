# Third-party dependencies

| Dependency | Version and license |
| --- | --- |
| Qt | 6.12.x, LGPL-3.0 |
| Qt Advanced Docking System | 4.5.0, LGPL-2.1 |
| titania-ui | v0.7.1, Unlicense |
| libmpv with FFmpeg | Pinned LGPL build `c3ac7f395`. See [binary provenance](third_party/README.md). |
| Godot Engine | 4.8, MIT. Draws the canvases as a separate program. Its licence and those of its parts are in [GODOT_LICENSES.txt](third_party/godot/GODOT_LICENSES.txt). |
| Solar System Scope (INOVE) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), https://www.solarsystemscope.com/textures/. The Sun, Mercury, Venus, the Earth by day and by night, its clouds, the Moon, Mars, Jupiter, Saturn and its rings, Uranus and Neptune in `canvases/space_time/surfaces`. Changed: made smaller, colors adjusted, and the ring colors recalculated. |
| NASA 3D Resources | Free and without copyright, https://github.com/nasa/NASA-3D-Resources. Phobos, Deimos and the moons of Jupiter, Saturn, Uranus, Neptune and Pluto in `canvases/space_time/surfaces`, with color added and ground that was never photographed filled in. |
| Pluto and Ceres | NASA/JHUAPL/SwRI (PIA11707) and NASA/JPL-Caltech/UCLA/MPS/DLR/IDA (PIA20354). The maps in `canvases/space_time/surfaces`, adjusted in the same way. |
| NASA Deep Star Maps 2020 | NASA/Goddard Space Flight Center Scientific Visualization Studio, by Ernie Wright, with data from Gaia (ESA/Gaia/DPAC). The Milky Way in `canvases/space_time/sky`, made to fit a screen. |
| Yale Bright Star Catalogue | 5th edition, Hoffleit and Warren 1991. Published measurements of 9,096 stars, in `canvases/space_time/sky/stars.res`. |
| JPL Solar System Dynamics | Published measurements of the planets and moons, in `canvases/space_time/solar.gd` and `journey.gd`, and the flight of Voyager 2 from Horizons, in `canvases/voyager`. |
| Microsoft Visual C++ redistributable | App-local x64 CRT from the Titania toolchain |
| vcpkg | MIT. Build-time package resolution. |
| Catch2 | 3.16.0, BSL-1.0. Test-only. |

Setup ships Qt and libmpv as separate DLLs with their license notices. Qt sources are available from the [Qt release archive](https://download.qt.io/archive/qt/6.12/). Qt Advanced Docking System sources are available from its [release tag](https://github.com/githubuser0xFFFF/Qt-Advanced-Docking-System/tree/4.5.0).

## Rust crates

Cargo.lock pins the crate versions. License expressions are from the corresponding crate manifests.

| SPDX expression | Crates |
| --- | --- |
| (MIT OR Apache-2.0) AND Unicode-3.0 | unicode-ident |
| Apache-2.0 | miette, miette-derive, prost, prost-build, prost-derive, prost-types |
| Apache-2.0 / MIT | fnv |
| Apache-2.0 OR MIT | equivalent, fastrand, indexmap |
| Apache-2.0 WITH LLVM-exception OR Apache-2.0 OR MIT | linux-raw-sys, rustix |
| ISC | libloading |
| MIT | bytes, libsqlite3-sys, rsqlite-vfs, rusqlite, sqlite-wasm-rs, zmij |
| MIT OR Apache-2.0 | anyhow, bitflags, bumpalo, cc, cfg-if, either, errno, find-msvc-tools, fixedbitset, getrandom, hashbrown, hashlink, heck, itertools, itoa, js-sys, libc, log, logos, logos-codegen, logos-derive, multimap, once_cell, petgraph, pkg-config, prettyplease, proc-macro2, prost-reflect, protox, protox-parse, quote, regex, regex-automata, regex-syntax, rustversion, serde, serde_core, serde_derive, serde_json, shlex, smallvec, syn, tempfile, thiserror, thiserror-impl, unicode-width, wasm-bindgen, wasm-bindgen-macro, wasm-bindgen-macro-support, wasm-bindgen-shared, windows-link, windows-sys |
| MIT OR Apache-2.0 OR LGPL-2.1-or-later | r-efi |
| MIT/Apache-2.0 | fallible-iterator, fallible-streaming-iterator, vcpkg |
| Unlicense OR MIT | aho-corasick, memchr |
| Zlib | foldhash |
