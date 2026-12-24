# Third-party binaries

Nothing in this folder except this file is committed.

## libmpv

`third_party/libmpv/libmpv-2.dll` comes from the official mpv GitHub release
assets, LGPL variant. The tagged v0.41.0 release carries no libmpv package;
only the rolling `git-release` does, so the exact asset must be recorded here
each time it is replaced.

| Field | Value |
| --- | --- |
| Asset | `libmpv-v0.41.0-dev-gc3ac7f395-38326895870-x86_64-w64-mingw32-lgpl.zip` |
| Source | https://github.com/mpv-player/mpv/releases/tag/git-release, downloaded 2026-10-13 |
| Commit | `c3ac7f395` (client API 2.5, FFmpeg `git-2026-10-12-0eeb79f`) |
| License | LGPL (`LICENSE.LGPL` in the zip) |
| SHA-256 | `9ffbed7a8aa013da07a925dfbb046116683796af76a9b635e4e7b3328d44f9d5` |
| Size | zip 56,765,949 bytes; `libmpv-2.dll` 127,147,520 bytes |
| `dumpbin /dependents` | Windows system DLLs and UCRT API sets only; no MinGW or third-party runtime DLLs |

The zip also contains `libmpv.dll.a` (MinGW import library, unused: we load
the DLL through a function table), the `include/mpv` headers, and two
libbluray `.jar` files that are not shipped.

## planets

`third_party/planets` holds seven pictures from Solar System Scope, https://www.solarsystemscope.com/textures/, downloaded
2026-12-24 from `/textures/download/` under the names below. License: CC BY 4.0, with credit to Solar System Scope
(INOVE). They are based on NASA data. `canvases/tools/make_surfaces.py` makes smaller
copies from them for the canvas, in `canvases/space_time/surfaces`.

| File | Size | SHA-256 |
| --- | ---: | --- |
| `8k_earth_clouds.jpg` | 11,619,184 bytes | `c792eca228989d36ebb45d3ea6ff1198be5e21a25d70d2fbcb2124ffd14ba7f5` |
| `8k_earth_daymap.jpg` | 4,565,076 bytes | `88ab060b6e7d241cfc590c69f528fab2b3247b738d40124cb590999a6fe44abc` |
| `8k_jupiter.jpg` | 3,080,980 bytes | `0bd844bf20822c4e3e80882b077859833c0dac44c7e4e1e0cd63d1b1b6d43085` |
| `8k_mars.jpg` | 8,396,951 bytes | `4cc52149924abc6ae507d63032f994e1d42a55cb82c09e002d1a567ff66c23ee` |
| `8k_moon.jpg` | 15,030,356 bytes | `d1875bcec83588ca25e4802e576f6bb9f88b39e1e403cb41ff55867419c54796` |
| `8k_saturn.jpg` | 1,098,204 bytes | `0d39a4a490c87c3edabe00a3881a29bb3418364178c79c534fe0986e97e09853` |
| `8k_saturn_ring_alpha.png` | 64,790 bytes | `f1f826933c9ff87d64ecf0518d6256b8ed990b003722794f67e96e3d2b876ae4` |

## stars

`third_party/stars` holds two files downloaded 2026-12-24. `canvases/tools/make_sky.gd` makes `canvases/space_time/sky` from them.

| File | Source | Size | SHA-256 |
| --- | --- | ---: | --- |
| `bsc5.dat.gz` | Yale Bright Star Catalogue, 5th edition, http://tdc-www.harvard.edu/catalogs/bsc5.html | 590,228 bytes | `0471ced07fc241e625613baa689b2fa5f4b59fd733f731003e57d2d436036cdb` |
| `milkyway_2020_4k.exr` | Deep Star Maps 2020, NASA/Goddard Space Flight Center Scientific Visualization Studio, https://svs.gsfc.nasa.gov/4851 | 36,436,668 bytes | `2eb802d6e68d170b410f766c7fec07f7518619f6b6708fdc81e9302d93e74fdb` |
