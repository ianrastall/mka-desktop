extends RefCounted
## The shape of space-time. sheet.gdshader has the same sums for the picture; change both together.

const REACH := 230.0
const MOST := 40
const PULL := 7.0                      # Where the pull of a well ends, in radii of its floor.
const THROAT := Vector2(82.0, 40.0)    # Depth and radius of the well under the Sun.

var wells: Array[Vector4] = []         # x, z, depth, radius, at the moment each is passed.
var pass_time := PackedFloat32Array()  # When each of the wells is passed,
var pace := PackedVector2Array()       # and how it moves round the Sun.
var bowls: Array[Vector4] = []         # x, z, depth, radius
var near := PackedVector4Array()       # The wells near the camera, with their depth eased in.
var sun := Vector2(0, 1e6)
var start := 1e6                       # How far from the Sun the ride sets out.


func add(w: Vector4, t: float, v: Vector2) -> void:
	wells.append(w)
	pass_time.append(t)
	pace.append(v)


## The small wells round a place at a moment.
func wells_near(p: Vector2, t: float) -> Array[Vector4]:
	var out: Array[Vector4] = []
	for i in wells.size():
		var w := wells[i]
		if absf(w.y - p.y) < REACH + 60:
			var at := Vector2(w.x, w.y) + pace[i] * (t - pass_time[i])
			if at.distance_to(p) < REACH:
				out.append(Vector4(at.x, at.y, w.z, w.w))
	return out


func ease_in(p: Vector2, moving: Array[Vector4]) -> void:
	near.clear()
	for w in moving:
		var d := Vector2(w.x, w.y).distance_to(p)
		if d < REACH and near.size() < MOST:
			near.append(Vector4(w.x, w.y, w.z * (1.0 - smoothstep(REACH - 60, REACH, d)), w.w))


## The gravitational potential of a ball, 1 at its middle. q is the distance in radii, squared: outside
## it follows 1/r, inside it has a round floor. It is led to nothing where the pull ends.
static func well(q: float) -> float:
	var edge := maxf(0.0, 1.0 - q / (PULL * PULL))
	return ((3.0 - q) / 3.0 if q < 1.0 else 2.0 / 3.0 / sqrt(q)) * edge * edge


## The Sun's own well, which lies under everything: ever steeper on the way in, with a deep throat at the Sun.
func fall(p: Vector2) -> float:
	var r := p.distance_to(sun)
	var x := 1.0 - r / start
	return -start * (0.03 * x + 0.07 * pow(maxf(x, 0.0), 3.0)) - THROAT.x * well(r * r / (THROAT.y * THROAT.y))


func height(p: Vector2, all := near) -> float:
	return fall(p) + relief(p, all)


## The height above the Sun's own well.
func relief(p: Vector2, all := near) -> float:
	var y := 0.0
	for w in all:
		y -= w.z * well((Vector2(w.x, w.y) - p).length_squared() / (w.w * w.w))
	for b in bowls:
		y -= b.z * well((Vector2(b.x, b.y) - p).length_squared() / (b.w * b.w))
	return y


func bottom(w: Vector4) -> float:
	near = PackedVector4Array(wells.filter(func(o): return Vector2(o.x - w.x, o.y - w.y).length() < 120))
	return height(Vector2(w.x, w.y))
