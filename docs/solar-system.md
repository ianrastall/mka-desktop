# The solar system, for the next video and the player

**Music, decided by Ian on 2026-12-24:** the Beastie Boys mix, which Ian has already made and is willing to redo. It takes the place of the Metallica Mix, which is shelved. Ian will give the tracklist.

**Built:** steps 1 and 2 of the order of work, in the canvas. Neither is in the installed player yet.

**Ian on 2026-12-24, after steps 1 and 2:** most of it is still to be modelled; the rising floors make no sense; the bodies that move around in there are missing (the "Van Whatever Belt", comets), and so are the star maps around it and the real physics of skate tricks. Ian is having Gemini research the tricks.

Done since:

- The rising floors were ramps made up for the tricks, with gentle waves besides. Both are gone. Nothing lifts the sheet; bodies only press it down.
- Asteroids, the outer (Kuiper) belt and their wells go round the Sun. Comets fall past.
- The Van Allen belts stand round the Earth. They are particles held by its magnet and press nothing down.

## Still missing

| What | Waits for |
| --- | --- |
| A physical reason for every takeoff, turn and landing. Tricks now leave from flat ground. | The research on skate tricks |
| The real sky: the stars where they are, with their brightness and color, and the Milky Way. Now they are scattered by chance. | Two downloads: `bsc5.dat.gz`, the Yale Bright Star Catalogue (590,228 bytes, tdc-www.harvard.edu/catalogs), and `milkyway_2020_4k.exr` from NASA's Deep Star Maps 2020 (36,436,668 bytes, svs.gsfc.nasa.gov/4851) |
| Real surfaces for Mercury, Venus, Uranus, Neptune, Pluto, Ceres and the large moons | Step 4 |
| The rings of Saturn as a rail; Pluto and Charon, the Earth and the Moon as double bowls | Step 3 |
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
5. The journey through the mix, once the songs and their order are settled.

*Proposed for step 5:* the planets stand where they really were on one date for each song, such as the day its album came out.
