# Sophia 0.11.0

The Windows player now builds from C17 and x64 MASM with a C++23 Qt 6 shell. CMakeLists.txt supplies the version. The external ABI 1 header and protobuf field numbers remain stable. The engine DLL is the pinned copy alongside the executable. Alternate engine_path and --engine paths no longer select a DLL. Store startup leaves unreadable and newer stores untouched, with saving disabled. No automatic corrupt-store recovery is claimed.

The reader accepts a Matroska album with a single 24-bit 96 kHz stereo FLAC stream and an embedded Studio v1 project. It checks track count and boundaries within 100 ms, UTF-8, XML structure, cover decoding and declared source tags. It does not inspect every audio frame, prove provenance, detect upsampling, or certify all lyric semantics. A standalone project belongs in Studio. Optional artwork must already be a 1000 by 1000 PNG.

## Checks on 2027-01-02

- Oberon runner Debug and Release both passed 10/10. A clean core rebuild resolved a Debug incremental link failure. CTest covers the ABI DLL, synthetic album, 15 rejected variants, retained position and restart, CLI, view models, offscreen shell and style. Studio's 19-second Cover.sofi fixture also loaded with three chapters, three maps, five lyric cues and a 5233-byte cover.
- Headless stage6_broken.py with seed 6011, 24 damaged albums and 22 synthetic maps passed after sorting and clipping cues and omitting empty city overrides. Godot drew all 17 eligible maps. No window or real audio output was used.
- Windows x64 Core i7-10700, MSVC 14.52 Release, one thread. check_text.exe scanned 8 MiB of synthetic text 64 times, 12.33 ms per pass in C and 1.74 ms in SSE2 MASM. bench_project.exe validated a 9 MiB, three-song project 12 times. Matched /O2 runs averaged 46.01 ms for C and 23.07 ms for MASM. Configure with -DSOPHIA_PORTABLE=ON to force C. SSE2 is part of the Windows x64 baseline.
- The final Debug and Release builds each passed 10/10, including the regression for reopening a paused album or changing its volume without rewriting the resume record. Final Release timings were 8.046 ms in C and 0.694 ms in MASM per 8 MiB scan, and 13.171 ms per 9 MiB project validation.
- Three synthetic 100-minute Studio-format albums passed 272 chapter checks. The scaled resume suite passed 6 resume, 8 interrupted playback, 8 interrupted load, 4 interrupted pause, 4 interrupted seek and 41 album switching checks. One of eight exits took 4.56 seconds during concurrent setup testing, over the two-second target. All 16 isolated repeats passed.
- A two-minute silent run crossed six songs with one Godot canvas, saved the finished position and closed in 0.47 seconds. An isolated installer with test registration passed clean install, reinstall, Start launch and uninstall, leaving its test document intact.
- The production installer upgraded 0.10.1 to 0.11.0 in place. The six application and engine files matched the build. The Start shortcut and AppUserModelID, .sofi registration, existing .mka default and unchanged playback database passed verification. Only one player installation remained.
- The installed player rejected all 15 malformed albums, retained playback and history and passed 12 window-close tests (slowest 0.55 seconds), startup resume, second-launch forwarding and five keyboard playback tests. The installed GUI played Studio’s Cover.sofi from start to finish using one canvas, recorded 19000 of 19000 ms as finished and closed in 0.92 seconds.
- Playback tests used silent output and isolated data. Physical audio output, actual power loss, extended listening sessions and full legacy client parity remain unverified.

## Earlier releases


# Sophia 0.10.1 · 2027-01-01

Sophia accepts only `.sofi` album filenames, case insensitive. The container and embedded cue schema are unchanged. The restriction applies to the open dialog, drops, startup, recent albums, playback, CLI commands and packer. The recent query applies the filter before the limit. Unsupported history is left in the database and previous files stay where they were. The public C ABI remains version 1 and reports an unsupported open request through its existing error response.

## Verification

- Both MSVC presets passed 10/10 via the Oberon runner, including 39 engine tests, the C ABI caller, CLI, view models, offscreen UI and style checks. This patch changes filename checks and registration. The previous release's cue decoding and rendering performance measurements are below.
- Packed a silent mixed-case .SoFi album with lyrics and cues. The Release and installed CLIs opened it and read its cues. The packer, open command and attachment command refused .mka, .strophe, .mp3, .sofi.wav, .sophia and extensionless names. Rejection left the loaded album in place.
- The isolated setup check used test IDs and extensions in the current Windows account. A clean install, second install, Start shortcut smoke test without the SDK, uninstall and preservation of a user-created file passed when run separately from packaging. The production installer upgraded 0.10.0 in place. Verified the shortcut and its AppUserModelID, installed binary hashes, unchanged database hash and .sofi as the sole registered extension. The previous .mka and .strophe associations for this player are gone. VLC remains the .mka default. Setup is unsigned.
- stage6_broken.py --seed 101 passed in a separate run. All 120 damaged albums completed without hanging or crashing. Of the 120 generated maps, all 92 accepted maps drew headlessly. An earlier 12-map trial fell below the acceptance ratio and six playback probes and the installer shortcut smoke test failed while the build disk was busy. Run these tests separately from packaging.

## Previous release

# Sophia 0.10.0 · 2027-01-01

Work in `D:\oberon\sophia` on main. The independent checkout includes the previous history. The original Titania folder still contains the ignored recordings, film work and BPM backup. The older handoff below describes that folder as it was in December 2026.

- The Windows app, CLI and canvas helper are Sophia.exe, sophia-cli.exe and canvas/SophiaCanvas.exe. The version comes from CMakeLists.txt. Run the two MSVC presets through the Oberon runner. Run installer/build.ps1 inside the Titania toolchain.
- A .sofi album uses the existing .strophe format. The [file format](docs/sophia-file.md) and [packer](mix/pack_sophia.py) use the new name. The player still reads .strophe and .mka. Keep ABI 1, the AppId, AppUserModelID and existing playback store. See [inherited code and build exceptions](docs/titania-exceptions.md).
- The reader enforces count limits during decoding and limits external cue bytes even if the file grows. The CLI rejects malformed numeric commands and checks the player queue and pending seeks before reporting settled state. A late position report after a paused jump no longer displaces the target.
- Setup upgrades Strophe or MKA Desktop in place. Preferences import on normal first launch from Strophe, falling back to MKA Desktop. The smoke test and isolated data option skip import.

## Verification

MSVC 19.52.37029, Qt 6.12, Godot 4.8, Windows x64, Core i7-10700 (16 logical processors).

- Debug 10/10 and Release 10/10, including the C caller, core, CLI, service, view model, settings migration, offscreen UI and style tests. Release Sophia.exe reports Control Flow Guard, a function ID table and CET compatibility.
- stage2_chapters.py passed 96 checks on Rush.strophe and 88 on Orb Mix.mka. The playback test measures one second after the seek completes. The 15 seeks took 156–172 ms including the CLI quiet interval. When the test timed playback from command submission, one seek delayed play by 935 ms. Startup latency under I/O load is still worth tracking.
- All seven stage3_resume.py scenarios passed at --scale 0.03 on Rush.strophe, including forced exits and 30 album switches. A stress run concurrent with compilation had exit and timing failures. Full counts, a power loss test and a new long visible playback run remain untested.
- stage6_broken.py seed 10 handled 120 damaged files without a crash or hang. Of 120 randomized maps, all 92 accepted maps drew headlessly. One valid case missed the fixed playback deadline under concurrent packaging. The repeat with a separate wait for the queued play command passed the cue cases, all three extensions, malformed CLI arguments and 12 additional trials each of damaged files and maps.
- The temporary setup used isolated IDs, file associations, install directory and shortcut under the current account. Clean install, repeat install, shortcut launch without the SDK, CLI, uninstall and preservation of a user-created file passed on repeat. The first smoke launch failed under heavy disk load. No separate Windows account was used.
- The production setup upgraded Strophe 0.9.0 in place. Verified the six player and engine files against Release, the three associations, the single shortcut and identity, a hidden Start smoke launch without development paths and an unchanged playback database hash. The installer is unsigned.

## Release performance

One Release CLI process at a time, --ao null and separate temporary stores. After open and settle, issue maps six times to the same output folder. Discard the first call. Compare with Strophe 0.9.0, then repeat in reverse order. Each number is the median of five calls in milliseconds, including writing the canvas copies. Parsed JSON output matched for every map.

| Input | Maps | Strophe, two runs | Sophia, two runs |
| --- | ---: | ---: | ---: |
| Rush.strophe, 91 minutes | 12 | 118.9 / 122.3 | 123.4 / 121.4 |
| Orb Mix.mka, 52 minutes | 1 | 42.0 / 40.3 | 42.2 / 41.3 |

The largest median difference was 4.5 ms on Rush and changed direction on reversing the order. These measurements cover cue preparation, not GPU frame timing.

## Historical notes from the Titania checkout

# Strophe, second version

Called MKA Desktop until 0.8.1. Version 0.9.0 plays a Strophe file or an MKA and shows its picture live, in the window or on the full screen: the ride through the solar system as it was filmed for the Orb Mix, or Tube City as in the Rush video. The song says which. [The vision](docs/vision.md) says what the second version is, the rules it follows and what is still open. The program that makes the cue data is `D:\titania\mka-studio`; it does not write this player's cues yet.

## The player

- `Orb Mix.mka` in this folder is the album to try it with: 52 minutes, nine tracks, with its cues. `Xanadu with cues.mka` has the plainer ride, without a line of the bass. Git ignores both, as they hold recordings.
- New in 0.9.0:
  - The app is named Strophe. The AppId, the AppUserModelID, the install folder (`Programs\MKA Desktop`) and the data folder (`%LOCALAPPDATA%\Titania\MKA Desktop`) keep the old name. The settings are copied once from the old name in the registry (`app/main.cpp`), and Setup takes away the old Start entry and program (`installer/strophe.iss`).
  - The file type `.strophe`: the music, timed lyrics and cues in one Matroska file (`docs/strophe-file.md`, `mix/pack_strophe.py`). `Rush.strophe` in this folder has twelve songs, 91 minutes; Git ignores it. MKA Studio does not write such files yet.
  - The picture of the next song is made ready while the present one plays (`next` in `canvases/host.gd`). It is there 17 to 35 ms after the song begins; before, it took 0.5 s for YYZ, 1.8 s for 2112 and 6.3 s for the Orb Mix. While it is made, the frames of the present song stay at 16.7 ms in the middle, 20 ms at most.
  - Broken cues: `core/src/maps.c` puts the times in order and into the song, and says plainly why it refuses a file. The canvases stand routes with unknown worlds, songs of a few seconds and single rows. A picture that is not ready after three minutes is given up. `tests/stage6_broken.py GODOT --seed N` tries 25 wrong cue files, damaged Strophe files and 120 made-up maps in the canvases, in about a minute and a half. Seeds 1, 2 and 3 pass. Seven real songs are drawn as before, compared by the camera at 60 moments each.
  - Memory of the canvas over 72 changes of song: 1.54 GB at first, 1.58 GB at the end, with the same number of handles.
  - Tested: 10 of 10 in Debug and Release; all canvas tests but the theremin and the Orb and Beastie rides; `stage2_chapters.py` (85 checks) and all parts of `stage3_resume.py` with `Rush.strophe`. Installed over 0.8.1: the settings came along, `.strophe` opens the app, and `stage5_window.py` passes against it (12 closings, at most 0.20 s).
  - Long play: `Rush.strophe` in the real window for 43 minutes, with four changes of song, then stopped by hand. The player stayed at 76 to 78 MB and the canvas at 2.0 to 2.2 GB, with the same number of handles, and each new song's picture was there half a second after it began. `tests/stage7_long.py` does this and can play an album to its end; that has not been done.
- New in 0.8.1: a song can say how fast it goes round the tube (`spin`), as Cygnus X-1 does from 8:13 to 9:10. With it the way round the tube is that of the video all through the song. 0.8.0 plays the new `Cygnus X-1.mka` without the spin. Tested: 10 of 10 in Debug and Release, all canvas tests but the theremin and the Orb and Beastie mixes, and flashing in the changed part (at most 12% of the picture). Installed over 0.8.0 and launched from Start; `stage5_window.py` passes against it (24 closings, at most 0.23 s).
- New in 0.8.0: a song names its canvas in its map, and Tube City is the second one (`canvases/tube_city`, `docs/strophe-file.md`). `Tom Sawyer.mka` in this folder is the song to try it with; Git ignores it. It is made with:

  ```powershell
  uv run --no-project --with numpy --with scipy python mix/make_tube_city.py D:/rush-mix-viz F:/rush-playlist-work/songs tomsawyer build/tube-city/tomsawyer 124.4-125.6 133.9-135.1
  uv run --no-project --with numpy python canvases/tools/add_sound.py build/tube-city/tomsawyer
  python mix/pack_strophe.py "Tom Sawyer.mka" build/tube-city/tomsawyer --tracks "Tom Sawyer tracklist.txt"
  ```

- The video's other ten Tube City songs lie beside it as MKAs since 2026-12-27: 2112, By-Tor and the Snow Dog, Cygnus X-1, Distant Early Warning, Marathon, Red Barchetta, Subdivisions, The Spirit of Radio, Working Man and YYZ. They are made in the same way, with a tracklist of one line. After FILM and SONGS come the name, the folder and where the light is held back besides the places of the video:

  ```text
  2112         222.9-225.1 228.9-230.1 302.9-304.1 775.9-777.1 863.9-865.1
  barchetta
  bytor        234.4-235.6 244.4-245.6
  cygnus
  marathon
  spirit       170.4-171.6
  subdivisions 220.4-221.6 228.9-230.1 266.4-267.6
  warning      82.9-84.1 159.9-161.6 200.9-202.1 223.9-226.6 262.9-266.6
  workingman   186.4-187.6
  yyz          223.9-225.1
  ```

  By the rule of the broadcasters none passes a quarter of the picture anywhere; several come up to it. All ten pass `test_tube_city.gd`, and each was played for some seconds in the installed player. Against the video's numbers, every two seconds: height, look, chambers, big moments and the place round the tube are the same. Some notes light up on the other side, and some openings lie elsewhere. The video's first three songs (Territories, Xanadu, The Big Money) were made by older programs and are not among them.
- Tube City held against the numbers the video recorded for Tom Sawyer, at 491 moments: way, speed, height, look, chambers and big moments are the same. How strongly the light follows the loudness is close but not the same (it correlates at 0.82 to 0.97), as the player works from the frequency bars and the video measured the recording and its separated bass. Side by side at 14 moments the pictures are alike; the greatest difference is at 2:55, where the waves of the wall stand elsewhere. Not taken over: the camera that comes from the song before, and the next song's mouth at the end. The blur of speed is worked out along the tube only.
- Flashing in Tom Sawyer by the rule of the broadcasters (three flashes in a second, a tenth of full light): at most 24% of the picture, after the light is held back at 2:04 and 2:14; a quarter is the limit. By the stricter rule used for the ride, a change within 4 frames, many single beats pass a quarter, up to about half. The video has the same beats. Xanadu and the test song, shown in Tube City without anything held back, reach 18% and 7% by the first rule.
- Tube City in 4K, 2026-12-27, GTX 1660 Ti, turn about with Xanadu in the solar system: a frame 10.0 ms in the middle and 11.1 at 99% (Xanadu 7.1 and 8.3), graphics 9.4 and 10.5, script 0.2 and 0.3. A song is laid out in 0.2 to 0.6 s, a mix of 53 minutes in 2.6 s.
- Tested for 0.8.0: 10 of 10 in Debug and Release; the canvas tests, with the new `test_tube_city.gd` and a change from one canvas to the other and back in `test_host.py`. Not run: the theremin, which did not change, and the ride over the Orb and Beastie mixes. `Tom Sawyer.mka` and Xanadu were played in the installed copy; `stage5_window.py` passes against it (24 closings, at most 0.22 s).
- From 0.7.0: the cue file holds all that the filmed ride needs (`docs/strophe-file.md`), and the canvas paints the way from it (`canvases/space_time/music_way.gd`). Before, that took 190 MB of prepared files that only the films could read. The Orb Mix takes 9.4 MB. It is made with:

  ```powershell
  uv run --with numpy --with scipy python mix/make_orb_ride.py build/orb/whole build/orb/mix/stems build/orb/player build/orb/words-shown
  uv run --no-project --with numpy python canvases/tools/add_sound.py build/orb/player
  python mix/pack_strophe.py "Orb Mix.mka" build/orb/player --tracks "Orb Mix tracklist.txt"
  ```

- Held against the film's own code at 30 moments over the whole mix, 2026-12-27: at 29 of them at most 0.56% of the picture differs, most of it at the edges of squares and of the lifted ground. At 0:15 it is 2.0%, as the beats now lie evenly between their times where the beat has not begun. The flight, the worlds and the words are the same.
- A long mix is laid out on a thread of its own while the window answers: 6 to 9 s for the Orb Mix, during which the music plays and the picture is said to be on its way. In 0.6.0 the player would have ended the canvas after 6 s. The canvas says `working` every second meanwhile, and the player waits as long as it does.
- Tested for 0.7.0 on 2026-12-27: 10 of 10 in Debug and Release; all tests of the canvases, those of the theremin after the release; the ride over the whole mix in six parts; `stage5_window.py` against the installed copy (24 closings, at most 0.25 s; it needs `--app` with the installed program, as the one in `build` finds Qt only inside the toolchain). Installed over 0.6.0 and launched from Start, with its history kept.
- Setup is 273 MB, 81 MB before: the maps of Mercury, the Earth, the Moon and Mars are 45 MB each, as the films in 4K need them.
- The playback, resume and interface code came back from commit `ba4fff2` without the tunnel, tempo and camera parts. New are the song clock (`core/src/player.c`), the reading of cues (`maps.c`) and the canvas program's keeper (`services/`).
- Tried by hand on 2026-12-24 with 0.6.0: full screen and back, pause, an album of two songs with a cue map each, a canvas killed while playing (a new one after 2.4 s), closing (nothing left running), and the installed copy from Start.
- `tests/stage2_chapters.py`, `stage3_resume.py` and `stage5_window.py` pass: chapters, resume after a kill, exits, closing the window, the space bar. They need albums of an hour or more, given by their full paths. The window closes within 0.24 s. Give the paths with backslashes. Stages 2 and 3 were not run again for 0.7.0 and 0.8.0.
- The canvas program comes to the front when it opens. `Canvas::keepKeys` keeps the keyboard with the player; `stage5_window.py` fails without it.
- Not tried: a real double-click on the picture, two screens with different scaling, more than 43 minutes of play at a stretch.
- Picture against sound: 21 ms early, `experiments/live-sync`.
- Playing Xanadu, the canvas takes 6 to 13% of one processor core and the player under 1%; the Orb Mix 27% and 1%, and 1.1 GB of memory. Paused, the canvas takes about 1%.

## Canvases

**The second version of the ride** is built as `docs/orb-ride-2.md` plans it; `Orb-ride-2-sample.mp4` in this folder shows 94 seconds of it (18:24 to 19:22 and 38:16 to 38:52). The film was made with the code of commit `6c6c76d`, and its song folder `build/orb/second` can be read only by that; the code since then reads `build/orb/player`. Checked on 2026-12-25: all tests pass, over the whole mix in three parts; the music painted on the ground is the same, byte for byte, as in the first version. Laying out the whole ride takes 11.3 s, 7.6 s before. The 135 lines of words come from Ian's subtitles, each timed to the voice; `docs/orb-ride-2.md` says how.

Ian saw the samples and said on 2026-12-25 to film the whole. It has a thin frame round the picture, and the music runs through the darker strip outside it (`"frame"` and `"running"` in `show.json`, from `mix/orb_route.json`). It was filmed into `Orb-ride-2-whole.mp4` (17.0 GB), on a hidden desktop so that the black windows come up in nobody's way:

```powershell
python canvases/tools/quiet.py python canvases/tools/film.py GODOT build/orb/second Orb-ride-2-whole.mp4 --to=3131 --crf=20 --keep=build/orb/film-second-4k
```

Checked from start to end on 2026-12-26: 187,860 frames of 187,860, sound off by 0.0 ms at five places, no lone jumps. Up to 35% of the picture changes within 1/15 s, at 19:06; there and at 4:02 and 30:28 the view turns close over the wireframe, and nothing flashes.

**The first version in 4K**, `Orb-ride-whole.mp4` (18.5 GB, 6 h 22 min to film), checked from start to end on 2026-12-25: 187,860 frames of 187,860, sound off by 0.0 ms at five places, no lone jumps. Up to 36% of the picture changes within 1/15 s, at 19:06, where the picture turns; it does not flash.

After seeing `Orb-rough.mp4` on 2026-12-25 Ian found it a step back: we and the planet both stand still, and the contours, the gravity driving and the science of the ride were gone. So the ride through the wells is back, with the music of the Orb Mix painted on its ground. Ian found the 95 second sample (`Orb-ride.mp4`) "pretty solid" the same day and asked for the whole mix. The fire had to follow the bass "in a predictable way": now it does so by one rule from beginning to end. `canvases/README.md`, "The music on our way", says how it works, `mix/orb_route.json` when we are where. `Orb-ride-small.mp4` is all of it, small. `Orb-ride-whole.mp4` is the same in 4K; its filming began on 2026-12-25 and goes on where it was if it is stopped and the last line is run again. Git ignores the films. They are made with:

```powershell
uv run --with numpy --with scipy python mix/make_orb_ride.py build/orb/whole build/orb/mix/stems build/orb/full
uv run --no-project --with numpy python canvases/tools/add_sound.py build/orb/full
python canvases/tools/film.py GODOT build/orb/full Orb-ride-whole.mp4 --to=3131 --crf=20 --keep=build/orb/film-full-4k
```

Checked on the map: the whole ride passes `test_space_time.gd -- mix FOLDER FROM TO`; where the bass is clear (1,528 s) the fire is on its note 95.3% of the time and an octave off 4.1%, and it steps with it (0 ms, 90% within 20 ms). The octave is worst about 25:20, 71% right there. The small film has 93,930 frames, its sound is 0.0 ms off at five places, and there are no lone jumps. In some rolls up to 36% of the picture changes within a fifteenth of a second (19:06), because the Milky Way and the ground sweep past; the light of the whole picture changes by 5 of 255 at most then. In 4K a frame takes 6.94 ms in the middle, 8.33 (99%), 11.16 at most; the graphics 6.60 and 8.12, the script 2.22 and 2.78 (GTX 1660 Ti, 8,692 frames).

Before that, the whole Orb Mix was laid out as one flight of Voyager 2, and filmed small for Ian to judge: `Orb-rough.mp4` in this folder, 52:11, 1280x720, 30 frames a second, 1.4 GB; Git ignores it. The plan and what is left are in `docs/orb-mix.md`. It is made with:

```powershell
uv run --with numpy --with scipy python mix/make_orb.py build/orb/mix/stems "D:/..Video/Orb Mix.wav" build/voyager build/orb/whole
python canvases/tools/film.py GODOT build/orb/whole Orb-rough.mp4 --canvas=theremin --to=3131 --size=1280x720 --rate=30 --crf=23 --keep=build/orb/film-rough
```

- The stems, 27 pieces of 120 s, come from `build/orb/mix/split.py`: about 27 minutes on the processor. The layout takes about 40 s when only the look or the flight changed; a part whose hearing changed is heard again. The film took 22 minutes.
- Checked on the film (`build/orb/mix/check_film.py`): 93,930 frames, sound 0.0 ms off at three places, no lone jumps, at most 20% of the picture changes within two frames (49:13). Each square strikes at the moment its own drum was heard, not on the grid. In the film the lights come 33 to 60 ms after the sound in the 15 of 35 stretches of 40 s where the match with the full mix is clear; a frame is 33 ms here. On the way to Jupiter and at Jupiter it is too weak to tell.
- In 4K a frame takes 3.19 ms in the middle and 5.00 (99%); the graphics 2.85 and 4.92, the script 0.30 and 0.73 (GTX 1660 Ti, 13,396 frames over the whole mix). One frame took 138.5 ms; a run before the second half had its lights had none over 6.25. Why is not known.
- The keys of the stand (`main.gd`) are off while it takes pictures, measures or films. The space key in its window could start the clock again and spoil a picture.

After watching songs 1 to 5 of the mix on 2026-12-25 Ian found them boring, and the ride wrong for this music: the rendering was stopped after song 9. The ride is a picture of the solar system without a use yet, and the mix waits for a picture of its own. Show a short sample before filming hours.

Ian then asked for a simple short that looks like the display of a journey from the Earth to Neptune. It is `Voyager.mp4` in this folder: the flight of Voyager 2, 64 seconds, 4K, no sound. He then had everything taken out of the display that is not strictly necessary: it shows the planet, its distance and the speed. `canvases/README.md` says what in it is true. To watch it live, add `-- --canvas=voyager` to Godot; to film it: `python canvases/tools/film.py GODOT build/voyager Voyager.mp4 --canvas=voyager --to=64 --crf=18 --keep=build/film-voyager-3`. In 4K a frame takes 6.94 ms in the middle, 8.84 (99%), 10.88 at most; the graphics 1.95 and 7.03, the script 0.10 (GTX 1660 Ti, 2,167 frames over the whole flight).

On 2026-12-25 Ian changed the music from the Beastie Boys mix to the Orb Mix (`D:\..Video\Orb Mix.wav`, 52:12, read only), and asked for what the Rush video had: a strong anchor that scrolls at the tempo, squares that light up on their own cues, and the surroundings played like a theremin. `Orb-sample.mp4` in this folder is a sample of that, 18:17 to 19:36 of the mix, 4K with sound; Git ignores it. `canvases/README.md`, "Space-time as a theremin", says how it works. Tempo there: 117.69, steady to within 30 ms. The lights are 4 to 17 ms behind the sound, by stretches of 8 s. At most 13.3% of the picture changes within four frames. It was made with `canvases/tools/make_theremin.py`, which `mix/make_orb.py` replaces (in Git at `fd40295`):

```powershell
uv run --with numpy --with scipy --with soundfile python canvases/tools/make_theremin.py build/orb/stems.npz build/orb/part.wav build/voyager build/orb/song --first=1085 --zero=1110.86 --beat=0.509814 --bars=39 --lead=7
```

`Orb-sample-2.mp4` is the second sample, 30:16 to 31:35 of the mix, on the long way to Uranus; Ian asked for it on 2026-12-25. Its stems come from `build/orb/split.py build/orb/u`. The song folder of the first sample is now `build/orb/saturn`. Its lights are 17 to 21 ms behind the sound up to 0:46; after that, and for the ridges of the tune, this was not measured. At most 11.7% of the picture changes within four frames. It was made with:

```powershell
uv run --with numpy --with scipy --with soundfile python canvases/tools/make_theremin.py build/orb/u/stems.npz build/orb/u/part.wav build/voyager build/orb/uranus --place=uranus --first=1790 --zero=1815.96 --beat=0.521853 --bars=38 --lead=0
```

`Orb-sample-3.mp4` is the third, 11:21 to 12:41 of the mix, at Jupiter; Ian asked for it on 2026-12-25. The squares of each drum are within 12 ms of that drum alone (`build/orb/sync2.py`); against the whole mix nothing can be measured there, as these drums are so deep. At most 13.3% of the picture changes within four frames. It was made with:

```powershell
uv run --with numpy --with scipy --with soundfile python canvases/tools/make_theremin.py build/orb/j/stems.npz build/orb/j/part.wav build/voyager build/orb/jupiter --place=jupiter --first=665 --zero=706.017 --beat=0.435319 --bars=46 --lead=14
```

On 2026-12-24 Ian asked for Space-time to be the solar system itself. That is built: `canvases/README.md` says what is true in it and what is not. The two films in this folder show the ride from before that.

The journey through the Beastie Boys mix is built, from Neptune to the Sun and out again: `docs/solar-system.md`. `Beastie-Boys-Mix.wav` in this folder is the new mix, `Solar-system.jpg` a sheet of pictures along the way; Git ignores both. To watch it, with the song folder made as `mix/README.md` says:

```powershell
& "$env:LOCALAPPDATA\Programs\Godot-4.8-TubeCity\Godot_v4.8-stable_win64.exe" --path D:\titania\mka-desktop\canvases -- --song=D:/titania/mka-desktop/build/beasties/song
```

- The installed player has this ride, but no album has been packed with it. `mix/pack_strophe.py` can do that.
- This is the thirteenth version of the ride, made on 2026-12-24: only the wireframe of space-time, the Sun, the planets with their rings and moons, the stars and the Milky Way. After seeing two songs filmed, Ian had everything else taken out: the squares of light, dust, comets, rocks, Van Allen belts and the man on the moons. The drums light the lines of the wireframe ahead of us, and nothing else answers the music. The twelfth version, with the squares in patterns, is in Git at `23fb3f1`; the scripts that heard who was on, up to `4e4b3d8`.
- The planets and moons stand where JPL's Horizons puts them at noon on 24 December 2026 (`canvases/space_time/journey.gd`). Every world is passed at about the same height, 20,000 km (`HEIGHT` in `solar.gd`), so they look as large against each other as they are. Before, small ones were passed much nearer. Checked on 2026-12-24 against orbits, sizes and moon distances written down apart from the code (`build/drawn.py`): the ways between the planets agree to 0.01 au, and each world is drawn as large as it looks from there, within 4% in the middle.
- We come from the heliopause at 120 au and go back out to it. The most is 1,460 times the speed of light. Neptune to Uranus is 26.4 au in six and a half minutes. Each planet is met once on the way in; on the way out the Earth and Jupiter.
- Moons in it: Triton; Titania, Oberon; Titan, Rhea; Ganymede, Callisto, Europa, Io; ours. `order_moons()` keeps their planet out of our way.
- How the wireframe answers the drums and the drama: `canvases/README.md`, "How Space-time answers a song".
- Of 41 kick-ins in the mix, we land on 32. Of 44 falls, 32 throw us. Of 138 landings, 135 are on a measure; of 40 in Xanadu, 38. There are 46 rolls and loops.
- The view turns 10 degrees a second in the middle, 90% of the time under 22. It is tipped more than 60 degrees for 4.8% of the ride. The planets are in the picture for 61 to 92% of the time we are at them, the moons for 46 to 59%. The eyes are 950 above the sheet, not 360, or the outer columns would lie behind the slope.
- The picture shows no words and no figures.
- `mix/film_mix.py` films the mix in 4K, 60 frames a second, one video for each song, `Space-time 01 ....mp4` and so on in this folder, and puts the whole together if there is room on the disk. Git ignores them. It goes on where it was if it is stopped. Fifteen seconds take a little under two minutes, so the whole mix about five hours.
- All tests of the ride pass: the mix in seven parts, the made-up song, Xanadu and the song without a map of its own. So do those of the journey and of the host.
- The beats light 4.2% of the picture in the middle, thin lines and not whole squares. Of 1,190 moments, one every two seconds, 198 show less than 0.5%: in loops, on the way to the rings of Saturn, and where no drum plays. After that count the bass was made to strike as the kick does where there are no drums, above all in the opening of The Sound of Science, 8:27 to 9:34, which runs on a bass riff. Songs 1 to 3 were filmed before that; in song 2 it would show for some ten seconds.
- The floor is half see-through near us (`solid` in `sheet.gdshader`), and far off only its lines are left. Before, its far edge cut through the Sun and the Milky Way.
- Flashing: none of 149,452 frames changes more than a quarter of the picture. The twelfth version had 2. After that check only the notes and the rings of Saturn were changed, and those stretches were checked again.
- The authenticity check has begun (2026-12-24): sunlight, sky, poles, spins, colors and rings are corrected. `docs/solar-system.md` says what was wrong and what is left.
- Seven Godot windows drawing at once made the graphics card drop one of them ("device lost", nvlddmkm event 153). With four the same stretch runs through. A single ride has never done it.

Space-time runs in Godot 4.8, in `canvases/`, whose `README.md` says how to run and test it. It plays a whole made-up song of 160 s. `Space-time.mp4` in this folder is that song filmed, and Git ignores it.

- It also rides the whole of Xanadu (10:40), from the events recorded for the second Rush film. `canvases/tools/map_from_film.py` makes that song folder in `build/xanadu`; the sound and the map stay out of Git. Ian deleted the film of an early version of it. Maps made by MKA Studio are still to come.
- The Xanadu map holds 2,308 notes, 1,512 drum hits and 45 big moments, and 94% of the 708 clear events that a separate listener found from 1:52 on.
- It also runs inside a Qt window, tested in `experiments/godot-window`: 60 frames a second, within 10 ms of the song on the screen. That folder's `README.md` has the numbers, how it works and what the player must still take care of.
- Ian said yes to the Xanadu ride on 2026-12-24, and then asked for the view to turn in every trick. Seven of its 28 had turned only the board; the view now goes head over heels in them: at 1:26, 2:30, 3:36, 5:07, 6:40, 7:16 and 8:44. `Space-time.mp4`, the test song, was filmed before that.

### Performance

GeForce GTX 1660 Ti, 3840 x 2160, the Godot 4.8 editor program, a whole song run through without waiting for the screen, 2026-12-24, with the solar system:

| Song | Frame, middle | 99% under | Longest | Graphics | Script |
| --- | --- | --- | --- | --- | --- |
| Beastie Boys mix, 41:31, in 20 s | 6.67 ms | 7.14 ms | 7.84 ms | 5.84 ms | 0.72 ms |
| Xanadu, in 20 s | 6.67 ms | 7.41 ms | 8.23 ms | 5.93 ms | 0.63 ms |

These are of the thirteenth version. The twelfth took 6.67 and 7.14 ms in the middle. A frame has 16.67 ms at 60 Hz. The card slows as it warms, so compare versions turn about, in the same minutes.

The Orb Mix as painted from its cues, against the film's code, turn about on 2026-12-27, 52 minutes in 20 s, in 4K:

| Code | Frame, middle | 99% under | Longest | Graphics | Script |
| --- | --- | --- | --- | --- | --- |
| Film | 8.33 ms | 9.38 ms | 14.28 ms | 7.23 ms | 2.42 ms |
| 0.7.0 | 8.33 ms | 11.11 ms | 15.06 ms | 7.39 ms | 3.07 ms |

Run through this fast, it paints new beats in almost every frame. Played, it paints four beats at a time, about every two seconds: 2.1 ms, 4.4 at most.

Getting the Beastie Boys mix ready takes 7 s for the flight alone and up to 12 s with every test running at once, and Xanadu about 3 s: the flight is worked out as a whole before the song begins. The player does this while the music already plays.

## Kept

- `installer/app.ps1`: the AppId and AppUserModelID, which must never change.
- `third_party/README.md`: which libmpv build is in the ignored `third_party/libmpv`.

## On this computer

Version 0.7.0 is installed over 0.6.0, with its settings and history kept. The repository is https://github.com/ianrastall/mka-desktop; each version is a tag and a release with its Setup. The videos and pictures of the first version are still in this folder, ignored by Git. `BPM-backup` holds the original chapter data of the music library from before tempo tags were written. Do not delete it.
