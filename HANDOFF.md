# MKA Desktop 0.5.0

Tube City now draws one continuous tunnel in both camera modes. The branching route, line and junction commands, ramp crossings, short hops and background landing search are gone from the GUI. The core interfaces are unchanged. Music camera keeps its saved setting. It varies the roll, speed, field of view, curvature and twist. Switching to fixed speed leaves the accumulated angle in place. View > Beat ripples replaces Road beat markings and still supports tap tempo.

## Release performance

The same single-threaded camera and distance projection exercise as 0.4.0 took 229.24 ms for 180,000 simulated 60 Hz frames, or 1.27 microseconds per frame. It used sinusoidal input at a 3,500 km/h base and 200 ms projection steps. The new camera no longer searches the route. The measurement excludes audio analysis, view model and drawing.

Release city_tests --profile --music sampled 600 equally spaced positions around the new loop in each mode with all five lights active. The --camera pass also advanced four seconds at 80% drive and rotation and 65% lift. D3D11 GPU timestamps exclude presentation, desktop composition and readback. No sample exceeded 16.67 ms. Concurrent video work and the change in geometry limit comparisons to 0.4.0. Times are in milliseconds.

| Camera | 1080p median | 1080p p95 | 1080p max | 4K median | 4K p95 | 4K max |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Music | 0.439 | 0.831 | 6.639 | 1.830 | 2.843 | 7.869 |
| Fixed | 0.501 | 1.215 | 6.738 | 1.834 | 2.777 | 8.764 |

## Verification

All ten CTest entries passed in Release (31.57 s) and Debug (38.73 s). Upgraded the existing per-user install from 0.4.0. The executable matched the Release SHA-256, passed the installed smoke test and opened from Start with OK Computer OKNOTOK 1997 2017 restored. The isolated uninstall test requires a machine without the live install.

City tests check sustained rotation through the former crossing and several full loops, close-up comparisons at ring and phase boundaries and exposure under combined accents and the separate transition wave. The wave peaked at +27.14 mean gray with a maximum step of 2.98 on the 0–255 scale.

TubeCity-Warp.mp4 uses the Release renderer, camera, beat projection and mix analysis offscreen. It starts each 20 s shot at 400 m, without panels or the separate transition wave. The sources were the 5% faster Xanadu at 154 s and The Big Money at 40.25 s from D:\rush-mix-viz. All 2,400 decoded frames matched the two source renders. The 48 kHz audio cross-correlation peaked at zero lag in both excerpts. At 160 × 90, the largest consecutive mean gray changes within the shots were 3.84 and 3.26. The two shots are cut together at 20 s.

# MKA Desktop 0.4.0

View > Music camera defaults to on and is independent of the lights. It uses the local mix for speed, rotation and lift. The player needs no Rush scores or separate stems. Travel ranges from 0.75 to 4 times the base speed. Approaching a fork, the camera steers back to the ramp and settles to base speed for the jump. Adjusting the length of an approach to land on a musical cue is available only at fixed speed. Ctrl+Space holds motion.

## Verification

All ten tests passed in both Debug and Release, including a simulated tour through all 51 transfers. Upgraded the per-user install from 0.3.0. The installed binary matched the Release hash and passed --smoke-test. The Start shortcut opened a responsive window with rush-mix.flac restored. The isolated uninstall test requires a machine without the live install.

TubeCity-Music-Camera.mp4 uses the Release renderer and view model offscreen with the 5% faster FLACs from D:\rush-mix-viz. It shows 20 seconds each of Xanadu from 154 s and The Big Money from 40.25 s, starting in open tubes. The first segment slows to about 2,600 km/h then exceeds 13,000 km/h. The second turns about 364 degrees. Checked all 2,400 decoded frames against the two clips and found zero audio lag by cross-correlation in each excerpt at 48 kHz.

## Release performance

One CPU thread advancing the camera and projecting future distance with 200 ms steps took 6,025 ms for 180,000 simulated 60 Hz frames, or 33.47 microseconds per frame. The input varied sinusoidally at a base speed of 3,500 km/h. This excludes analysis, view model and rendering.

Release city_tests --profile --music measured D3D11 draw times at 600 positions per mode with all five lights active, excluding presentation and readback. The --camera pass added four seconds of travel with 80% drive and rotation and 65% lift, so the views differ. Video work was running concurrently. All 0.4.0 samples including wireframe finished within 16.67 ms. The higher 4K p95 needs a comparison on an idle GPU before attributing it to camera motion. Tiled times in milliseconds follow.

| Build and camera | 1080p median | 1080p p95 | 4K median | 4K p95 | 4K max |
| --- | ---: | ---: | ---: | ---: | ---: |
| 0.3.0 fixed | 0.792 | 2.208 | 2.863 | 3.308 | 18.697 |
| 0.4.0 fixed | 0.805 | 1.430 | 2.898 | 4.476 | 14.990 |
| 0.4.0 music | 0.829 | 1.581 | 3.163 | 7.350 | 15.779 |

# MKA Desktop 0.3.0

View > Music lights is on by default. It uses the recording itself, including chapters with no tempo tag. Five local effects share the existing tempo worker. Music lights, Transition lights and Road beat markings are independent. The camera keeps its fixed speed. No Rush files or Python packages are needed by the player.

## Playback and timing

Debug and Release passed all ten CTest entries each. Tests cover silence, sustained tones, dense and simultaneous hits, block overlap, a two-second excerpt, the view model toggle, individual rendered effects, wireframe and clearing the lights. Three offline converter tests passed separately. Upgraded the existing per-user install from 0.2.3, checked the executable against the Release hash, passed the installed smoke test and launched from Start. The window restored rush-mix.flac. The isolated uninstall test refuses to run with a live install.

The Release comparison used one analysis worker at a time, sequential 16 s blocks across the three 96 kHz stereo 5% faster FLACs in D:\rush-mix-viz. Territories, Xanadu and The Big Money total 84 calls. Median and p95 including libmpv decoding were 186.8 and 239.5 ms before, 176.4 and 233.6 ms after. File caching and other work varied across runs. All 672 grid records matched exactly for period, offset, transition and payoff. The new detector produced 1,417, 1,553 and 1,224 separate attack times respectively. It reacts to the whole mix and does not identify instruments reliably. In particular the treble lights often follow different hits from the isolated cymbals.

The Release view model also produced lighting after seeking to 29 s in three chaptered MKAs on G: Bach's first cello suite (Yo-Yo Ma), Kind of Blue and OK Computer. Tests used temporary data and null audio. The first cold cello open was still at zero after a fixed 2.2 s wait. The repeat reached 29 s and returned active envelopes, as did the other two albums.

## Rendering

Release city_tests --profile with and without --music uses 600 positions per mode, D3D11 GPU timestamps, one render thread and no presentation or readback. The music case forces all five lights on together. Paired runs during other video work measured the following tiled draws.

| Resolution | Lights off median / p95 ms | Lights on median / p95 ms | Lights on max ms |
| --- | ---: | ---: | ---: |
| 1920 × 1080 | 0.650 / 1.470 | 0.769 / 1.333 | 11.180 |
| 3840 × 2160 | 2.390 / 3.511 | 2.863 / 4.073 | 14.258 |

Timings varied with concurrent workload. An earlier 4K tiled run with lights measured 2.431 ms median and 3.134 ms p95. Another measured 3.234 ms median and 33.530 ms p95 with 55 of 600 draws over 16.67 ms. Even wireframe, which skips the lights, had outliers in that run. The paired repeat had zero tiled draws and two 4K wireframe draws over 16.67 ms with lights enabled.

TubeCity-Music-Lights.mp4 demonstrates automatic audio analysis. It uses the Release view model, beat road and renderer offscreen, starting the camera at the opening for each excerpt and omitting the separate wave and jump detectors. The three eight-second clips start at 122, 214 and 29 s respectively. All 1,440 decoded frames matched the individual encodes. Audio cross-correlation against each source excerpt at 48 kHz peaked at zero lag. Largest consecutive changes in mean grayscale at 160 × 90 within each clip were 1.51, 1.93 and 2.51 levels. These averages do not measure local contrast.

TubeCity-Rush-Cues.mp4 is the earlier comparison using prepared events from the films. TubeCity-Rush-Cues-source.zip contains that experiment. tools/ride_cues.py converts the supported NumPy arrays for comparison only. The prototype checked 2,742 beat positions at all three speeds. Its two-song join retained 5,191 cues using the actual offset of 21,035 frames at 60 fps. The Big Money score was still being edited during the experiment. Later strength changes were outside the excerpt.

# MKA Desktop 0.2.3

The panel opacity setting now applies only to dock backgrounds. Detached windows remain opaque. Windows composites a per-pixel surface over the city. Ctrl+L previews the incoming wave. The light and musical jump detectors are independent of the scrolling beat strips.

Debug and Release each passed all ten CTest entries. In Release, 600 frames per mode gave 4K tile GPU median 1.972 ms and p95 2.367 ms, wire median 0.352 ms and p95 0.516 ms. At 1080p the tile median was 0.567 ms and p95 0.659 ms. These timings exclude composition. Peak mean brightness change during a test wave was 13.422 gray levels, with maximum frame step 1.228.

With null audio and temporary data, the installed player showed the wave arriving from the distance at about 46.94 seconds of Rush Mix. Light-wave.png shows the actual player. The six-second TubeCity-Wave and TubeCity-Hop clips use deterministic cues. A separate run from 455 seconds found a payoff at 515.4 seconds. One live window capture showed only the ramp against a flat background near landing. Rendering the adjusted landing offscreen at 276 positions, 8 m apart, showed at least 96.8% coverage in every sample. The on-screen capture anomaly was not reproduced in that test.

The one-time G drive music pass inspected 325 MKAs. It used up to 19 seconds per track, comparing autocorrelation peaks in both halves of the sample. 1,593 estimates in 255 albums were written as chapter BPM using MKVToolNix. Original XML is in BPM-backup and results are in BPM-report.csv. The Rust reader verified all 1,593 values against chapter timestamps, including chained SeekHeads. 1,144 chapters lacked a stable estimate. Audio was not re-encoded. Audiobooks were excluded. Estimates may follow a subdivision and represent a passage of the track.

# MKA Desktop 0.2.2

Player panels use Windows composition at 72% opacity by default. File > Settings > Tube City > Panel opacity controls the 45–100% range. The setting covers the dock host and floating panes. The scene, menu bar, transport and status bar retain full opacity.

Debug and Release passed all ten tests, including the opacity range and settings slider binding. Verified the installed Release hash, reopened Rush Mix using a temporary history and null playback, switched to 3840 by 2160 fullscreen and back, and selected Xanadu through the translucent Tracks panel. Native opacity was 184/255. Two fullscreen captures showed motion beneath both sides. Player-panels.png is the fullscreen capture.

# MKA Desktop 0.2.1

The Album, Lyrics and Tracks panels now overlay the live ride. F11 retains all player controls. Ctrl+1 toggles the group and Ctrl+T toggles Tracks. New layouts use window/cityPanels so the previous full-page dock arrangement is preserved separately. Rush Mix uses a personal chapter file in the player’s data directory. The supplied 14 timestamp labels are displayed verbatim, with no playback speed adjustment.

Road beat markings default to on. Transition lights are separately switchable and remember the setting. See [architecture](docs/architecture.md) for analysis, scheduling and cooldown. With changing meters the detector can choose a subdivision or miss a fill. The light effect is a heuristic and has no photosensitivity certification.

## Verification

Debug and Release passed all 10 tests. Additional checks cover a 96 to 135 BPM switch inside one file, phase offsets, timestamp validation, constant road speed through a 120 to 150 BPM change, steady beat rejection, fill gating and cooldown. Peak glow on the 640 by 360 opening frame changed sampled mean grayscale by 4.21 on a 255 scale. Tested per-user upgrade and the installed app on Rush Mix with null audio and isolated playback history, including 4K fullscreen, Escape, track selection by playback time, panel visibility and beat strips. Rush-Mix.png is a capture of the installed player.

Release timings on the development PC. Sampled the 16 to 32 second block of each of 14 tracks of Rush Mix.flac (96 kHz stereo, 5977.44 s). The 14 worker calls including decoding took 128–184 ms each. Estimates around 133 BPM for Territories and 95–96 BPM for Tom Sawyer are examples, not ground truth. A single worker queues at most one analysis at a time. D3D11 timestamp queries over 600 route positions with 120 BPM strips measured 0.569 ms median and 0.952 ms p95 for tiled 1080p, 2.043 ms median and 2.920 ms p95 for tiled 4K. Worst 4K draw was 3.545 ms. No presentation or readback is included.

# MKA Desktop 0.2.0

The White Line tour repeats every 10,000 km (2 h 51 min 26 s at 3,500 km/h). The first two laps use the complementary Garden and Sky service exits. The third runs the trunk with one full Circle detour. View > Go to line and Ctrl+J reposition only the camera. See [controls](README.md).

## Timing and verification

A separate libmpv instance silently decodes a bounded excerpt on a worker. Automatic marks require a clear periodic attack pattern. A 40 s generated FLAC Matroska groove at 120 BPM returned 0.500 s and offset 0 in 52 ms on the Release build, including initialization and 32 s of decoding. Rust tests exercise 78 to 156 BPM, offset clicks, silence and changing chapters. The view model test checks timing with null playback. A single fixed grid can miss live timing, quiet intros or half-time rhythms. Ctrl+B overrides it for the chapter.

TubeCity-Tour.mp4 contains five eight-second excerpts at 1080p60 with that original 120 BPM groove. It uses the renderer test harness with known timing. In the five shots the largest consecutive changes in global mean grayscale at 160 by 90 were 0.71, 4.50, 5.76, 3.69 and 6.25 out of 255, excluding edits. This does not measure local contrast or establish photosensitivity safety.

The renderer suite samples all 51 transfers and checks the exact wrap, timing, surface changes and the Gardens jump. Release GPU timestamps on the local GTX 1660 Ti cover 600 positions per mode. One quarter sample the whole tour uniformly, the rest sample approaches and transfers. Beat marks are set to 120 BPM. Timings exclude playback, readback and presentation. No draw exceeded 16.67 ms.

| Mode | Median ms | p95 ms | p99 ms | Maximum ms |
| --- | ---: | ---: | ---: | ---: |
| 1080p tile | 0.595 | 0.815 | 0.888 | 1.768 |
| 1080p wire | 0.111 | 0.169 | 0.194 | 0.504 |
| 4K tile | 2.107 | 2.501 | 2.906 | 3.298 |
| 4K wire | 0.351 | 0.512 | 0.567 | 0.612 |

All ten CTest entries passed in Debug and Release. A concurrent Release run during packaging timed out waiting for playback. The isolated test passed three consecutive times and the next full Release run passed. Verified per-user upgrade, Release hash, playback of the test MKA using null audio, F11 at 3840 by 2160 and Escape back to the window. TubeCity-Tour.png is a capture of the installed build. The isolated uninstall check was skipped to preserve the live install.

## Earlier 0.1.1 release

Independent Titania app based on MKA Player 0.6.1. The original player and Tube City projects are unchanged. The opening shot is the enclosed White Line approach. See [controls](README.md) and [architecture](docs/architecture.md).

### Ride

The camera travels at a default 3,500 km/h along the line. Music playback gates motion. Audio levels have no effect on light, speed or color. Ctrl+Space pauses motion independently. This revision removes the audio meter, the pulse effects and rapid sequential strip illumination. The moving scene still has passing lights and a shift into the dark chamber.

TubeCity.png and Gardens.png are 4K renders. TubeCity-3500.mp4 covers the first 58 seconds and TubeCity-Jump.mp4 covers seconds 43 to 56. Both are silent 1080p previews at 60 fps. Takeoff is about 48.45 seconds into playback. The 90 m lip and a 3 km guided arc are design choices for legibility at this scale.

### Verification

Debug and Release passed all 10 CTest entries. The city test renders both views and checks motion rate, frame changes and image brightness over the takeoff, flight and descent. Setup 0.1.1 passed the isolated install and uninstall test, file registration, app smoke test and CLI check. Installed per user and verified launch via Start with the same executable hash as the Release build. The local installer is unsigned.

Release GPU milliseconds on the development PC. Each row samples the same 600 positions, spaced 125 m apart across the full 75 km loop. One submission thread. Run city_tests.exe --profile under the Titania toolchain. D3D11 timestamp queries exclude audio playback, display presentation and readback. The slowest sample was below 16.67 ms in every run. These measurements do not certify display frame rate.

| Mode | Median | 95th percentile | 99th percentile | Maximum |
| --- | ---: | ---: | ---: | ---: |
| 1080p tile | 0.627 | 0.714 | 0.838 | 0.961 |
| 1080p wire | 0.115 | 0.197 | 0.206 | 0.214 |
| 4K tile | 1.864 | 2.056 | 2.515 | 3.063 |
| 4K wire | 0.341 | 0.486 | 0.514 | 0.635 |

The final preview's largest consecutive change in mean grayscale value was 3.75 out of 255. The first ramp-free 0.1.1 preview with an open gap measured 55.86. Both were rendered without audio and scaled to 160 by 90 using area resampling. This checks for abrupt global brightness changes only. It does not assess local flashes or photosensitivity safety.

Earlier 0.1.0 playback verification used a generated three-chapter 30-minute mono FLAC Matroska album and null audio output. All eight window-close and resume checks, reopening, second launch and five Space play/pause checks passed. Slowest exit was 1.08 s.
