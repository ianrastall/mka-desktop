# The cue file

A draft, version 0. MKA Studio will define the real one. `core/domain/src/maps.rs` checks it and `canvases/song_map.gd` reads it.

It is JSON, at most 32 MB, attached to the MKA under a name ending in `.cues.json`, or beside it as `ALBUM.cues.json`. It is data only. Everything in it is checked, and the canvas gets a copy with only what was understood.

```json
{"format": "mka-cues", "version": 0, "duration": 2834.2, "songs": [{"start": 0.0, "map": {"length": 259.9}}]}
```

`duration` is that of the recording. A file made for another recording is refused if it is off by more than half a second. `start` is where a song begins in the recording. All other times are seconds in the song. A file may also hold one map alone.

| In a map | Holds | Needed |
| --- | --- | --- |
| `length` | Seconds | Yes |
| `title` | Text | |
| `canvas` | Which picture the song wants: `space_time`, the ride through the solar system, or `tube_city`. Without it, or with a name that is not known, it is the solar system. | |
| `measures`, `beats` | When each begins, in order | |
| `sections` | `start`, `end`, `intensity` 0 to 1, `voice`, `alike` (the same word for parts that are alike) | |
| `drums` | `[time, kind, strength]`; kind is kick, snare, fill, crash or other | |
| `notes` | `[time, length, pitch, strength, instrument]`; pitch as in MIDI | |
| `voice`, `big` | `[from, to]` and `[time, strength]` | |
| `route` | Which world we are at, and when: see `canvases/space_time/flight.gd` | |
| `sound` | `rate` 60, `lanes` 16, `rows`: how strong each part of the sound is | |
| `bass` | `rate` 100, `rows`: two bytes each, four times the half tones over 32.7 Hz and 200 times the loudness (0 is no bass) | |
| `rise` | `per_beat` 8, `wide` 64, `rows`: how far the music lifts the ground, five times the units of the canvas | |
| `looks` | One for each section, or none: `line`, `bass`, `kick`, `snare`, `hat` and `high`, each `[r, g, b]` from 0 to 1, and `few`, which lights one square a side for a drum | |
| `show` | What is written over the picture: `names`, `speed`, `frame` ("plain" or "line"), `running`, `fade` `[in, out]` in seconds, and `words`, each with `text`, `from` and `to` | |
| `bars` | `rate` 30, `lanes` 96, `rows`: how high each frequency bar is, 255 being half the picture. Only Tube City shows them. | |
| `city` | What is chosen for the song in Tube City, see below | |

`rows` are bytes in base64.

With `beats` and `bass`, the music is painted on the ground of the ride. Without them the lines of the ground alone answer the drums. In the painted ride a note of the instrument "bass" lights a square on its lane, 24 being the lowest tone, and a note of "high" lights the lane that is its pitch less 60; other instruments are spread over the width.

Tube City needs nothing but a length, and more of the map makes it better. It works out for itself whatever `city` leaves out:

| In `city` | Holds |
| --- | --- |
| `looks` | Up to four, each with ten `tones` `[r, g, b]` from 0 to 1, one for each tenth of the tube, and a `wall`: shards, honeycomb, plates, blades, waves or scales |
| `when` | `[time, look]`: when it goes over to which look |
| `tints` | `[r, g, b]`, one after the other for each new section. 0.5 leaves a color as it is, 1 doubles it. |
| `speed` | `[time, times]`: from when, and how many times 3,500 km/h, from 1 to 4 |
| `spin` | `[from, to, degrees]`: the sections that begin there take us round the tube so many degrees a second, at most 45. The usual is 3 to 13. |
| `floods` | For each big moment, which of the ten tones it brings |
| `calm` | `[from, to, share]`: where the light is held back, and how much of it stays |
| `depth`, `turn`, `low` | How deep the chambers are, how fast we circle the tube and how low we fly, 1 being the usual, from 0.1 to 4 |

Lyrics belong to their writers. Leave `words` out of a cue file that you pass on.
