# Enter Sandman

A video for one song, asked for by Ian on 2026-12-26, in place of a whole Metallica mix. Every picture is from *A Page of Madness* (Kinugasa, 1926). Nothing is generated, nothing is written on the screen, and no picture is altered: there are only cuts, one fade in at the start, and the film's own fade to black at the end.

- Film: `D:\video\1926-a-page-of-madness.mkv`. Song: `D:\video\enter-sandman-13.wav`, 4:54, about 140 beats a minute. Both are Ian's and are only read.
- Result: `Enter-Sandman.mp4` in the project root, 1920 x 1080, 23.976 pictures a second, 222 clips. Git ignores it.
- Every cut is on a beat, within half a picture (21 ms). No stretch of film is used twice.

| Song | Film |
| --- | --- |
| Clean opening | The storm, the car, the steps in the rain |
| Drums come in | Drum and dancing feet, the stage dancer, then the cells |
| Main riff | The dancer in her cell |
| Verses, slow parts before the choruses | The family, the ward, the sleepers, one open eye |
| Choruses | Lamps, bars, night, hands held out; a face warped behind bars at each stop |
| Solo | The street fair, then the riot |
| Prayer | Sleepers, mother and child, the men who stare |
| After the last chorus | The masks |
| Ending | The empty corridor, the old man sweeping, black |

The cutting plan is `mix/sandman/plan.txt`: the bar, then for each clip its beats and the second of the film where it starts (`%58+.1` means 0.1 s into shot 58). The scripts beside it are run in `build/sandman`, where the small copies `g0.gray` to `g5.gray` (12 minutes each, 96 x 54, grey) and `song.f32` (mono, 22,050 Hz) are: `bars.py`, `beats.py`, `shots.py`, `thumbs.py`, then `edl.py`, `render.py`, `view.sh`, `sheets.py`, `chk.py`, `final.sh`, `verify.py`.

`chk.py` finds no swing of brightness faster than three flashes a second, in the whole picture or in any quarter.
