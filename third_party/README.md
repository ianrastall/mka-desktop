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
