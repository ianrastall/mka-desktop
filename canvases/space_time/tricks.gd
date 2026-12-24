extends RefCounted
## How a rider turns in the air. After "Solar System Gravity Skateboarding Physics", section 3.8: slowly with
## the arms out at both ends of the jump, and 3.3 times as fast in between with everything pulled in.

const TUCKED := 3.80 / 1.15
const STEPS := 240

static var spun := PackedFloat32Array()


static func _static_init() -> void:
	var sum := 0.0
	spun.append(0)
	for i in STEPS:
		var u := (i + 0.5) / STEPS
		var ends := smoothstep(0.0, 0.10, u) * (1 - smoothstep(0.90, 1.0, u))
		sum += ends * lerpf(1.0, TUCKED, smoothstep(0.08, 0.32, u) * (1 - smoothstep(0.68, 0.92, u)))
		spun.append(sum)
	for i in spun.size():
		spun[i] /= sum


## The share of its whole turn that a rider has made at a part of the jump.
static func turned(u: float) -> float:
	var x := clampf(u, 0, 1) * STEPS
	var i := mini(int(x), STEPS - 1)
	return lerpf(spun[i], spun[i + 1], x - i)
