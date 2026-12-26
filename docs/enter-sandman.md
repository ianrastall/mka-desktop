# Enter Sandman

## Second cut: the faces

On 2026-12-26 Ian saw the first cut, said it needed work, and asked instead for moments of insanity, looking full-face at the screen. `Enter-Sandman-2.mp4` is that: only faces, turned to the viewer as far as the film has them, in 206 clips with the cuts on the beat.

- The first four faces stand alone, with black between them. The girl who opens the video also closes it, and fades out with the song.
- The prayer goes back and forth between the old man and his daughter. The last chorus ends on four faces seen before, now cut in close on the eyes. Then the masks, and the old man among them.
- Small faces are enlarged up to twice, by cutting into the picture (`:1.8,.27,.5` in the plan is 1.8 times, round that point of the picture). Nothing else is done to the pictures.
- Repeated on purpose: the four close-ups before the masks, and the girl at the end.

The plan is `mix/sandman/faces.txt`, written like `plan.txt`; `2K` is two beats of black. It is made with `edl2.py`, `render2.py`, `view.sh`, `sheets.py`, `chk.py`, `final2.sh` and `verify2.py`. `faces.py` lays out every shot with a face, half a second at a time.

Checked on the finished file: 7043 pictures, 293.76 s, 626 MB, sound 0.0 ms off at five places, every cut at most 20.8 ms from its beat, no flashing over three a second. `verify2.py` reports two cuts off their planned picture and one soft one (2:45, 2:50, 3:56); there the same shot carries on across the join, and nothing is misplaced.

## First cut: the whole film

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
