extends RefCounted
## The shape of space-time. sheet.gdshader has the same sums for the picture; change both together.

const REACH := 230.0
const MOST := 40

var wells: Array[Vector4] = []         # x, z, depth, radius. Those that stay where they are.
var bowls: Array[Vector4] = []         # x, z, depth, radius
var ramps: Array[Vector4] = []         # x, z (the lip), height, length
var near := PackedVector4Array()       # The wells near the camera, with their depth eased in.


func ease_in(p: Vector2, moving: Array[Vector4] = []) -> void:
	near.clear()
	for w in moving + wells:
		var d := Vector2(w.x, w.y).distance_to(p)
		if d < REACH and near.size() < MOST:
			near.append(Vector4(w.x, w.y, w.z * (1.0 - smoothstep(REACH - 60, REACH, d)), w.w))


func height(p: Vector2, all := near) -> float:
	var y := 0.9 * sin(p.y * 0.061) * cos(p.x * 0.043 + 0.4)
	for w in all:
		var q := (Vector2(w.x, w.y) - p).length_squared() / (w.w * w.w)
		y -= w.z / (1.0 + q)
	for b in bowls:
		y -= b.z * exp(-(Vector2(b.x, b.y) - p).length_squared() / (2.0 * b.w * b.w))
	for r in ramps:
		var z := p.y - r.y
		if absf(z) < r.w * 3:
			var side := (p.x - r.x) / 16.0
			y += r.z * exp(-side * side) * (exp(-z * z / (r.w * r.w)) if z < 0 else exp(-z * z / 14.0))
	return y


func bottom(w: Vector4) -> float:
	near = PackedVector4Array(wells.filter(func(o): return Vector2(o.x - w.x, o.y - w.y).length() < 120))
	return height(Vector2(w.x, w.y))
