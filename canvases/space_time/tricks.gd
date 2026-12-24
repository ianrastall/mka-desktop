extends RefCounted
## How a board and its rider turn in the air. After "Solar System Gravity Skateboarding Physics", sections 3.7 and 3.8.
##
## Nothing pushes a board that has left the feet, so it turns as Euler's equations say. A kickflip is a
## steady roll. In a 360 flip the roll and the turn drive a third movement, the dip of the nose, so it
## takes off with the spin that was worked out to land flat. A rider turns slowly with the arms out at
## both ends of the jump, and 3.3 times as fast in between with everything pulled in.

const INERTIA := Vector3(0.009796, 0.101080, 0.108808)       # Round its length, its width and upright, kg m2.
const FLIP := Vector3(11.881, -2.647, 8.511) * 0.677          # The spin at the start of a 360 flip, for one unit of time.
const TUCKED := 3.80 / 1.15
const STEPS := 240

static var flip_360: Array[Quaternion] = []
static var spun := PackedFloat32Array()


static func _static_init() -> void:
	var q := Quaternion.IDENTITY
	var w := FLIP
	var h := 1.0 / STEPS
	flip_360.append(q)
	for i in STEPS:
		var k1 := change(w)
		var k2 := change(w + k1 * h / 2)
		var k3 := change(w + k2 * h / 2)
		var k4 := change(w + k3 * h)
		var middle := w + k1 * h / 2
		w += (k1 + k2 * 2 + k3 * 2 + k4) * h / 6
		q = (q * Quaternion(middle.normalized(), middle.length() * h)).normalized()
		flip_360.append(q)
	var sum := 0.0
	spun.append(0)
	for i in STEPS:
		var u := (i + 0.5) / STEPS
		var ends := smoothstep(0.0, 0.10, u) * (1 - smoothstep(0.90, 1.0, u))
		sum += ends * lerpf(1.0, TUCKED, smoothstep(0.08, 0.32, u) * (1 - smoothstep(0.68, 0.92, u)))
		spun.append(sum)
	for i in spun.size():
		spun[i] /= sum


## Euler's equations for a body that nothing pushes.
static func change(w: Vector3) -> Vector3:
	return Vector3((INERTIA.y - INERTIA.z) * w.y * w.z / INERTIA.x, (INERTIA.z - INERTIA.x) * w.z * w.x / INERTIA.y, (INERTIA.x - INERTIA.y) * w.x * w.y / INERTIA.z)


## How far off flat the 360 flip lands, in degrees.
static func landing_error() -> float:
	return rad_to_deg(flip_360[-1].get_angle() if flip_360[-1].get_angle() < PI else TAU - flip_360[-1].get_angle())


## The share of its whole turn that a rider has made at a part of the jump.
static func turned(u: float) -> float:
	var x := clampf(u, 0, 1) * STEPS
	var i := mini(int(x), STEPS - 1)
	return lerpf(spun[i], spun[i + 1], x - i)


## How the board lies at a part of the jump. It leaves the feet soon after the start and is caught before the landing.
static func board(kind: String, u: float) -> Basis:
	var x := clampf((u - 0.10) / 0.68, 0, 1)
	match kind:
		"flip":                                    # A double kickflip
			return Basis(Vector3.FORWARD, x * TAU * 2)
		"back", "step":                            # A kickflip
			return Basis(Vector3.FORWARD, x * TAU)
		"tuck", "shove":                           # A 360 shove-it
			return Basis(Vector3.UP, x * TAU)
		"spin", "great":                           # A 360 flip
			if x >= 1:
				return Basis.IDENTITY
			var q := flip_360[int(x * STEPS)].slerp(flip_360[int(x * STEPS) + 1], fposmod(x * STEPS, 1.0))
			q = q.slerp(q * flip_360[-1].inverse(), smoothstep(0.8, 1.0, x))     # The feet take out what is left.
			return Basis(Quaternion(-q.y, q.z, -q.x, q.w))       # Its length is -z here, its width -x and up is y.
	return Basis.IDENTITY
