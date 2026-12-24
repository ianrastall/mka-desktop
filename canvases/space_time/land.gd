extends RefCounted
## The shape of space-time. sheet.gdshader has the same sums for the picture; change both together.
##
## Heights are counted from the Sun's own wide slope, on which everything lies: the slope falls away for a million
## units, and only what stands out from it near us matters.

const PULL := 4.5            # Where the pull of a well ends, in radii of its floor.
const STEEP := 1.6           # How deep a well is, in the same radii.


## The gravitational potential of a body, 1 at its middle. q is the distance in radii, squared: outside it follows
## 1/r, inside it has a round floor that meets it without a jump in the curve. It is led to nothing where the pull ends.
static func well(q: float) -> float:
	if q >= PULL * PULL:
		return 0.0
	var edge := 1.0 - q / (PULL * PULL)
	return (1.0 - q * (2.0 / 3.0 - 0.2 * q) if q < 1.0 else 8.0 / 15.0 / sqrt(q)) * edge * edge


## How steep the wall of a well is at so many radii from its middle.
static func slope(r: float) -> float:
	return (well((r - 0.01) * (r - 0.01)) - well((r + 0.01) * (r + 0.01))) / 0.02 * STEEP


## The slope towards the Sun, at a distance from it. start is where the journey begins.
static func fall(r: float, start: float) -> float:
	var x := 1.0 - r / start
	return -start * (0.03 * x + 0.07 * pow(maxf(x, 0.0), 3.0))
