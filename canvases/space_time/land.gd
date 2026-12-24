extends RefCounted
## The shape of space-time. sheet.gdshader has the same sums for the picture; change both together.

const REACH := 230.0
const MOST := 40
const ROW := 100.0
const DRIFTS := 400.0                  # How far a well may be by now from where it is passed.
const PULL := 7.0                      # Where the pull of a well ends, in radii of its floor.
const THROAT := Vector2(82.0, 40.0)    # Depth and radius of the well under the Sun.

var wells: Array[Vector4] = []         # x, z, depth, radius, at the moment each is passed.
var pass_time := PackedFloat32Array()  # When each of the wells is passed,
var pace := PackedVector2Array()       # and how it moves round the Sun.
var bowls: Array[Vector4] = []         # x, z, depth, radius
var near := PackedVector4Array()       # The wells near the camera, with their depth eased in.
var rows := {}                         # Which wells lie in each strip of the sheet, by their z.
var sun := Vector2(0, 1e6)
var start := 1e6                       # How far from the Sun the ride sets out.


func add(w: Vector4, t: float, v: Vector2) -> void:
	rows.get_or_add(floori(w.y / ROW), []).append(wells.size())
	wells.append(w)
	pass_time.append(t)
	pace.append(v)


## The small wells round a place at a moment, counted from another place.
func wells_near(p: Vector2, t: float, zero := Vector2.ZERO) -> Array[Vector4]:
	var out: Array[Vector4] = []
	for row in range(floori((p.y - REACH - DRIFTS) / ROW), floori((p.y + REACH + DRIFTS) / ROW) + 1):
		for i: int in rows.get(row, []):
			var w := wells[i]
			if absf(w.x - p.x) > REACH + DRIFTS:
				continue
			var at := Vector2(w.x, w.y) + pace[i] * (t - pass_time[i])
			if at.distance_to(p) < REACH:
				out.append(Vector4(at.x - zero.x, at.y - zero.y, w.z, w.w))
	return out


func ease_in(p: Vector2, moving: Array[Vector4]) -> void:
	near.clear()
	for w in moving:
		var d := Vector2(w.x, w.y).distance_to(p)
		if d < REACH and near.size() < MOST:
			near.append(Vector4(w.x, w.y, w.z * (1.0 - smoothstep(REACH - 60, REACH, d)), w.w))


## The gravitational potential of a body, 1 at its middle. q is the distance in radii, squared: outside
## it follows 1/r, inside it has a round floor that meets it without a jump in the curve, so that nobody
## riding over the edge is kicked (the research on tricks, 1.2). It is led to nothing where the pull ends.
static func well(q: float) -> float:
	var edge := maxf(0.0, 1.0 - q / (PULL * PULL))
	return (1.0 - q * (2.0 / 3.0 - 0.2 * q) if q < 1.0 else 8.0 / 15.0 / sqrt(q)) * edge * edge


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
	near.clear()
	for row in range(floori((w.y - 120) / ROW), floori((w.y + 120) / ROW) + 1):
		for i: int in rows.get(row, []):
			if Vector2(wells[i].x - w.x, wells[i].y - w.y).length() < 120:
				near.append(wells[i])
	return height(Vector2(w.x, w.y))
