# Canvases

The plan for the new wireframe canvases, 2026-12-23. `Canvases.html` in the project root draws all of them, moving, to one test tune made for the purpose. Open it in a browser. The number keys pick a canvas, and `?canvas=3&t=24` opens one at a moment.

Ian chose Space-time to be built first, on 2026-12-23. It runs in Godot: see `canvases/README.md`. On 2026-12-24 Ian decided that it is the solar system itself, with its real orbits and gravity. Space-time and Clouds are Ian's ideas. The other six are *proposed*. At least five are to be built.

| | Canvas | The way through it | Different because |
| --- | --- | --- | --- |
| 1 | Tube City | Forward, inside | Exists already |
| 2 | Space-time | Over a surface, and off it | There is weight, and there is flight |
| 3 | Clouds | Through, then above | It has an inside and an outside |
| 4 | Helix | Down | The only one that falls |
| 5 | Lattice | Straight on, with no floor | Rooms light up, not surfaces |
| 6 | Strings | Between two twisting sheets | The lines themselves move |
| 7 | Knot | Along a road seen from itself | The whole song is in view |
| 8 | Shells | Inward | Always one shape inside another |
| 9 | Orbits | Around | The parts are laid out side by side |

## What answers what

| | Guitar and other notes | Drums | Section change | Big moment | Voice | Quiet |
| --- | --- | --- | --- | --- | --- | --- |
| Space-time | Squares of light come towards us, a lane for each pitch | The same, bass in the middle | Color of the sheet | Rolls and loops in the air, and a landing on the beat | The same squares | Long, slow turns |
| Clouds | Lightning inside a cloud ahead | Smaller clouds light, left and right | Height: below, inside, above | Out of the top into open sky, or one slow roll | Light falls through, then the sun | Low, between dark clouds |
| Helix | Steps light further down | Single steps light on both strands | From the stair to the middle | Light climbs the whole spiral to us | The pole in the middle | Walking down |
| Lattice | One room lights | A row below for the kick, two columns for the snare | Color, speed | Light closes in from every side | A block of rooms far ahead | Dim scaffold |
| Strings | The string for that pitch shakes | Bars across the lower sheet for the kick, the upper for the snare | Height between the sheets, color | Light runs down all the strings | A thread between the sheets | Still strings |
| Knot | Tiles light on the road ahead | Crossbars, passed on the beat | The road has another color, seen long before | Light runs down the road to us | Arches over the road | A dark, slow stretch |
| Shells | One side of a solid lights | The edges of a solid light | Color, speed | Light runs outward through the solids | Rays from the center | Slow opening |
| Orbits | A tile rides in on its ring and lights on the beat | The two inner rings | Closer and lower | Light runs round every ring to us | The globe in the middle grows | Far off and slow |

## What the sketches already follow

They use one map with beats, drums, notes, voice, sections and big moments. No canvas changes the map. That is the split between map and score in `vision.md`.

- A light starts ahead and comes to us. The light of a big moment starts 1.15 s early.
- Speed is held through a section and changes as the next one begins.
- Rolls and spins go one way. Nothing sways.
- Outside big moments, no more than about a quarter of the picture changes brightness at once. This was measured on frames 1/15 s apart.
- The quiet part is dark, and the loud part bursts.

The nose of the jet in the sketch is out: no vehicle is ever seen (Ian, 2026-12-24). There is no rider, pilot or story. Newer ideas for Clouds are in [clouds.md](clouds.md).

## Not settled

- Which ones to build after Space-time, and in what order.
- A sketch shows shape and movement, not finish. Surfaces, haze, blur and the level of detail Tube City has come with the Godot version.
- The test tune is 48 seconds. Whether a canvas holds up for a whole song is only known once it plays one. Each needs something new for its last third.
- Lighting a canvas in sections, as Tube City should be, needs a named set of sections for each: cells of the sheet, clouds, turns of the stair, blocks of rooms, single strings, stretches of road, sides, rings.

## Order of work

1. Space-time. **Built**, and ridden through all of Xanadu. Ian said yes to it on 2026-12-24.
2. Test Godot inside the player with it. **Done:** `experiments/godot-window`.
3. Make Space-time the solar system. **Built.** Ian has not seen it yet. On 2026-12-24 Ian said what it is for: first of all the preliminary work for the next video, and also a canvas for the player. Ian is researching a semi-literal solar system with real NASA imagery; it came the same day, and the plan drawn from it is in [solar-system.md](solar-system.md).
4. Build the others one at a time, each judged on a whole song.
