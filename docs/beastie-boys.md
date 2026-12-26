# The Beastie Boys mix as a cartoon arcade game

The plan for the next film, written on 2026-12-25 and rewritten the same evening, when Ian named the model for it. Nothing is built yet.

## Decided by Ian

- The next film is the Beastie Boys mix. Ian has taken the old video of it off YouTube, so a new one is wanted.
- It is not a complicated 3D render. It is set in a video game.
- The lyrics appear as the message of the dumb, squishy character.
- **The ideal reference is Dragon's Lair**, the arcade cabinet of the 1980s that played like a cartoon.
- It should look kitschy, campy and retro, not accurate and modern.

The first idea was a role-playing game on a 1990s console, in pixel art. The model takes the place of that look. What stays of it is the creature and its message box.

Humor and words belong in this film. The rules of the solar system ride against jokes, lyrics and messages were made for that ride and do not apply here. Everything below is proposed.

## What we take from the model

- It is a cartoon with ink lines and painted rooms, not a screen of tiles.
- Short scenes of danger. Something falls, snaps or bursts, and there is one right move at one right moment: up, down, left, right or the sword.
- A brief gleam shows where to go just before the move.
- The hero is brave, clumsy and nearly always late. When it goes wrong, it goes wrong in a funny way, and the next moment they stand there again.
- The view changes with every scene and is staged like a film.

This suits the music better than the role-playing game did: a move at the right moment is a cue.

**We take the manner only.** No figure, room, scene, name, sound or drawing comes from the game. The heroes are invented and are not portraits of the band. The sound is the mix alone.

## How the music plays the game

| In the music | In the game |
| --- | --- |
| Beat | Feet, breath, swinging chains, dripping water |
| The strong beat of a measure | The danger strikes and the hero makes the move |
| The beat before it | The gleam that shows the way |
| Kick | Weight: a landing, a stone, a stamping foot |
| Snare | The sword, a snapping trap, a slammed door |
| Bass line | What is large and slow: the floor, the lava, the breath of the beast |
| A new section | A cut to a new scene |
| How full the song is | Quiet: they creep. Full: they run |
| A break in the music | The fall. The heroes fail, and stand up again when the beat comes back |
| Silence | Nothing moves but the creature's eyes |

These follow the cues already in `build/beasties/song/map.json`, by fixed rules.

## The creature and its message box

- One soft lump with two eyes, set too far apart. It squashes on the beat and opens its mouth on each word. It is in no danger, ever, and never understands what it says.
- It is the only one who talks, and all it says is the lyrics. The box stands at the bottom of the picture with its face beside it, and types each word as it is said.
- All 664 lines have a time for every word. The longest has 54 letters, which is two lines in the box.
- Where a song has no words, it says "...".

## The fourteen scenes

| Start | Song | Where |
| --- | --- | --- |
| 0:00 | Three MCs and One DJ | A dark arcade. The nearly silent half minute is a cabinet that waits for a coin. Then the gate of the castle, and the three heroes go in |
| 2:32 | Heart Attack Man | Trap upon trap, with hardly time to breathe |
| 4:47 | Finger Lickin' Good | The castle kitchen, where the food fights back |
| 8:25 | The Sound of Science | The alchemist's laboratory. The song changes shape, and so do the heroes |
| 11:42 | No Sleep Till Brooklyn | A runaway cart, and every bed in the castle bites |
| 15:15 | Intergalactic | The iron giant in the great hall |
| 18:47 | The Blue Nun | Half a minute in the wine cellar, while the creature pours |
| 19:19 | Pass The Mic | One sword, thrown from hero to hero, each just in time |
| 23:10 | Flute Loop | A garden under a spell |
| 25:01 | Shake Your Rump | The skeletons' ball |
| 28:10 | Professor Booty | The library, whose books snap |
| 32:06 | Sabrosa | No words: a boat on the river under the castle |
| 35:26 | Shambala | No words: up the outside of the tower, into the snow |
| 38:22 | Bodhisattva Vow | The top of the tower, a temple. No beast waits there. Then the way back down past every room, the names of the songs, and the coin light goes out as the music fades |

The temple is shown with respect. The jokes stop at its door.

## The look: kitschy, campy, retro

- Loud colors that do not quite go together: magenta, turquoise, orange, slime green.
- Hammy poses and faces. Everybody overacts except the creature.
- Flat paint with one hard shadow, thick ink that wobbles from drawing to drawing, figures that lie visibly on top of the painted room and throw a small shadow on it.
- Worn film and an old picture tube: dust, a picture that is never quite still, rounded corners, faint lines.
- Cheap on purpose: few drawings a second, moves that come back, a room that goes past again and again.
- Nothing glossy, smooth or realistic. No correct armor, no correct castle.

## How it can be drawn

The model was drawn by hand, by a studio full of animators. We cannot draw 41 minutes that way. What we can do:

- Figures built from soft shapes with an ink line round them, bent, squashed and stretched by the program, 12 or 24 drawings a second as in a cartoon. The creature is the easiest of all, since it is one lump.
- Painted rooms in several layers that slide over each other, with light and smoke. A few dozen rooms, used from several sides.
- A stock of moves made once and well: run, leap, duck, swing, fall, hang, be startled.

It will look like a good cartoon made of moving parts and not like full drawing by hand. **How near we come is the great risk of this film**, so it is tested first, before anything else is built.

## Which mix

*Proposed:* `Beastie-Boys-Mix.wav`, the one made again on 2026-12-24. It has the same songs at the same times as Ian's own, but all of them equally loud, and the cues and the words were timed to it.

## Order of work

0. **The first two pictures** are drawn (2026-12-25, `Beastie-test.png` in the project root): a hero in a red training suit with a bucket for a helmet, leaping over a hole that is all teeth, the gleam that shows the way, and the creature on its barrel with the message box. They are drawn by a program, `build/bb/toon.py`. The creature is a sagging lump with three bumps, because a pointed drop came too near a well known one.
1. **The test:** one room, one hero and the creature, in a few still pictures and then about 10 seconds of movement: a gleam, a leap, a trap that shuts on the snare. Ian says whether it is near enough.
2. If it is not, choose another way before going on. The console game in pixel art stays possible.
3. The other two heroes and the stock of moves.
4. A sample of about a minute, with a verse, a fall and a change of scene.
5. The words checked against the voice in all twelve songs that have them. The start of each line goes by the first sound of the voice, as the Orb ride taught us.
6. All fourteen scenes, each looked at in pictures; then the whole film, first small, then in 4K.

It becomes a canvas of its own. Until the second Orb film is done nothing is changed in `canvases/`; the first drawings can be made elsewhere. No flashing over more than a quarter of the picture, and that holds for the gleam too. The lyrics stay out of Git. YouTube may claim or block the film because of the music.

## Open

- Whether the film comes before the ride is brought into the player and before the jet (`docs/vision.md`, `docs/clouds.md`). Ian called it the next one, so *proposed:* yes.
- Its title, and the names of the heroes and the creature.
