# The Orb Mix ride, second version

Planned 2026-12-25 from what Ian named after seeing the first whole ride, and from `docs/authenticity-check.md`. Nothing here is built. The first version stays as it is and is published first.

## What stays

The ride, the fire that follows the bass, the squares, and the times at which the planets are met. Ian called it "pretty solid" and "great".

## What is new

1. **Two spoken passages, as words.** They appear as they are spoken, a line at a time, stand low in the picture, and are gone when the voice rests. Nowhere else in the mix are there words. They belong to their writers: they stay in the ignored folders `lyrics/` and `build/`.
   - **O.O.B.E.**, the narration on Karl Popper and the third world, 38:20 to 38:56, on the way from Venus to Mercury. The music falls silent at 38:18 and the voice begins alone. One line comes back at 40:28. Ian gave the text; its 17 lines have their time (`build/orb/words/oobe-lines.json`), six of them only to about half a second: to be checked by eye and ear in the sample.
   - **"Little Fluffy Clouds"**, live in Tokyo 1993, 15:19 to 17:12, in the emptiness between Saturn and Jupiter. Ian gave the text on 2026-12-25; all of its 37 lines have their time (`build/orb/words/little-fluffy-clouds-lines.json`).
2. **The grand tour.** Every planet, and all 18 moons that are large enough to be round, instead of 10. (More than 400 moons are known; most are rocks a few kilometers wide.) They lie in wells that are empty now.

   | At | New | A map is there |
   | --- | --- | --- |
   | Uranus | Miranda, Ariel, Umbriel | yes |
   | Saturn | Tethys, Dione, Enceladus | yes |
   | Saturn | Mimas, Iapetus | yes, since 2026-12-25; about half of Mimas was never photographed for it and has to be filled in |

   Four long gaps between planets stay long, as they truly are: 31:00 to 34:28, 35:00 to 41:38, 42:06 to 48:59, and 14:05 to 18:30 before Jupiter. If they feel empty, Ceres can be met between Jupiter and Mars; nothing real of that size lies between the inner planets.
3. **Names and numbers.** A small label beside a world as we come to it: its name, how far it is, and its true width. One at a time, gone once we have passed.
4. **Speed.** Small, in a corner: km/s, from `journey.gd`. Over 299,792 km/s it also says how many times the speed of light that is. `canvases/voyager/hud.gd` has the letters and the running numbers already.
5. **Beginning and end.** The picture fades in over 3 s and out over 7 s now. New: 10 s and 20 s, from full black and to full black, and the sound with it only if Ian's mix does not fade by itself.

## What is mended

- Europa bright and nearly white, brighter than Ganymede, and that brighter than Callisto.
- Jupiter's night side neutral and darker.
- Worlds drawn round at the edge of the picture too.
- The wells of the worlds in the true order of depth: the Sun, Jupiter, Saturn, Neptune, Uranus, Earth, Venus and so on down to the smallest moon. The music still decides the empty ones, and those are drawn fainter, so that one can tell them apart.

The last is the only risk: how wide a well is decides how long we are in it, and so whether we land on the beat. It is tried first and left out if the ride gets worse.

## Order of work

1. The wells in their true order, tested on the whole ride.
2. The new moons, their places from JPL Horizons.
3. The mends of the pictures.
4. Labels, speed, narration and fades.
5. **A sample for Ian, about 90 seconds**, with a planet, a moon, the speed and some narration. Nothing long is filmed before Ian has seen it.
6. The whole film small, checked, then in 4K: about 6.5 hours.
