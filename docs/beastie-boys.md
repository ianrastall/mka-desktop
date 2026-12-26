# The Beastie Boys mix as a 2D role-playing game

The plan for the next film. Written on 2026-12-25 and rewritten twice that evening, as Ian's idea of it became clearer. Two still pictures, a moving sample of 23 seconds and a sample of one minute are made.

## Decided by Ian

- The next film is the Beastie Boys mix. Ian has taken the old video of it off YouTube, so a new one is wanted.
- It is a role-playing game of the 1990s. **The main thing is that it is 2D.** Not a complicated 3D render.
- **Nobody tries to make anyone laugh.** The look is represented seriously. That is drily funny in itself, and anything added on top spoils it.
- It is not one existing look taken over. Ian gave three pictures on purpose, from three different kinds of game: a farm in warm colors with fences and a barrel; halls with patterned slabs, railings and rendered figures; a wide land with forest, rocks and water.
- The lyrics appear as the message of a squishy creature.
- **MCA never dies.** Ian: "please make a point of never killing off the MCA character." See the rule below.
- There is a backstory, even if a very loose one. The samples are the right way: "This is awesome."

On the way there two versions were dropped: a game in which the places made jokes about the songs, and a cartoon after Dragon's Lair with comic figures.

## The idea in short

A role-playing game that never existed, played from beginning to end, as earnestly as they were made. Three people travel through it. In every place there is a creature that speaks, and what it says are the words of the songs. The game never remarks on this.

## The backstory

*Written after Ian asked for one; the words are proposed.* Loose on purpose. It is told once, in plain letters on black, in the twenty seconds before the first sound of the mix, and never explained again:

> Once, every place in the land had a sound of its own.
> Then the land fell silent.
> The old people say the sound came from a temple, high in the snow.
> Three set out to bring it back.

- **What it explains.** The mix really begins in silence, so the game does too. In every place they reach, the music plays again: that is the whole plot.
- **The creature** joins them in the village and goes with them. It has kept the words, and gives them back one place at a time.
- **What stands in the way** is what the silence left behind: bones, armor with nobody in it, machines that run for no one. Nobody who lives is ever struck down.
- **The way** leads out of the village, under the rock, over the open land, through the towns, down to the machines, through forest and library, by ship along the coast and up into the snow.
- **The end** is the temple on the summit, with "Bodhisattva Vow", which is MCA's own song. He goes up the last steps first. Then the land once more from above, with every place awake, and the three of them walking home.

## The rule for MCA

- MCA is the one in blue who goes in front. The other two follow him.
- He never dies, never falls, and never lies on the ground. His number never comes near zero: it stays above a third.
- He is never left behind, taken away, lost, or missing from a place. No grave, no ghost, no farewell.
- He stands in the last picture of the film.
- The other two do not die either. The three set out together and come home together.
- The program that plans a battle checks this rule, and stops if a battle breaks it.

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
| 11:42 | No Sleep Till Brooklyn | The long road by night, and the inn called Brooklyn |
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
- Every tile, figure, letter and place is drawn by our own program. Nothing is taken from Ian's three pictures or from any game, and the three are not portraits of the band, though the one in blue stands for MCA.
- No flashing over more than a quarter of the picture.

**Drawn so far:** `Beastie-village.png` and `Beastie-hall.png` in the project root, by `build/bb/pix.py`, `village.py` and `hall.py`.

## Which mix

*Proposed:* `Beastie-Boys-Mix.wav`, the one made again on 2026-12-24. It has the same songs at the same times as Ian's own, but all of them equally loud, and the cues and the words were timed to it.

## Order of work

1. Two still pictures. Ian says whether this is the look. *Drawn. Ian: "Yes, make it move."*
2. The village in motion for about 20 seconds with the music: the three walk in on the beat, the creature speaks a verse. *Made: `Beastie-village-sample.mp4`, 0:20 to 0:43 of the mix, by `build/bb/move.py`; waiting for Ian.* The land goes by one point a frame, so that it moves evenly. Steps fall on every half beat, the crowns lean from beat to beat, the creature yields to the kick, foam stands on the shore with the snare. Filming it in 4K takes 66 seconds, with the Orb film running beside it.
3. A sample of about a minute, with a change of place and a battle. *Made: `Beastie-minute-sample.mp4`, 1:25 to 2:26 of the mix, by `build/bb/minute.py` (`road.py`, `hall2.py`, `play.py`). Ian: "This is awesome."* The road goes from the village through dusk to a gate in the rock. In the hall three skeletons rise, then the keeper of the door comes. Every blow falls on a kick or a snare that is really struck there.
4. The words checked against the voice in all twelve songs that have them. The start of each line goes by the first sound of the voice, as the Orb ride taught us. *Measured and corrected by `build/bb/right_words.py`:* 150 of 664 lines began more than 0.15 s early, because the timing tool starts each stretch 0.4 s before its first word and some first words stuck to that edge. Where a second hearing knows the word too, nine in ten now agree within 0.2 s in ten of the twelve songs. "Heart Attack Man" (1.6 s) is shouted and stays uncertain, "Flute Loop" (0.36 s) a little; both are to be looked at by hand.
5. All fourteen places, each looked at in pictures. *Drawn on 2026-12-25: `Beastie-places.png`, eighteen pictures in the order of the film, by `build/bb/kit.py`, `places1.py`, `places2.py`, `places3.py` and `all.py`; waiting for Ian.*
6. The places set in motion, song by song. One picture is not enough for a song of three or four minutes: each place needs more land to walk through, more rooms, or a battle that changes. First the whole first song, from the opening page to the end of the hall. *Made: `Beastie-song-1.mp4`, 0:00 to 2:32, by `build/bb/song1.py` and `film_song1.sh`; waiting for Ian.* New in it: the opening page, a walk through the fields to a water mill (0:43 to 1:25; the wheel turns with the kick, the gate on the bridge opens on a measure), and the way out through the open door. Filming its 9,156 pictures in 4K takes about five minutes with the Orb film running beside it, so the whole mix would take about an hour and a half. Ian: "This is delightful." *The second song is made too: `Beastie-song-2.mp4`, 2:32 to 4:47, by `build/bb/giants.py`, `film.py` and `film_song.sh`; waiting for Ian.* The three come out of the rock, fight three giants of stone, walk over a bridge and past a lake while the drums rest, and fight a fourth, heavier giant. Every blow is on a kick or a snare. When the heavy giant strikes the ground, all three step back. MCA ends the fight with 68 of 140. Ian: "that is amazing." On Ian's word the last giant has a panel with its name, Heart Attack Man, and 275 points, which reach 0 on the last hit of the whole band (4:43.2). The last three hits are one heavy blow from each of the three, MCA last; a number changes in the same picture as the drum, never after it. At the slow pace the figures jumped a point forward and back between pictures; the way walked is now counted in whole points for the figures and the land together, and `build/bb/stutter.py` measures every new scene for this before it is filmed. Its words are set by hand by the phrases of the voice (`build/bb/by_hand.py`, run after `right_words.py`). Ian corrected one line in each of the first two songs; where Ian's ear and the lyric sheets differ, Ian is right.
   *The other twelve songs were built on the evening of 2026-12-25, after Ian's "I think we have it down pat. Let's get the whole thing done."* Each song is a file of its own, `build/bb/s03.py` to `s14.py`, on one shared stage, `build/bb/stage.py`:
   - The stage knows a land of any size, a way through it, people, fires, night and lamps, and fights on the drums. It checks two rules by itself: MCA keeps more than a third of his points in every fight, and the points of a named opponent reach 0 on the band's last hit.
   - Named opponents: Intergalactic (480), The Champion (720), Professor Booty (850). Fights without a name: flying books, wolves, sentries, skeletons and two armored guards, shadows of ink, three giants of ice.
   - No fight in The Blue Nun, Flute Loop, Shake Your Rump, Sabrosa and Bodhisattva Vow.
   - On the ship MCA goes to the bow in the quiet end and looks ahead.
   - On the ridge the northern lights rise with the loudness of the drums.
   - At the end the sound of the bells gives the land its color back, and each place lights up with the name of its song. The last words answer the opening page.
   - `film_parts.sh N` films a song in pieces of about 14 seconds. `stutter.py` found 0 jumps in the walks of all the new places.
7. The whole film in 4K. *Made and opened for Ian on 2026-12-25: `Beastie-Boys-RPG.mp4`, 41 minutes 31 seconds, 149,454 pictures, by `build/bb/join.py`; waiting for Ian.* The sound is 0.0 ms off at ten points from start to end. Changes over a third of the picture come from the fades between places and from the land going by, not from flashes (`flash.py`).

It becomes a canvas of its own. Nothing is changed in `canvases/` until the second Orb film is done. The lyrics stay out of Git.

8. The second telling, on Ian's word after the whole film: "Not too much, but we do need to work up the story a bit, and add in some better elements." *Made and opened for Ian on 2026-12-25: `Beastie-Boys-RPG-2.mp4`, the same length; waiting for Ian.* All 149,454 pictures are there, and the sound is 0.0 ms off at eleven points. The windows come from `build/bb/rpg.py`, which every scene uses; `changed.py` and `film_some.sh` film only the pieces that changed:
   - **No Sleep Till Brooklyn.** The road stays dark to the end. Three times a bed is offered (12:29 an inn in the rain, 13:14 a tent, 14:36 a house by the river), and the answer is No on the sung "No". Over the great bridge they come to the town, and stand before the inn called Brooklyn when the name is sung for the last time. The answer is Yes. Inside they pay, lie down, and their points come back while the band ends; in the silence they sleep.
   - **Levels.** After every fight a window counts the experience and the gold. The three go from level 1 to level 9; level and gold stand under their points. They pay for blades, beds, a supper and the passage by ship.
   - **The story.** Every place shows its name. Every place gives back its sound at the end of its song, fourteen in all; the last is the temple's. Five short lines in the quiet parts say where to go next and why.
   - **A named opponent's 0.** In the first film the last 115 points of Intergalactic fell in half a second and the panel left two seconds later. The last blows are now smaller, the 0 turns gold and stays for more than four seconds. The Champion and Professor Booty fall 10 and 8 seconds earlier, because their songs run into the next without a last hit.
   - **The echo.** `build/bb/echo.py` lays an echo in time with the song on the quiet spoken part after Intergalactic (18:28 to 18:47), in a copy of the music, `song-2.wav`. Everything outside 18:28 to 18:50 is bit for bit the same.

## Tools looked at

On 2026-12-25 Ian asked for an RPG designer on GitHub that runs from the command line. Nothing found there does this job. The makers build playable games by hand, and the old-style engines found are small and mostly abandoned. LDtk (a level editor) and Aseprite (a drawing program) are good, but are for work by hand. Our own program already sets every step and blow by the music, so it stays.

## Open

- Whether the echo is on the right spoken part: after Intergalactic, or The Blue Nun.
- Whether the film comes before the ride is brought into the player and before the jet (`docs/vision.md`, `docs/clouds.md`). Ian called it the next one, so *proposed:* yes.
- Its title.
