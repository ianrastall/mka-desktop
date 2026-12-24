# MKA Desktop, second version

Version 0.6.0 is the first working player of the second version: it opens an MKA, plays it, and Space-time follows the song in the window or on the full screen. [The vision](docs/vision.md) says what the second version is, the rules it follows and what is still open. The program that makes the cue data is `D:\titania\mka-studio`; it does not write this player's cues yet.

## The player

- `Xanadu with cues.mka` in this folder is the song to try it with. Git ignores it, as it holds a recording.
- The playback, resume and interface code came back from commit `ba4fff2` without the tunnel, tempo and camera parts. New are the song clock (`core/domain/src/player.rs`), the reading of cues (`maps.rs`) and the canvas program's keeper (`services/`).
- Tested in Debug and Release: 10 of 10 in each. Also tried by hand on 2026-12-24: full screen and back, pause, an album of two songs with a cue map each, a canvas killed while playing (a new one after 2.4 s), closing (nothing left running), and the installed copy from Start.
- `tests/stage2_chapters.py`, `stage3_resume.py` and `stage5_window.py` pass: chapters, resume after a kill, exits, closing the window, the space bar. They need albums of an hour or more, given by their full paths. The window closes within 0.24 s.
- The canvas program comes to the front when it opens. `Canvas::keepKeys` keeps the keyboard with the player; `stage5_window.py` fails without it.
- Not tried: a real double-click on the picture, two screens with different scaling, several hours of play.
- The next song's ride is only made ready when that song begins, so its picture can start up to about a second late.
- Picture against sound: 21 ms early, `experiments/live-sync`.
- Playing, the canvas takes 6 to 13% of one processor core and the player under 1%. Paused, the canvas takes about 1%.

## Canvases

On 2026-12-24 Ian asked for Space-time to be the solar system itself. That is built: `canvases/README.md` says what is true in it and what is not. The two films in this folder show the ride from before that.

The journey through the Beastie Boys mix is built, from Neptune to the Sun and out again: `docs/solar-system.md`. `Beastie-Boys-Mix.wav` in this folder is the new mix, `Solar-system.jpg` a sheet of pictures along the way; Git ignores both. To watch it, with the song folder made as `mix/README.md` says:

```powershell
& "$env:LOCALAPPDATA\Programs\Godot-4.8-TubeCity\Godot_v4.8-stable_win64.exe" --path D:\titania\mka-desktop\canvases -- --song=D:/titania/mka-desktop/build/beasties/song
```

- The installed player does not have it yet.
- This is the seventh version of the ride, made on 2026-12-24. Ian called the sixth fantastic, and then asked for true distances with far more travel between planets, a display that is useful and readable all the way through, no messages and no humor on it, and the lyrics at the top, each word only when it is sung.
- The planets stand where they were on 24 December 2026 (`canvases/space_time/journey.gd`). The orbit figures were compared with JPL's page one by one; Jupiter's place is within 0.1 degrees of what JPL's Horizons gives. Every world looks as large as it does from where we are.
- Each planet is met once on the way in, about one to a song or two. Neptune to Uranus is 26.4 au in six minutes. Out again there is time for the Earth and Jupiter. The most is 183 times the speed of light up to there, and 241 after Jupiter, where the ride ends on its way to Uranus.
- Moons in it: Triton; Titania, Umbriel, Miranda, Ariel, Oberon; Titan, Dione, Enceladus, Tethys, Rhea; Ganymede, Europa, Io, Callisto; Deimos; ours.
- Of 41 kick-ins in the mix, we land on 32. Of 44 falls, 32 throw us. Of 138 landings, 135 are on a measure; of 40 in Xanadu, 38. There are 46 rolls and loops.
- The view turns 9 degrees a second in the middle, 90% of the time under 22 (the sixth: 11). It is tipped more than 60 degrees for 4.8% of the ride.
- The lyrics are Ian's own texts for the 12 songs that have words, in `lyrics/`, timed by `mix/time_words.py`. Sabrosa and Shambala are instrumentals and show nothing. Where a chorus repeats the same words, the lines are pinned in `mix/line_times.py` from where the voice sets in. The times were checked against the separated voices, not by ear.
- A tiny man waves from five of the moons and from Mercury (`choose_guy()` in `space_time.gd`): a wish of a friend of Ian's.
- All tests of the ride pass: the mix in seven parts, the made-up song, Xanadu and the song without a map of its own. So do those of the display and of the host.
- Of 993 drum hits in the mix, 944 can be seen in the picture (612 of 625 on the sheet, 332 of 368 in the air). Some of the others are over the rings of Saturn, which now lie over the squares there.
- The floor is half see-through: `solid` in `sheet.gdshader` sets it. Rings, air and comet tails still end where they pass behind the floor.
- Flashing: 8 of 149,452 frames change more than a quarter of the picture, against 91 in the sixth version. All eight are at 25:52 (28%), where the drums light the squares before the Earth. The rings of Saturn and the sheet used to change places from one frame to the next; now the rings stay on top while we are over them. A drum hit also brightens the squares a little less.
- The authenticity check has begun (2026-12-24): sunlight, sky, poles, spins, colors, rings and comets are corrected. `docs/solar-system.md` says what was wrong and what is left.
- Seven Godot windows drawing at once made the graphics card drop one of them ("device lost", nvlddmkm event 153). With four the same stretch runs through. A single ride has never done it.

Space-time runs in Godot 4.8, in `canvases/`, whose `README.md` says how to run and test it. It plays a whole made-up song of 160 s. `Space-time.mp4` in this folder is that song filmed, and Git ignores it.

- It also rides the whole of Xanadu (10:40), from the events recorded for the second Rush film. `canvases/tools/map_from_film.py` makes that song folder in `build/xanadu`; the sound and the map stay out of Git. `Space-time Xanadu.mp4` in this folder is the ride filmed. Maps made by MKA Studio are still to come.
- The Xanadu map holds 2,308 notes, 1,512 drum hits and 45 big moments, and 94% of the 708 clear events that a separate listener found from 1:52 on.
- It also runs inside a Qt window, tested in `experiments/godot-window`: 60 frames a second, within 10 ms of the song on the screen. That folder's `README.md` has the numbers, how it works and what the player must still take care of.
- Ian said yes to the Xanadu ride on 2026-12-24, and then asked for the view to turn in every trick. Seven of its 28 had turned only the board; the view now goes head over heels in them: at 1:26, 2:30, 3:36, 5:07, 6:40, 7:16 and 8:44. `Space-time Xanadu.mp4` shows this; `Space-time.mp4`, the test song, was filmed before it.

### Performance

GeForce GTX 1660 Ti, 3840 x 2160, the Godot 4.8 editor program, a whole song run through without waiting for the screen, 2026-12-24, with the solar system:

| Song | Frame, middle | 99% under | Longest | Graphics | Script |
| --- | --- | --- | --- | --- | --- |
| Beastie Boys mix, 41:31, in 20 s | 6.94 ms | 8.33 ms | 19.19 ms | 6.36 ms | 0.61 ms |
| Xanadu, in 20 s | 7.36 ms | 8.44 ms | 19.63 ms | 6.80 ms | 0.45 ms |

These are of the seventh version, with the display on; Xanadu was measured before the authenticity check began. Each run had a frame of about 20 ms; the graphics card and the script took no longer than usual then, so its cause is not known. The sixth had 10.20 and 12.82 ms at the longest and was otherwise the same, but for Xanadu (6.94 ms in the middle). In the fifth, two of three Xanadu runs had one frame of 38 and 48 ms; the last run had none. The cause is not known. A frame has 16.67 ms at 60 Hz. The card slows as it warms, so compare versions turn about, in the same minutes.

Getting the mix ready takes 7 s for the flight alone and up to 12 s with every test running at once, and Xanadu about 3 s: the flight is worked out as a whole before the song begins. The player should do this while something else is shown.

## Kept

- `installer/app.ps1`: the AppId and AppUserModelID, which must never change.
- `third_party/README.md`: which libmpv build is in the ignored `third_party/libmpv`.

## On this computer

Version 0.6.0 is installed over 0.5.0, with its settings and history kept. The videos and pictures of the first version are still in this folder, ignored by Git. `BPM-backup` holds the original chapter data of the music library from before tempo tags were written. Do not delete it.
