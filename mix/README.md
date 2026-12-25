# The Beastie Boys mix

The music of the journey through the solar system. The recordings stay out of Git; the scripts only read them.

| Script | Makes |
| --- | --- |
| `make_mix.py` | `Beastie-Boys-Mix.wav` in the project root from the 14 songs, each where it was in the first mix, at one steady level (-16 LUFS), 48 kHz, 24 bits, peaks at -1.2 dB |
| `separate.py` | The drums, bass, voice and the rest of each song, with Demucs. About 17 minutes on this computer. It goes on where it stopped. |
| `make_map.py` | `map.json`: beats, measures, sections, drums, notes and the route, each stop moved to where a section or a measure begins. About 40 s. |
| `hear_words.py` | `lyrics.lrc` in the song folder: the words with their times, heard in the separated voices by Whisper on this computer. Several minutes a song. The words are the writers' own, so the file stays out of Git. |
| `time_words.py` | The same `lyrics.lrc`, with the real words where there are any: plain texts in `lyrics/`, one for each song, which Git ignores. What was heard shows roughly where a line is, then Whisper is given the right words and places each one. About a minute a song. |
| `line_times.py` | Nothing by itself: the lines that `time_words.py` has to be told where to put. |
| `turns.py` | `turns` in `map.json`: who is on when, from one letter for each line of each song. Run it after `make_map.py`. Three songs are as the texts name the men; the others were heard and may be wrong in places. Corrections belong in `Who-is-on.txt` in the project root, which it writes and then reads, and which Git ignores. |
| `hear_men.py` | `men` in `map.json`: on every beat, who leads, who answers and who joins in. It listens to the separated voice with a model of voice prints, `voxceleb_resnet34_LM.onnx` of WeSpeaker, 26.5 MB, from Hugging Face. Run it after `turns.py`, each time. |
| `lyrics_file.py` | Nothing by itself: it writes `lyrics.lrc` for both. |

Each script says at its top how to run it. The song folder also needs the mix as a 16-bit `song.wav`. Then `canvases/tools/add_sound.py SONG_FOLDER` adds the sound to the map; the squares of light need it.

Words that are only heard are not checked: expect some wrong ones. Corrections belong in `lyrics/`, as both scripts write `lyrics.lrc` anew.

The beats are found, not checked by ear. Songs played by hand vary most in tempo (Three MCs and One DJ, 5.4%).
