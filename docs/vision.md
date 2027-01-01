# Sophia (formerly Strophe and MKA Desktop), second version

Status: first draft, 2026-12-23. Ian's decisions are marked **Decided**. Everything marked *Proposed* still needs a yes.

This is the second version of the MKA Desktop idea, not another version of the Rush Mix video. The video work (`D:\rush-mix-viz`, 21 and 22 December 2026) is where the idea was worked out in full. This document carries over what it taught.

## What it is

**Decided**

- A music player whose picture is driven by Sophia albums (.sofi). Those files carry timed lyrics (LRC) and cue data, and the player reads both.
- Two repositories. This one is the player and its visualizer. The second, MKA Studio (`D:\titania\mka-studio`), holds the data, the method and the software that makes such files, including the way in for a person's own LLM.
- Someone who watches the Rush Mix and wants to do the same with their music should be able to.
- It stays a Titania application: a C++ shell over a Rust core, joined by a C interface, in MVVM layers. See [Structure](#structure).
- **At least five new wireframe canvases, besides Tube City, are planned and then built.** This is a step of its own, set out under [Canvases](#canvases).
- One wireframe shape is not enough. There will be more than one canvas for an LLM to paint on, using Godot.
- The first version's code is cleared. Its history stays in Git.

## Why the first version fell short

It listened while it played and reacted. The video did the opposite: it knew the whole song first. Three things in the video cannot be done by reacting:

- A light has to start before its note. In the video a big moment sets off a ring 1.15 s early, and notes light in the chamber ahead, 2 to 5 km down the tube.
- Speed is a level that depends on what comes later. A rise only counts if it lasts at least 34 s, and a fall only if the song stays low for at least 16 s.
- Drums, guitar and voice have to be separated before they can be told apart. Version 0.3.0's live detector could not identify instruments reliably.

So the analysis happens once, ahead of time, and travels with the music.

It also misread Tube City. The point was that the network can be *lit in sections*, so that it can feel like a wormhole and not only like a science fiction driving game. Version 0.5.0 took that to mean one endless warp tunnel and removed the network. Tube City's geometry and lighting are the asset. They are to be built on, not replaced.

## Structure

**Decided:** C++ shell, Rust core, C interface, MVVM. In the terms of `design-specs/stack.md`:

| Layer | Language | Work in this app |
| --- | --- | --- |
| `core` | Rust | Playback state, MKA reading, cue file and lyrics parsing, the clock, and "what is happening now and next" for a canvas |
| `core/include/mkaplayer/core.h` | C | The interface the view models call, in process |
| `core_c` | C | The versioned interface for other programs |
| `viewmodels` | C++, Qt Core and Gui | State and commands: album, track, lyrics, chosen canvas |
| `app` | C++, Qt Widgets | Windows, panels and the area the canvas draws in |
| Canvases | Godot | Drawing only. No playback, no file reading and no analysis |

Cue files come from strangers, so parsing them in Rust also suits the standard's reason for choosing it.

## The map and the score

*Proposed.* The video's data falls into two kinds, and keeping them apart is what makes several canvases possible.

| | Map | Score |
| --- | --- | --- |
| Says | What is in the music | What the picture does about it |
| Holds | Beats, measures, sections, drum hits, notes, voice, intensity | Speed levels, looks, tints, camera height, turns, big moments |
| Depends on the canvas | No | Yes |
| Made by | Analysis, then corrected | Rules, an LLM, or a person |
| Needed | Yes | No. The canvas has default rules |

The default rules are realistic. Eleven of the fourteen songs in the mix were made by one program from their maps. The main thing written by hand for each was its colors, wall patterns and tints (`songs\looks.py`). Ian has not yet given a verdict on those eleven.

### What the map holds

These are the kinds of cue the video used, with the counts for Tom Sawyer to show the scale.

| Cue | Fields | Tom Sawyer |
| --- | --- | ---: |
| Eighth notes | Time, as played, so tempo can drift | 1,604 |
| Measures | First eighth note; any length, so 7/8 works | 179 |
| Sections | Start, end, intensity 0 to 1, voice or not, which sections are alike | 16 |
| Drum hits | Time, strength, kind: kick, snare, fill, crash | 1,147 |
| Chords and riff notes | Time, strength, pitch | 885 |
| Other notes | Time, length, pitch, loudness | 1,686 |
| Big moments | Time, strength | 24 |

The video did not store guitar and synth as separate instruments: they share one separated track. Ian wants peaks marked for guitar, synth and voice, so the map needs an instrument field that the video's data does not have.

### Where it is stored

**Decided** (Ian, 2026-12-27, updated 2027-01-01). One file holds the music, timed lyrics and cues. Strophe 0.9.0 called it .strophe. Sophia calls it `.sofi`, and the app is named Sophia too: [sophia-file.md](sophia-file.md).

Built in 0.9.0. Inside it is Matroska, so other players that read Matroska can play the sound. The lyrics are an LRC, as MKA Studio exports it, timed from the start of the recording, and a file may leave them out. As of 0.10.1 Sophia opens and creates only .sofi albums (Ian, 2027-01-01). This replaces the earlier proposal, in which the cue file was the new type.

- The cues record which audio they were made from. Cues fit one recording only: the mix uses songs at 1.04 to 1.09 times album speed, and album cues would drift off within seconds.
- *Proposed:* neither program supplies music. A person brings albums they already have, and lyrics are optional: the picture works from the cues alone.
- Sharing cue files without the music lets people pass their work on without passing on the recording. Lyrics have the same rights problem, so a shared cue file leaves them out.
- A cue file is data only, never code. It names a canvas; the canvas is installed separately. Opening someone's music must not run their program.

## Two parts: the wireframes and the films

Ian, 2026-12-25: all of the work on wireframes, with the player, is the first part of the process. The other part is the more intensively detailed and controlled MP4s that Ian puts up on YouTube.

| | Wireframes and player | Films |
| --- | --- | --- |
| Plays | Any song that has cues, live | One piece of music, chosen for it |
| Driven by | Fixed rules | The same rules, then worked over section by section |
| Must | Be stable and quick | Be right in every moment |

*Proposed:* a film starts from a finished wireframe. What serves any song goes back into the wireframe and the player. What belongs to one film, such as the narration in O.O.B.E., stays with that film. This is the split between map and score below.

The next film after the Orb ride is the Beastie Boys mix as a 2D role-playing game of the 1990s, played straight: `docs/beastie-boys.md`.

## Two steps for each wireframe

Ian, 2026-12-25: a wireframe takes two steps. First it is made, with a film, and changes by the minute. Then it is consolidated: what it can do goes into the player and is hardened.

| Run | Step one, made | Step two, in the player |
| --- | --- | --- |
| 1. Tube City | Yes, in the Rush Mix video | Yes, since 0.8.0: the look and the ride of the video's last eleven songs |
| 2. The solar system | Yes: [orb-ride-2.md](orb-ride-2.md) | Yes, since 0.7.0: the second version, as filmed |
| 3. Clouds, the jet in the storm | Ideas in [clouds.md](clouds.md) | |

*Proposed* for step two of the second run:

1. The player shows the ride as filmed. Done in 0.7.0: the cue file holds the line of the bass, the ground, the colors and what is written over the picture ([sophia-file.md](sophia-file.md)).
2. A song can say which canvas it wants. Done in 0.8.0: `canvas` in its map.
3. What hears the music (`canvases/tools/hear.py`, `mix/make_orb_ride.py`) moves to MKA Studio and works for any song, not for one mix.
4. Hardening: broken and foreign cue files, long play, two screens, the start of the next song without a gap, speed measured again, then the installer.
5. Tube City becomes a canvas by the same way in. Done in 0.8.0: [canvases/README.md](../canvases/README.md).

## Canvases

Decided by Ian on 2026-12-23: at least five new wireframe maps to use as canvases, on top of Tube City. Planning them comes before making them.

1. **Plan.** Drafted: eight canvases in [canvases.md](canvases.md), drawn and moving in `Canvases.html`. Two are Ian's: a massive being skating on space-time, and a jet in the clouds. Ian chooses which to build, starting with Space-time.
2. **Test.** Done on 2026-12-24 with Space-time: it works (`experiments/godot-window`).
3. **Make.** One at a time. Each plays the same map as Tube City without changes to the map, and is judged on a whole song.

*Proposed:* the canvases differ in kind, not only in color or outline. The rules below apply to all of them, and lighting a canvas in sections matters as much as its shape.

## Rules from the video

Ian's verdicts over the two days, with later ones replacing earlier ones. They apply to every canvas unless marked Tube City.

### Cues

1. Cues are instruments being played. Birds, wind and water on a recording are not cues.
2. Every drum fill, synth sweep and guitar entry needs an answer in the picture. Quiet synth and percussion count as much as loud guitar.
3. The guitar matters most in a rock song. Each note in a loud part is an event, not only its entry. Rhythm is the structure and synths are flourishes. While the guitar plays, everything else steps back.
4. Settle when the song settles. Judge by the contrast between cues and calm, not by the number of cues.
5. No flashing on regular beats. Lights are held back where over a quarter of the picture would flash.
6. When a part returns, compare it bar by bar with its first appearance before scoring it.
7. Check coverage by measurement. List the events in the full mix, then count how many have a light. Do this before showing Ian anything.

### Speed and movement

1. Speed is a held level. It steps up when something kicks in and stays there. It falls only when the song truly mellows for a while. No fits and starts, and no zoom that springs back.
2. The speed step lands with the big part, not after it.
3. Intensity must read as speed. Lights come toward us and never race away.
4. Never sway back and forth. Slide one way and keep going. Spin only when the song calls for it, and gradually.
5. A lyric that names a movement makes the ride move that way ("round and round").
6. No stretch may go static. A long song needs new speed, height and movement in its last third.
7. The camera does the moves: acrobatics that come from the flight itself, never skate tricks. There is never a person or a vehicle in the picture. Everything is vast, and we cross it at massive speed (Ian, 2026-12-24).
8. The surface plays the sound: a beat lights its lines well ahead of us and comes towards us, never only as we cross it. In Space-time the wireframe alone does this, and nothing else in the picture answers the music (Ian, 2026-12-24).
9. The movement must not disorient: the view stays steady, and rolls and loops are kept for big moments (Ian, 2026-12-24).
10. The ride follows the drama of the song. Where nothing happens in the music, nothing happens in the picture (Ian, 2026-12-24).
11. The planets are the stars of the ride. Small bodies only fill in between them (Ian, 2026-12-24).

### Light and color

1. Light contained areas well ahead, and let them fade before they reach us. Whole strips lighting up from the camera to the horizon read as a wash.
2. When the music really shifts, the overall tint changes.
3. Each song has its own look. Never the same run repeated.
4. Begin dark and let the song burst into light, in stages if the music does.

### Tube City

1. It must feel massive: 1,600 m across.
2. A round chamber is one measure, and that measure's notes hit inside it. Ian loves this.
3. Kick is a bar across the road, snare a riveted hoop, crash a white ring. Fills are plates stepping one way around the tube, so a roll is a spiral, and each plate lights in its own color when its beat hits.
4. Trusses stand outside the riding surface and never block a lane.
5. An opened tube is a circle, not a star or petals.
6. The network is there to be lit in sections. No forks, ramps or jumps as drama: they read as a game.

### What stays out of the picture

1. No story, setting, characters or built-in reason. "If it's viz, it's viz. Not a world." One exception, by Ian on 2026-12-24: Space-time is the solar system itself.
2. No display and no words in the picture. On 2026-12-24 Space-time had both for a while; Ian took the words out because they made the ride too literal, and then the display: "We first must do without the HUD, period."
3. Frequency bars along the bottom, at 60% opacity, are wanted.

### Way of working

1. Build on what was approved. Starting over from nothing lost days of careful design.
2. Work section by section and keep every script.

## The second repository

MKA Studio, created 2026-12-23 at `D:\titania\mka-studio`. *Proposed scope:*

1. **Lyrics.** Plain text without times, to SRT, to LRC. `D:\GitHub\MediaLab\LyricsLab` already aligns official lyrics to a transcript, flags doubtful lines and writes both formats. It is C# and WPF, so its method carries over and its interface does not.
2. **Cues.** Separate the instruments, find beats, measures, drums, notes and sections, then let a person correct them. This exists as Python in `D:\rush-mix-viz\songs`.
3. **Scoring.** A written brief, the rules above and the checks, given to a person's own LLM so it can write a score.
4. **Packing.** Put lyrics, map and score into a .sofi album, and check the result.

Lessons for lyrics:

- Time them from the separated voice. Timing from the full mix put the first line 17 s early and missed a whole chorus.
- Automatic alignment fails on held and repeated words. Compare two methods, and trust the loudness of the separated voice over both.
- Repeated choruses should land the same distance apart. That is the check.
- LyricsLab's fallback spreads lines evenly across the sung passages. That is a starting point for hand correction, not timing.

## Open questions

1. **Godot inside the player.** Answered on 2026-12-24. The canvases are written in GDScript and shaders, which an LLM can change without a compile step, and run as a program of their own that draws inside the player's window and follows the player's clock. How, and what it costs: `experiments/godot-window/README.md`. The exception is in `titania-exceptions.md`.
2. **Real time.** Space-time runs live at 60 frames a second, without motion blur. The video rendered each frame offline with eight moments of blur; that look has not been measured live.
3. **The five new canvases.** Space-time is first and is built, as the solar system. Which others from [canvases.md](canvases.md), and in what order?
4. **Files without cues.** *Proposed:* play them normally with a simple picture, and offer to make cues with the second program.

5. **The old C interface.** `AGENTS.md` asks for `core_c` to stay compatible with clients of ABI 1. Does any program still use it? If not, the second version can start with a clean one.

## Where things are

| What | Where |
| --- | --- |
| Rules in Ian's words, in order | `D:\llm\claude\home\projects\D--rush-mix-viz\memory\rush-mix-iii.md` |
| Map and score for eleven songs | `D:\rush-mix-viz\songs` |
| Territories and Xanadu, scored individually | `D:\rush-mix-viz\film\parts\whole` and `D:\rush-mix-viz\xanadu\ride` |
| Map data for those eleven songs | `F:\rush-playlist-work\songs` |
| First version of the player | Commit `ba4fff2` in this repository |

`D:\rush-mix-viz` is not under version control. Its code and notes, without lyrics, are copied into `mka-studio\reference\rush-mix`.
