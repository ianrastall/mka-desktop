# The solar system, for the next video and the player

**Music, decided by Ian on 2026-12-24:** the Beastie Boys mix, which Ian has already made and is willing to redo. It takes the place of the Metallica Mix, which is shelved. The songs and the route are under "The journey".

**Built:** steps 1, 2, 3 and 5 of the order of work, in the canvas. None is in the installed player yet.

**Ian on 2026-12-24, after steps 1 and 2:** most of it is still to be modelled; the rising floors make no sense; the bodies that move around in there are missing (the "Van Whatever Belt", comets), and so are the star maps around it and the real physics of skate tricks. Ian is having Gemini research the tricks.

Done since:

- The rising floors were ramps made up for the tricks, with gentle waves besides. Both are gone. Nothing lifts the sheet; bodies only press it down.
- Asteroids, the outer (Kuiper) belt and their wells go round the Sun. Comets fall past.
- The real sky: the 9,096 stars of the Yale catalogue and NASA's Milky Way. Orion, the Big Dipper, the Southern Cross and Cassiopeia were looked at and are right.
- The Van Allen belts stand round the Earth. They are particles held by its magnet and press nothing down.

## The journey

Ian approved the route on 2026-12-24. The mix is 41:31 long. Loudness and tempo were measured from it; a tempo in brackets is uncertain and has to be set by ear.

| Start | Song | Tempo | Where we are | Why there |
| --- | --- | ---: | --- | --- |
| 0:00 | Three MCs and One DJ | (147) | Eris, Haumea, Makemake and the dark | Three small worlds. The first half minute is nearly silent. |
| 2:32 | Heart Attack Man | (93) | Pluto and Charon | Pluto has a plain in the shape of a heart. Two bowls with a ridge between them. |
| 4:47 | Finger Lickin' Good | 105.5 | Neptune and Triton | The first large well |
| 8:25 | The Sound of Science | (129) | Uranus | The planet that lies on its side, for the song that changes shape |
| 11:42 | No Sleep Till Brooklyn | 110.3 | Saturn | The long grind on the rings, and the jump over the gap |
| 15:15 | Intergalactic | 114.8 | Jupiter | The loudest song at the largest planet. It ends in a slingshot, which works there because Jupiter moves. |
| 18:47 | The Blue Nun | | Thrown clear | Half a quiet minute without wheels on the sheet |
| 19:19 | Pass The Mic | 90.7 | The asteroid belt, Ceres and Vesta | Handed on from rock to rock |
| 23:10 | Flute Loop | 104.4 | Mars | |
| 25:01 | Shake Your Rump | 108.3 | The Earth and the Moon | Two bowls again, now with the Van Allen belts |
| 28:10 | Professor Booty | 89.5 | Venus | The steadiest song, for the thickest air |
| 32:06 | Sabrosa | (166 or 83) | Mercury | It grows quieter as the Sun fills the sky |
| 35:26 | Shambala | (117) | The fall towards the Sun | It sinks to -29 dB at its end |
| 38:22 | Bodhisattva Vow | 99.1 | Round the Sun and out | The song comes in 13 dB louder at once. The last 15 seconds fade among the stars. |

**The finale**, after Ian's question about the slingshot round the Sun. The deepest point and the hardest push fall on 38:22. Then the whole last song carries us back out past every planet.

A swing round the Sun by itself gives no speed, since everything here is measured from the Sun. A push at the bottom does: four solar radii from the center, after a fall from far away, we pass at 309 km/s, and a push of 10 km/s there leaves 79 km/s once we are out again. On a skateboard that push is a pump.

The original songs are at hand, already brought to the speeds of the mix. The mix was made again from them on 2026-12-24: `Beastie-Boys-Mix.wav`. Every main song is within 0.2 dB of -16 LUFS, against 5 dB between them before, with the same times.

## The tricks

**The ride is for the wells and the tricks** (Ian, 2026-12-24, after watching the first journey). The vehicle is not pictured, and it does not run through the wells but round them, to do tricks.

**Larger, slower, varied, lit** (Ian, the same day, after the second one, which only spun, small and fast): raise the scale by a degree of magnitude and slow the movements down; varied, real-looking maneuvers instead of spins, with no person in the picture; the panels light up, and the small bits each answer to a cue of their own. So:

- Measured in the height of our eyes, a well is about four times as wide as before, and going round it takes four times as long. A jump rises up to 28 of those heights and lasts up to 5.4 seconds.
- We are fast at the bottom of a well and slow at its rim and at the top of a jump.
- The maneuvers: a straight air with a grab, a tweak, a backflip, a frontflip, a barrel roll, a cork, a McTwist, a handplant held upside down, and a half turn that lands backwards and pivots round. `canvases/space_time/tricks.gd` has them. Not every one turns the view all the way round. One that does needs a jump of 4 to 5 seconds, so that it is never hurried; the shorter jumps get the others.
- One way round for a whole section, never swaying from side to side.
- What lights up for what is in `canvases/README.md`.

From the full report, `Solar System Gravity Skateboarding Physics.docx`.

- The landing is fixed by the beat. Every jump is a true arc worked out backwards from it: its height is the time in the air squared, times the pull, by 8.
- We leave the sheet where, in the time there is, it falls away from under us the most.
- The rider turns slowly at both ends of a jump and faster in between, as the report has it for arms out and arms in.
- We crouch before a jump and at the lowest point of the Sun's well, and push up through it.
- *Changed:* the ring grind takes in the weight of leaning into the curve, which the report's sum leaves out.
- *Changed:* no constant speed round a planet's wall. That belongs to the report's flattened wells; ours are 1/r.

**Speed comes from bodies, not from the floor** (Ian, 2026-12-24). The lit squares and boxes looked like boost pads and are gone. Each note is a comet, and at the stronger sections a large one overtakes us and pulls us along, as a gravity assist does.

## Built of the journey

All of it can be ridden, from 0:00 to 41:31, on beats found in the new mix. `mix/README.md` says how the mix and its map are made.

- Pluto and Charon, and the Earth and the Moon, are double bowls, circled in opposite directions.
- Saturn is ridden on the edge of ring B, with a jump over the Cassini gap at 13:40.
- In Pass The Mic we step from rock to rock.
- The lowest point at the Sun is at 38:22.6. We then pass Mercury, Venus, the Earth, Mars, Ceres, Jupiter, Saturn, Uranus, Neptune, Pluto and Eris, one about every 14 s, each moved on along its orbit since we met it.

## Still missing

| What | Waits for |
| --- | --- |
| Real surfaces for Mercury, Venus, Uranus, Neptune, Pluto, Ceres and the large moons | Step 4; the files have to be downloaded |
| Real comets by name on their own paths, Jupiter's Trojans, the gaps in the asteroid belt | |
| The solar wind, the magnetic fields of the giants, the ring of gas along Io's path | |
| Orbits that leave the plane | |

2026-12-24. Status: a plan, drawn from Ian's research (`Solar System Gravity Map Modeling.docx`). Ian's decisions are marked **Decided**. The rest is *proposed*.

**Decided**

- This is first of all the preliminary work for the next video, and also a canvas for MKA Desktop.
- It is a semi-literal solar system, at the scale a game needs, with real NASA imagery on the bodies.

## What the research confirms

Space-time already does what the research recommends in outline: Newtonian potential and not general relativity's curved space, distances from the Sun by their logarithm, depths by the logarithm of the potential, sizes compressed with their order kept, and the skateboard on a sheet of gravity.

## What it adds

| Idea | Use |
| --- | --- |
| The true shape of a well: a slope that follows 1/r outside the body, a rounded floor inside | Replaces the made-up bell shape in `land.gd` and `sheet.gdshader` |
| The Sun's funnel lies under everything | The whole sheet tips towards the Sun, more and more steeply. The ride goes downhill all the way through the mix. |
| Saturn's rings as a rail to grind | Replaces the cosmic string at Saturn |
| Two bodies turning together: a ridge between two bowls, hilltops 60 degrees ahead and behind | Places of their own for tricks: Pluto and Charon, the Earth and the Moon |
| Io and Europa as lopsided shelves on Jupiter's wall, Enceladus as a bump | Jupiter's and Saturn's bowls stop being empty |
| Orbits that leave the plane: Pluto 17 degrees, Ceres 11, Mercury 7 | The sheet rises and falls on a large scale |

## One fault in the recipe

The research says to add up all the wells and then compress the total. That buries the planets: the Sun's part is so large that what a planet adds nearly disappears. With the document's own numbers, where the Sun is 10 deep:

| | Well by itself | Left with the Sun's true pull beneath it | Left with the document's own scene weights |
| --- | ---: | ---: | ---: |
| Earth | 3.76 | 0.05 | 0.001 |
| Mars | 2.51 | 0.02 | 0.000 |
| Jupiter | 6.38 | 1.91 | 0.07 |
| Neptune | 4.92 | 1.83 | 0.02 |

So the depths in its table cannot come out of its own steps. Instead: compress each body's depth by itself with its formula, give each well its true shape, and add them on a gentler funnel for the Sun. The order and the shapes stay true, and every bowl can be ridden.

## Pictures for the bodies

| Source | For | Terms, as read on the site on 2026-12-24 |
| --- | --- | --- |
| Solar System Scope | Sun, planets, the Moon, Saturn's rings, the Milky Way | CC BY 4.0: any use, also commercial, with credit. Based on NASA data; colors a little stronger than true, gaps filled with invented ground. |
| Björn Jónsson | Io, Europa, Ganymede, Callisto, Rhea | Free to use with credit. Asks that copies not be put on other sites, so good for the video but not for the player's installer. |
| NASA and USGS | The Moon's and Mars's heights, the finest Earth, Pluto, Charon, Titan | Public domain by the research. To be checked for each file. |

Ceres, Haumea, Makemake and Eris from Solar System Scope are listed there as fictional. Real maps of Ceres and Pluto exist; the other three have none, so they stay drawn in lines.

NASA has pictures and maps, hardly any footage of whole turning planets. The movement comes from us.

## One scene, two strengths

- **Video:** rendered frame by frame at 4K, so the largest maps, soft shadows and motion blur are all possible.
- **Player:** the same scene and the same ride, with smaller maps. It must stay under 16.7 ms a frame on a GTX 1660 Ti; it takes about 10 now.

The sheet stays a grid of light, because that is what carries the music. The bodies become real.

## Order of work

1. Real surfaces on Jupiter, Saturn with its rings, the Earth, the Moon and Mars, in the ride as it is. Ian judges stills.
2. The true shape of the wells and the Sun's funnel. Ridden on Xanadu, compared with the approved ride.
3. The rings as a rail, and the double bowls.
4. The remaining bodies.
5. The journey through the mix, as below.

*Proposed for step 5:* the planets stand where they really were on one date for each song, such as the day its album came out.
