# The Beastie Boys mix as a 2D role-playing game

The plan for the next film. Written on 2026-12-25 and rewritten twice that evening, as Ian's idea of it became clearer. Two still pictures, a moving sample of 23 seconds and a sample of one minute are made.

## Decided by Ian

- The next film is the Beastie Boys mix. Ian has taken the old video of it off YouTube, so a new one is wanted.
- It is a role-playing game of the 1990s. **The main thing is that it is 2D.** Not a complicated 3D render.
- **Nobody tries to make anyone laugh.** The look is represented seriously. That is drily funny in itself, and anything added on top spoils it.
- It is not one existing look taken over. Ian gave three pictures on purpose, from three different kinds of game: a farm in warm colors with fences and a barrel; halls with patterned slabs, railings and rendered figures; a wide land with forest, rocks and water.
- The lyrics appear as the message of a squishy creature.

On the way there two versions were dropped: a game in which the places made jokes about the songs, and a cartoon after Dragon's Lair with comic figures.

## The idea in short

A role-playing game that never existed, played from beginning to end, as earnestly as they were made. Three people travel through it. In every place there is a creature that speaks, and what it says are the words of the songs. The game never remarks on this.

## How the music plays the game

| In the music | In the game |
| --- | --- |
| Beat | A step of the three; the two drawings of everything that stands still change |
| Measure | The view has moved on by one screen width or height |
| Kick and snare | In battle: a blow and its answer. Elsewhere: a door, a gate, a wheel, a wave on the shore |
| Bass line | Water, lava or grass moves with it |
| A new section | Another place, by a gate, a stair or a fade |
| How full the song is | Quiet: villages, inns, open land. Full: battles and narrow halls |
| A word | It is typed in the message box as it is said |
| Silence | Nothing moves but the small arrow in the box |

These follow the cues already in `build/beasties/song/map.json`, by fixed rules.

## The creature and its message box

- A soft round body with plain eyes, drawn with the same care as everybody else. It has no expression to play.
- The box takes the lower quarter of the picture. Two lines fit, and the longest line of the mix, 54 letters, has to be tried in it.
- All 664 lines have a time for every word. Where a song has no words, there is no box.

## The fourteen places

| Start | Song | Place |
| --- | --- | --- |
| 0:00 | Three MCs and One DJ | A black screen, a title, a new game. Then the village at morning |
| 2:32 | Heart Attack Man | Battles on the open land |
| 4:47 | Finger Lickin' Good | The market town |
| 8:25 | The Sound of Science | The tower of a scholar, floor by floor |
| 11:42 | No Sleep Till Brooklyn | The long road, through a night and a day |
| 15:15 | Intergalactic | The machine halls under the desert |
| 18:47 | The Blue Nun | An inn |
| 19:19 | Pass The Mic | A long battle in turns |
| 23:10 | Flute Loop | The deep forest |
| 25:01 | Shake Your Rump | The capital, on a feast day |
| 28:10 | Professor Booty | The great library |
| 32:06 | Sabrosa | No words: by ship along the coast |
| 35:26 | Shambala | No words: up into the snow |
| 38:22 | Bodhisattva Vow | The temple on the summit. Then the land once more from above, and the names of the songs as the music fades |

## The look

- 320 by 180 points, each shown as 12 by 12 in 4K, so that every point is sharp. Slabs and grass in tiles of 16 by 16, people 16 by 24.
- The light falls from the upper left. Few colors, with a pattern of points between two of them, as the machines of the time needed it.
- Seen from above throughout, in every place. No tricks of a modern machine: no blur, no smooth light, no filter of an old screen.
- Warm and open outside, cold stone and firelight below.
- Every tile, figure, letter and place is drawn by our own program. Nothing is taken from Ian's three pictures or from any game, and the three are not portraits of the band.
- No flashing over more than a quarter of the picture.

**Drawn so far:** `Beastie-village.png` and `Beastie-hall.png` in the project root, by `build/bb/pix.py`, `village.py` and `hall.py`.

## Which mix

*Proposed:* `Beastie-Boys-Mix.wav`, the one made again on 2026-12-24. It has the same songs at the same times as Ian's own, but all of them equally loud, and the cues and the words were timed to it.

## Order of work

1. Two still pictures. Ian says whether this is the look. *Drawn. Ian: "Yes, make it move."*
2. The village in motion for about 20 seconds with the music: the three walk in on the beat, the creature speaks a verse. *Made: `Beastie-village-sample.mp4`, 0:20 to 0:43 of the mix, by `build/bb/move.py`; waiting for Ian.* The land goes by one point a frame, so that it moves evenly. Steps fall on every half beat, the crowns lean from beat to beat, the creature yields to the kick, foam stands on the shore with the snare. Filming it in 4K takes 66 seconds, with the Orb film running beside it.
3. A sample of about a minute, with a change of place and a battle. *Made: `Beastie-minute-sample.mp4`, 1:25 to 2:26 of the mix, by `build/bb/minute.py` (`road.py`, `hall2.py`, `play.py`); waiting for Ian.* The road goes from the village through dusk to a gate in the rock. In the hall three skeletons rise, then the keeper of the door comes. Every blow falls on a kick or a snare that is really struck there.
4. The words checked against the voice in all twelve songs that have them. The start of each line goes by the first sound of the voice, as the Orb ride taught us.
5. All fourteen places, each looked at in pictures; then the whole film, first small, then in 4K.

It becomes a canvas of its own. Nothing is changed in `canvases/` until the second Orb film is done. The lyrics stay out of Git. YouTube may claim or block the film because of the music.

## Open

- Whether the film comes before the ride is brought into the player and before the jet (`docs/vision.md`, `docs/clouds.md`). Ian called it the next one, so *proposed:* yes.
- Its title.
