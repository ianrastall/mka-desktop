# The Sophia file

Version 1. A `.sofi` file is one song or a whole album: the music, the timed lyrics and the cues for the picture. `mix/pack_sophia.py` makes it and Sophia plays it.

It is a Matroska audio file, so other players that read Matroska can play the sound. In it are:

| Part | Holds | Needed |
| --- | --- | --- |
| Audio track | One 24-bit 96 kHz stereo FLAC stream | Yes |
| Chapters | The songs, with their titles and time boundaries | Yes |
| Attachment `studio.sofi` | Studio project version 1 with matching tracks, times and song XML | Yes |
| Attachment `cues.json` | The cues, as below | Without them there is no picture |
| Attachment `lyrics.lrc` | The lyrics, timed from the beginning of the recording. A line may hold times for its words: `[01:02.50]<01:02.50>One <01:02.90>two` | |
| Cover | A single 1000 by 1000 PNG attachment named `cover.png` | |

Sophia Studio can also save an empty project. Add audio tracks in Studio before opening it in the player. Only explicit media and source tags can identify vinyl transfers here. Noise cannot reliably identify a source.

Cues in `ALBUM.cues.json` beside `ALBUM.sofi` take precedence over the embedded cues. Sophia opens only files with the .sofi extension.

# The cues

`core/src/maps.c` checks them and `canvases/song_map.gd` reads them.

They are JSON in UTF-8, at most 192 MiB. A file can contain up to 1,000 songs. Each cue list has a limit of 200,000 entries, each song title 4,096 UTF-8 bytes, and each Tube City palette list four looks. They are data only. Everything in them is checked and put in order, and the canvas gets a copy with only what was understood. If they cannot be used, the player says why and plays the music.

```json
{"format": "mka-cues", "version": 1, "duration": 2834.2, "songs": [{"start": 0.0, "map": {"length": 259.9}}]}
```

A `version` greater than 1 is refused; 0 was the draft and is read in the same way. `duration` is that of the recording: cues made for another recording are refused if it is off by more than half a second, or if a song goes on past its end. `start` is where a song begins in the recording. All other times are seconds in the song. The JSON may also be one map alone. A song shorter than five seconds gets no picture.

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

Lyrics belong to their writers. Leave them out, `words` too, when you pass on a file.
