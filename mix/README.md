# The Beastie Boys mix

The music of the journey through the solar system. The recordings stay out of Git; the scripts only read them.

| Script | Makes |
| --- | --- |
| `make_mix.py` | `Beastie-Boys-Mix.wav` in the project root from the 14 songs, each where it was in the first mix, at one steady level (-16 LUFS), 48 kHz, 24 bits, peaks at -1.2 dB |
| `separate.py` | The drums, bass, voice and the rest of each song, with Demucs. About 17 minutes on this computer. It goes on where it stopped. |
| `make_map.py` | `map.json`: beats, measures, sections, drums, notes and the route, each stop moved to where a section or a measure begins. About 40 s. |

Each script says at its top how to run it. The song folder also needs the mix as a 16-bit `song.wav`. Then `canvases/tools/add_sound.py SONG_FOLDER` adds the sound to the map; the squares of light need it.

The beats are found, not checked by ear. Songs played by hand vary most in tempo (Three MCs and One DJ, 5.4%).
