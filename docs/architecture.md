# MKA Desktop architecture

| Layer | Responsibility |
| --- | --- |
| `core/domain` | Rust playback state machine, libmpv, SQLite resume store, and Matroska metadata, attachment and lyric readers |
| `core/native` | Static Rust library with the internal C header in `core/include/mkaplayer` |
| `core/ffi`, `core_c/include` | Original external ABI 1 DLL and C header for existing clients |
| `cli` | `mka-desktop-cli.exe`, the line-oriented headless player and timing harness |
| `viewmodels` | Qt Core and Gui. Adapts snapshots, presents the track model and derives transport and lyric state |
| `app` | Qt Widgets, Titania theme and settings, docking, desktop file integration and the main window |

The Rust player thread owns libmpv and the live resume store. Commands queue on that thread. The view model checks for snapshot changes with a 40 ms timer and reads an immutable snapshot when its revision changes. A track row reads the requested chapter from the retained snapshot. Album artwork, notes, lyrics and recent albums run on workers. A generation check discards completed album extras after a switch.

The window waits asynchronously for the playback worker to save and close the store when it exits. A Windows session lock and a user-only local socket handle repeat launches. The secondary process sends the absolute file path and waits for the primary to acknowledge it.

Build targets stage the CLI, the external ABI DLL and libmpv beside the executable. See [Titania exceptions](titania-exceptions.md) for the compatibility contracts and [handoff](../HANDOFF.md) for verification.

## Tube City

The playback state gates the render timer. The camera and lights respond independently to the music. A masked native sibling places the album, lyrics and tracks docks over Direct3D while leaving the centre open to rendering and mouse input. PanelSurface renders the dock host into a premultiplied bitmap when widgets repaint. Only flat palette background fills change alpha. Cover art is excluded. Windows composites the native child with per-pixel alpha. Detached windows remain solid. The renderer keeps its original swap chain and the panels need no per-frame GPU readback. CityView advances the route in metres using elapsed time. The default base speed is 3,500 km/h. Pausing audio or motion, hiding the view and minimizing the window suspend the ride. A paused frame is redrawn on demand.

CityRenderer uses Direct3D 11 with shaders compiled by the Windows SDK. A single draw generates 192 rows of 128 curved segments at 64 m spacing. The visible mesh stays anchored in world space. Integer harmonics of the angle and axial phase keep the geometry and light continuous around the circumference and across the 131,072 m loop. The renderer reduces distance in double precision before sending local coordinates to the GPU. The eye follows a curved axis. The walls expand with the music and two layers of light wind in opposite directions. The shader filters the fine strands as they recede.

A worker uses a separate libmpv decoder to write up to 32 seconds of 8 kHz mono PCM to a temporary directory removed after analysis. The Rust estimator measures positive spectral flux in 256-sample windows every 5 ms. It scores attack intervals around 70–180 BPM and estimates phase in overlapping 10-second passages every two seconds. Neighboring estimates help reject isolated fills. The view model caches two 16-second blocks, prefetches the next and discards stale results after seeks or chapter changes. Analysis memory stays bounded on long mixes.

CityView interpolates playback timestamps. BeatRoad queues marks just beyond the visible surface, easing timing corrections into the next few gaps. The shader places each ripple around the tunnel, centred 312 m ahead of the eye on the beat. Every fourth mark is paired as a visual count, without inferring musical meter. The initial grid comes from a Matroska BPM or TBPM tag targeting a chapter UID. The Rust reader matches timestamps to the selected chapter list and follows chained seek heads. A live estimate takes precedence over this initial rate and supplies beat phase.

### Music camera

View > Music camera persists under city/musicCamera and defaults to on. MainViewModel weights the existing chapter-relative accents in a three-second triangular window centred 300 ms ahead. It reads only the two cached blocks, splitting the window at the block boundary. Bass and overall activity set the pace. Upper-band attacks and fills encourage rotation. Chord and percussion activity lifts the eye, with less lift under strong bass. Turning off the lights leaves this input intact. No additional decoder is used.

MusicCamera smooths the target speed over roughly one second and the angular speed and lift over 1.25 seconds. It integrates distance and angle with small elapsed-time steps. The speed target ranges from 0.75 to 4 times the selected base, with up to 21.6 degrees per second of rotation. Lift moves the eye closer to the centre and increases the curvature. The lens widens with speed and the spiral tightens with rotation. Switching to fixed speed eases out of the turn over six seconds and preserves the accumulated angle. There are no junctions, ramps or hops in either mode.

CityView projects upcoming ripples using a copy of the camera with the estimated drive at each time step. Pausing motion holds the current pose. Seeking music changes the targets without moving the camera to a different place in the tunnel.

### Music lights

The Rush videos use a Direct3D derivative of this renderer. Their Python scores turn measured and edited song events into world positions for a particular camera. Territories uses three texture rows over 400 km. Xanadu uses five over 800 km and places individual beat marks at irregular times. Both encode positions relative to each stretch. The portable information is the time and strength of each musical event. Desktop estimates its own events from any local recording. It does not run the video scripts, load their shaders, require separated audio or read the experimental JSON scores.

The existing worker reuses each 256-point spectrum to measure bass, low mids, mids and treble up to the 4 kHz Nyquist limit. It compares 20 ms rises with the surrounding three seconds and picks peaks separated by at least 85 ms. Thresholds and per-effect cooldowns select five kinds of lighting. These are approximations from a mix. A strong cello note can trigger a bass pulse. Hits remain independent of tempo estimates, including on chapters too short to estimate BPM.

The internal MkaAnalysis value holds eight tempo slots and up to 256 accents, enough for the 16 s block, 1.5 s of preceding decay and 50 ms of look-ahead. MainViewModel samples a bounded range by chapter time, retaining the strongest envelope for each effect. The same time lookup works after a seek. CityView converts each age to a distance ahead using the selected speed. The shader concentrates the highlights on the light strands. View > Music lights persists under city/musicLights. The public ABI 1 interface is unchanged.

The separate fill detector requires at least three strong attacks within 900 ms and irregular spacing. At least one must reach 82% of the local peak near a beat or 93% when off-grid. Repeating figures are vetoed. CityView starts the incoming light 2.79 seconds before the hit. It sweeps along the walls, reaches the near section on the hit and fades out. Automatic starts are separated by at least 25 seconds of motion.

The optional wireframe renders the same curved surfaces with an unshaded grid and no tessellation diagonals. The benchmark uses D3D11 timestamp queries across 600 positions per run. It reports GPU time and excludes desktop composition and presentation.
