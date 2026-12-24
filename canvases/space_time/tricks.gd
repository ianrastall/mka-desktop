extends RefCounted
## What each maneuver does to the view, from the takeoff (0) to the landing (1). There is no rider in the
## picture: the view is the rider. Turns are about the view's own axes: x points right, y up, z back at us.
## After "Solar System Gravity Skateboarding Physics", section 3.8, a turn starts slowly, is fastest while
## everything is pulled in, and is opened out again in time to see the landing.

## For the loud parts and for the calm ones. They are taken in turn, so that none comes again soon.
const LOUD := ["mctwist", "tweak", "back", "cork", "half", "barrel", "air", "front"]
const CALM := ["air", "invert", "half", "tweak", "back", "air", "cork"]
const REVERT := Vector2(0.8, 5.0)      # After a half turn we roll backwards, and pivot round between these times.


static func eased(u: float, from: float, to: float) -> float:
	var x := clampf((u - from) / (to - from), 0, 1)
	# Gathers speed over the first part, turns evenly, and loses it over the last: never much faster than it must.
	const R := 0.34
	if x < R:
		return R * (pow(x / R, 3) - pow(x / R, 4) / 2) / (1 - R)
	if x > 1 - R:
		return 1 - R * (pow((1 - x) / R, 3) - pow((1 - x) / R, 4) / 2) / (1 - R)
	return (x - R / 2) / (1 - R)


static func held(u: float, from: float, full: float, ends: float, to: float) -> float:
	return eased(u, from, full) * (1 - eased(u, ends, to))


static func view(kind: String, u: float) -> Basis:
	if u <= 0 or u >= 1:
		return Basis.IDENTITY
	match kind:
		"air":         # Straight up and over with a grab: nose up, laid over at the top, nose down for the landing.
			return Basis(Vector3.RIGHT, 0.34 * sin(u * TAU) * held(u, 0, 0.2, 0.8, 1)) * Basis(Vector3.BACK, 0.5 * held(u, 0.12, 0.45, 0.6, 0.92))
		"tweak":       # Kicked out sideways as far as it goes, held there, and brought back.
			var k := held(u, 0.08, 0.42, 0.62, 0.95)
			return Basis(Vector3.UP, 0.95 * k) * Basis(Vector3.BACK, -0.75 * k) * Basis(Vector3.RIGHT, -0.25 * k)
		"back":        # Head over heels, backwards: the sky, the sheet overhead, and down again.
			return Basis(Vector3.RIGHT, TAU * eased(u, 0.02, 0.96))
		"front":
			return Basis(Vector3.RIGHT, -TAU * eased(u, 0.04, 0.98))
		"barrel":
			return Basis(Vector3.BACK, TAU * eased(u, 0.04, 0.96))
		"cork":        # Once round an axis that lies between upright and straight ahead.
			return Basis(Vector3(0.12, 0.62, 0.77).normalized(), TAU * eased(u, 0.03, 0.97))
		"mctwist":     # A flip and a turn at once; the flip begins later and ends sooner.
			return Basis(Vector3.UP, TAU * eased(u, 0.02, 0.98)) * Basis(Vector3.RIGHT, TAU * eased(u, 0.06, 0.94))
		"great":       # The same with two turns.
			return Basis(Vector3.UP, TAU * 2 * eased(u, 0.0, 1.0)) * Basis(Vector3.RIGHT, TAU * eased(u, 0.06, 0.94))
		"invert":      # A handplant: over on to our head, a rest up there, and down the way we came.
			return Basis(Vector3.BACK, PI * held(u, 0.02, 0.48, 0.52, 0.98)) * Basis(Vector3.RIGHT, -0.3 * held(u, 0.2, 0.45, 0.55, 0.8))
		"half":        # Lands backwards; see after().
			return Basis(Vector3.UP, PI * eased(u, 0.05, 0.92)) * Basis(Vector3.BACK, 0.3 * held(u, 0.1, 0.4, 0.6, 0.9))
		"float":       # Thrown clear, turning over once in every direction in all that time.
			return Basis(Vector3.UP, TAU * eased(u, 0.05, 0.95)) * Basis(Vector3.BACK, 0.35 * sin(u * TAU) * held(u, 0, 0.15, 0.85, 1))
	return Basis(Vector3.BACK, 0.16 * held(u, 0.0, 0.4, 0.6, 1.0))


## What is left of it on the ground, some seconds after the landing.
static func after(kind: String, since: float) -> Basis:
	if kind != "half" or since < 0 or since >= REVERT.y:
		return Basis.IDENTITY
	return Basis(Vector3.UP, PI + PI * eased(since, REVERT.x, REVERT.y))
