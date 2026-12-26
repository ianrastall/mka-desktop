# The Beastie Boys mix as a console role-playing game

The plan for the next film, written on 2026-12-25 at Ian's request. Nothing is built yet.

## Decided by Ian

- The next film is the Beastie Boys mix. Ian has taken the old video of it off YouTube, so a new one is wanted.
- It is not a complicated 3D render. The whole of it is set in a video game of the 1990s on a console, especially perhaps an RPG.
- The lyrics appear as the message of the dumb, squishy character.

Humor and words belong in this film. The rules of the solar system ride against jokes, lyrics and messages were made for that ride and do not apply here. Everything below is proposed.

## The idea in short

Somebody plays a game we never knew, for 41 minutes, and the music plays the game. Three heroes walk, fight, rest and climb a mountain. Wherever they come, the same squishy creature is already there and talks. It is the only one who ever talks, and all it ever says is the lyrics.

## How the music plays the game

| In the music | In the game |
| --- | --- |
| Beat | The heroes take a step; everything that idles bounces |
| Measure | The view moves on by one screen or one row |
| Kick | A blow lands and a number springs up |
| Snare | The enemy answers; the screen gives a short shake |
| Bass line | The ground, water or lava moves with its pitch |
| A new section | A new screen, with a wipe of the time |
| How full the song is | Quiet: towns, inns, menus. Full: battles |
| A word | The message window types it as it is said |
| Silence | Nothing moves but the blinking cursor |

Each of these follows the cues already in `build/beasties/song/map.json`, by fixed rules, so that the picture is never arbitrary.

## The creature and its window

- One soft lump with two eyes, set too far apart. It squashes on the beat and opens its mouth on each word. It never understands what it says.
- The window stands at the bottom, with a small portrait of the creature. It holds two lines of 36 letters. The longest line of the mix has 54 letters, so every line fits.
- The words are typed at the moment each is said. All 664 lines have a time for every word. The quickest follow each other in 0.3 seconds, so the window scrolls and never closes in the middle of a verse.
- Where a song has no words, the creature stands there and says "...".
- It turns up in another place in each song: behind a counter, in a barrel, as an enemy, in the party, on the summit.

## The fourteen places

| Start | Song | Place |
| --- | --- | --- |
| 0:00 | Three MCs and One DJ | The console is switched on. The nearly silent half minute is a black screen, a title and "Press start". Then the choice of three heroes, and a fourth who brings the music |
| 2:32 | Heart Attack Man | Out on the map, one sudden battle after another |
| 4:47 | Finger Lickin' Good | The first town: market, kitchen, inn |
| 8:25 | The Sound of Science | A wizard's laboratory. The song changes shape, and so do the rooms |
| 11:42 | No Sleep Till Brooklyn | The long road by day and night. Every inn is full |
| 15:15 | Intergalactic | The airship, and the giant robot: the largest battle, for the loudest song |
| 18:47 | The Blue Nun | Half a minute at a table, while the creature pours |
| 19:19 | Pass The Mic | A battle in turns. The turn is handed from hero to hero |
| 23:10 | Flute Loop | An enchanted wood |
| 25:01 | Shake Your Rump | The dance contest in the second town |
| 28:10 | Professor Booty | The academy, with its halls and its library |
| 32:06 | Sabrosa | No words: a sea voyage at sundown |
| 35:26 | Shambala | No words: the climb into the mountains, up to a temple in the snow |
| 38:22 | Bodhisattva Vow | The temple. No last enemy. Then the way home past every place, the names of the songs, and "The end" as the music fades |

The temple is shown with respect. The jokes stop at its door.

## The look

- 320 by 180 points, each shown as 12 by 12 in 4K, so that every point is sharp. Tiles of 16 by 16 points.
- The limits of the consoles of that time: 32,768 colors, 16 to a tile, a few layers sliding over each other. The world map and the airship use the tilted ground of those years, which gives real speed without 3D scenes.
- 60 frames a second for the scrolling; the figures move in two to four drawn steps.
- No flashing over more than a quarter of the picture, as in all our films.

## Everything is our own

No figure, tile, letter shape, name, sound or screen is taken from an existing game; only the manner of the time. The creature is drawn from nothing, and must not look like a well known one. The three heroes are invented and are not portraits of the band. The sound is the mix alone, without beeps over it.

The lyrics stay out of Git, as always. YouTube may still claim or block the film because of the music.

## Which mix

*Proposed:* `Beastie-Boys-Mix.wav`, the one made again on 2026-12-24. It has the same songs at the same times as Ian's own, but all of them equally loud, and the cues and the words were timed to it.

## Order of work

1. Four still pictures: the title, the town with the creature and its window, a battle, the world map. Ian chooses the look.
2. The creature, moving and talking.
3. A sample of about a minute, in which a verse, a battle and a change of place occur.
4. The words checked against the voice in all twelve songs that have them, since they were timed by machine. The start of each line goes by the first sound of the voice, as the Orb ride taught us.
5. All fourteen places, each looked at in pictures.
6. The whole film, first small, then in 4K.

It becomes a canvas of its own, `canvases/rpg`. The drawing starts once the second Orb film is done; the still pictures can be made before, since they need nothing the film uses.

## Open

- Whether the film comes before the ride is brought into the player and before the jet (`docs/vision.md`, `docs/clouds.md`). Ian called it the next one, so *proposed:* yes.
- Its title, and the names of the heroes and the creature.
