# Third-party binaries

Godot notices are tracked. Supply the libmpv distribution locally.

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

`third_party/planets/maps` holds 28 more, downloaded 2026-12-24 (Mimas and Iapetus 2026-12-25) with Ian's leave:

- 20 moons from NASA 3D Resources, https://github.com/nasa/NASA-3D-Resources, folder `Images and Textures`. Its README says they are free and without copyright.
- Pluto and Ceres from https://assets.science.nasa.gov, with the credit named below.
- Six from Solar System Scope, CC BY 4.0, with credit as above.

`canvases/tools/make_maps.py` makes the canvas's copies from them. `canvases/README.md` says where ground is missing and was filled.

| File | Source | Size | SHA-256 |
| --- | --- | ---: | --- |
| `ariel.jpg` | NASA 3D Resources, Uranus - Ariel | 254,331 bytes | `fc0f8a59b5c29e44e4a3409e452f0427f5b53b8c9b41c89dc35d28babaae5cee` |
| `callisto.jpg` | NASA 3D Resources, Jupiter - Callisto | 783,405 bytes | `b9f4fa5db94debabd12814853fd132db3449889646a490b6f95a897b2c47b121` |
| `ceres.jpg` | NASA/JPL-Caltech/UCLA/MPS/DLR/IDA, `PIA20354.jpg` | 2,454,337 bytes | `220d5a9b56136e49cabdefdfbf42ad5d27abdd965f208a5f4de7d37da02ef84b` |
| `charon.jpg` | NASA 3D Resources, Pluto - Charon | 265,536 bytes | `c1fb3c19d448c82b9cc29c769d0875250cb2731cab0bb7c8d67243cd2272570b` |
| `deimos.jpg` | NASA 3D Resources, Mars - Deimos | 480,429 bytes | `204e89cc7dc128e9fa6ae5f14cc23dc7917a4a8ccab9feff1a9544d22b354dce` |
| `dione.jpg` | NASA 3D Resources, Saturn - Dione | 574,654 bytes | `c55d228900524557b6aff323f4b9391fc9816433e213a24ccf348c9b4291f89e` |
| `earth_night.jpg` | Solar System Scope, `8k_earth_nightmap.jpg` | 3,144,468 bytes | `9894e83a585a22c1c425e7ca4f987a9ba625bf08ecee45d3c9dcacae3c2ad5f7` |
| `enceladus.jpg` | NASA 3D Resources, Saturn - Enceladus | 472,211 bytes | `4e16d38b98b788468e4f005b56d04282ccfe2f086eebfb1c0e5d20d8fd65ebef` |
| `europa.jpg` | NASA 3D Resources, Jupiter - Europa | 610,862 bytes | `50d01ca5c01352d1c507bb17fefd1c46ba11260305656250062c6cdac89c8ebf` |
| `ganymede.jpg` | NASA 3D Resources, Jupiter - Ganymede | 710,923 bytes | `1aa9d5a6f20e72230c13ce3d78592fc056e22f1e1ee39ea7acfa7e08d09fe173` |
| `iapetus.jpg` | NASA 3D Resources, Saturn - Iapetus | 384,551 bytes | `9acb66830defdeffcf7938976c737d772600d9bc808e8cf45829690e8d1c7405` |
| `io.jpg` | NASA 3D Resources, Jupiter - Io | 702,001 bytes | `fdd79a58331864ec1f93035b3ebb92767b01715d2ce75d5b73cf8537b6af3382` |
| `mercury.jpg` | Solar System Scope, `8k_mercury.jpg` | 15,035,740 bytes | `5c8bd885ae3571c6ba2cd34b3446b9c6d767e314bf0ee8c1d5c147cadd388fc3` |
| `mimas.jpg` | NASA 3D Resources, Saturn - Mimas | 513,028 bytes | `0836f8f98719dc1cb1ccc58b23d5f3e50cc3ba01d1a7f0535b4f7d11695a378b` |
| `miranda.jpg` | NASA 3D Resources, Uranus - Miranda | 321,268 bytes | `844b2deb88b8dbc93142bf5b85036ce7dd45db131e6251b4e6a95e179ae44c81` |
| `neptune.jpg` | Solar System Scope, `2k_neptune.jpg` | 241,580 bytes | `cb42ea82709741d28b0af44d8b283cbc6dbd0c521a7f0e1e1e010ade00977df6` |
| `oberon.jpg` | NASA 3D Resources, Uranus - Oberon | 51,214 bytes | `ed29842e1b1fb96ee9626a62d4ee7bbf53756997ef33b1edda2dbead43383460` |
| `phobos.jpg` | NASA 3D Resources, Mars - Phobos | 601,584 bytes | `8ec807b353eb28f44b5aa24b8a887935ee5563f5b63bde2430a9988220f71463` |
| `pluto.jpg` | NASA/JHUAPL/SwRI, `PIA11707.jpg` | 1,423,389 bytes | `e36f3daa1b3b0e911418ff830ddccf8b63e10a082c6ccc96eb7d8170991962d6` |
| `rhea.jpg` | NASA 3D Resources, Saturn - Rhea | 458,149 bytes | `487f642639a3a4b2e8e21c2aaf9dc5cd010e5e4a91d2e6b6ff61aff97bc157ac` |
| `sun.jpg` | Solar System Scope, `8k_sun.jpg` | 3,696,361 bytes | `f22b1cfb306ddce72a7e3b628668a0175b745038ce6268557cb2f7f1bdf98b9d` |
| `tethys.jpg` | NASA 3D Resources, Saturn - Tethys | 597,139 bytes | `84f70e3fe6fa48661df4d973f78a540771e629ebbc68e032539d2e28e1d8eea1` |
| `titan.jpg` | NASA 3D Resources, Saturn - Titan | 49,233 bytes | `a213516e3ccbe46bfbdb576963859c82c75799612ccab775ec3cf24b451feca0` |
| `titania.jpg` | NASA 3D Resources, Uranus - Titania | 284,122 bytes | `087425752c8f5090965f5a4fac7d50a4c450563edd50b807bbc1d45ebeedd312` |
| `triton.jpg` | NASA 3D Resources, Neptune - Triton | 242,012 bytes | `6a5015beaf860426d9505f054565c9ad28ba3822054d5b750c74b4d8e61eb4f3` |
| `umbriel.jpg` | NASA 3D Resources, Uranus - Umbriel | 216,661 bytes | `f1378bc2880bb0d4ddad50815083987aab38c9aae630cbd65465c6773495e511` |
| `uranus.jpg` | Solar System Scope, `2k_uranus.jpg` | 77,751 bytes | `d15239d46f82d3ea13d2b260b5b29b2a382f42f2916dae0694d0387b1204a09d` |
| `venus.jpg` | Solar System Scope, `4k_venus_atmosphere.jpg` | 1,546,146 bytes | `a14aeba3c6ad7a56f989bb32008dec548077aeded420495b34df98f2dc14ba91` |

## stars

`third_party/stars` holds two files downloaded 2026-12-24. `canvases/tools/make_sky.gd` makes `canvases/space_time/sky` from them.

| File | Source | Size | SHA-256 |
| --- | --- | ---: | --- |
| `bsc5.dat.gz` | Yale Bright Star Catalogue, 5th edition, http://tdc-www.harvard.edu/catalogs/bsc5.html | 590,228 bytes | `0471ced07fc241e625613baa689b2fa5f4b59fd733f731003e57d2d436036cdb` |
| `milkyway_2020_4k.exr` | Deep Star Maps 2020, NASA/Goddard Space Flight Center Scientific Visualization Studio, https://svs.gsfc.nasa.gov/4851 | 36,436,668 bytes | `2eb802d6e68d170b410f766c7fec07f7518619f6b6708fdc81e9302d93e74fdb` |
