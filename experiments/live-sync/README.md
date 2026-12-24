# Picture against sound

Measures the built player as a whole: how far what it shows is from what it plays.

```powershell
pwsh experiments/live-sync/run.ps1
```

The player plays a very quiet click every half second, and its canvas turns one corner white and black on the same half seconds. The clicks are taken from what Windows sends to the speakers for this program alone, the corner from the screen. It takes about half a minute, and the player's window lies over the others meanwhile. `clicks.py` makes the sound and its cues.

## Measured

2026-12-24, 3840 x 2160 at 60 Hz, Release: the picture is 20.9 ms before the sound, between 20.8 and 21.0 ms over 11 changes. Something lay over the canvas for part of that run, so 13 of 24 changes could not be seen.

The sound is timed as Windows mixes it, a little before it leaves the speakers. The picture asks 73 ms ahead (`services/include/mkaplayer/canvas.hpp`), a value found with a player that made no sound. It was left as it is: 21 ms is just over one frame.
