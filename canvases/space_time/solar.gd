extends RefCounted
## The solar system the ride goes through: what is in it, and where along the song each body lies.
##
## Radii, masses, rotation and orbits are from JPL Solar System Dynamics (ssd.jpl.nasa.gov: physical
## parameters, satellite elements and approximate positions, read 2026-12-24). Nothing here is to scale
## as it stands: distances from the Sun are laid out by their logarithm, sizes by nearly their square root
## and the depth of a well by the logarithm of the energy it takes to leave. The order of all three is true.

const Ride := preload("res://space_time/ride.gd")

const OUTERMOST := 75.0      # Astronomical units, at the start of the song and at its end.
const INNERMOST := 0.25
const DRIFT := 0.06          # Sideways speed on the sheet for each km/s round the Sun.
const NEAREST := 62.0        # How close we come to the Sun, on the sheet,
const PERIHELION := 0.0186   # and in astronomical units: four times its radius from its middle.
const LARGER := 1.7          # Planets are drawn this much larger on the way out, where we fly past them,
const PASSING := 95.0        # Speed past a planet on the way out.
const MOON_TURN := 14.0      # Seconds in which the innermost moon shown goes round. The others keep the true ratio.

# name, distance from the Sun (au), radius (km), escape speed (km/s), rotation (days), tilt (degrees), kind, color, second color
const BODIES := [
	["Eris", 67.9, 1200, 1.36, 1.079, 0, "crater", Color(0.86, 0.90, 1.0), Color(0.6, 0.66, 0.8)],
	["Makemake", 45.4, 714, 0.76, 0.937, 0, "crater", Color(1.0, 0.72, 0.56), Color(0.8, 0.45, 0.35)],
	["Haumea", 43.1, 715, 0.78, 0.1631, 28, "crater", Color(0.82, 0.93, 1.0), Color(0.9, 0.4, 0.35)],
	["Pluto", 39.5, 1188.3, 1.21, -6.3872, 119.6, "pluto", Color(1.0, 0.80, 0.62), Color(1.0, 0.95, 0.88)],
	["Neptune", 30.07, 24764, 23.56, 0.67125, 28.32, "neptune", Color(0.25, 0.48, 1.0), Color(0.75, 0.9, 1.0)],
	["Uranus", 19.19, 25559, 21.38, -0.71833, 97.77, "uranus", Color(0.45, 0.95, 0.97), Color(0.8, 1.0, 1.0)],
	["Saturn", 9.537, 60268, 36.09, 0.44401, 26.73, "saturn", Color(1.0, 0.85, 0.55), Color(0.9, 0.62, 0.32)],
	["Jupiter", 5.203, 71492, 60.20, 0.41354, 3.13, "jupiter", Color(1.0, 0.82, 0.62), Color(1.0, 0.45, 0.22)],
	["Ceres", 2.77, 469.7, 0.51, 0.378, 4, "crater", Color(0.75, 0.78, 0.85), Color(1.0, 1.0, 1.0)],
	["Vesta", 2.36, 262.7, 0.36, 0.2226, 29, "crater", Color(0.95, 0.88, 0.75), Color(0.7, 0.6, 0.5)],
	["Mars", 1.524, 3396.19, 5.03, 1.02596, 25.19, "mars", Color(1.0, 0.42, 0.20), Color(1.0, 0.93, 0.88)],
	["Earth", 1.0, 6378.14, 11.19, 0.99727, 23.44, "earth", Color(0.22, 0.55, 1.0), Color(0.45, 1.0, 0.55)],
	["Venus", 0.7233, 6051.8, 10.36, -243.018, 177.36, "venus", Color(1.0, 0.86, 0.48), Color(1.0, 0.96, 0.78)],
	["Mercury", 0.3871, 2440.53, 4.25, 58.6462, 0.03, "mercury", Color(0.85, 0.76, 0.68), Color(1.0, 0.9, 0.75)],
]

# name, distance from its planet (km), days to go round, radius (km), GM (km3/s2), kind, color
const MOONS := {
	"Pluto": [["Charon", 19596, 6.387, 606, 106.1, "crater", Color(0.8, 0.78, 0.78)]],
	"Neptune": [["Proteus", 117646, 1.122, 210, 2.58, "crater", Color(0.6, 0.62, 0.7)],
		["Triton", 354759, -5.877, 1352.6, 1428.5, "cracks", Color(1.0, 0.82, 0.80)]],
	"Uranus": [["Miranda", 129900, 1.413, 235.8, 4.3, "cracks", Color(0.8, 0.85, 0.9)],
		["Ariel", 190900, 2.520, 578.9, 83.5, "cracks", Color(0.88, 0.92, 0.95)],
		["Umbriel", 266000, 4.144, 584.7, 85.1, "crater", Color(0.55, 0.58, 0.65)],
		["Titania", 436300, 8.706, 788.9, 227, "crater", Color(0.85, 0.8, 0.8)],
		["Oberon", 583500, 13.463, 761.4, 205.3, "crater", Color(0.85, 0.72, 0.68)]],
	"Saturn": [["Enceladus", 238000, 1.370, 252.1, 7.21, "cracks", Color(0.9, 0.97, 1.0)],
		["Tethys", 294700, 1.888, 531.1, 41.2, "crater", Color(0.92, 0.92, 0.95)],
		["Dione", 377400, 2.737, 561.4, 73.1, "crater", Color(0.88, 0.9, 0.95)],
		["Rhea", 527100, 4.518, 763.8, 153.9, "crater", Color(0.9, 0.88, 0.85)],
		["Titan", 1221900, 15.945, 2574.7, 8978, "haze", Color(1.0, 0.66, 0.22)]],
	"Jupiter": [["Io", 421800, 1.7627, 1821.5, 5959.9, "io", Color(1.0, 0.9, 0.35)],
		["Europa", 671100, 3.5255, 1560.8, 3202.7, "cracks", Color(1.0, 0.9, 0.82)],
		["Ganymede", 1070400, 7.1556, 2631.2, 9887.8, "crater", Color(0.8, 0.74, 0.68)],
		["Callisto", 1882700, 16.6904, 2410.3, 7179.3, "crater", Color(0.66, 0.6, 0.58)]],
	"Mars": [["Phobos", 9375, 0.3187, 11.08, 0.00071, "crater", Color(0.75, 0.66, 0.6)],
		["Deimos", 23457, 1.2625, 6.2, 0.0001, "crater", Color(0.8, 0.72, 0.64)]],
	"Earth": [["Moon", 384400, 27.322, 1737.4, 4902.8, "moon", Color(0.9, 0.9, 0.95)]],
}

# How far the rings reach, in radii of the planet.
const RAIL := Vector2(1.93, 2.06)      # Where the rings of Saturn are ridden: the last of ring B, and over the gap the first of ring A.
const RINGS := {"Jupiter": 1.81, "Saturn": 2.27, "Uranus": 2.0, "Neptune": 2.54}

var ride: Ride
var bodies: Array[Dictionary] = []     # Inwards. See place_bodies.
var knots: Array[Vector2] = []         # Where in the ride (0 to 1) each share of the way to the Sun lies.
var sun: Vector2                       # Its place on the sheet, past the end of the road.
var whole := 1.0                       # The length of the way, without the circles inside the great wells.
var back := PackedVector2Array()       # On the way out: distance from the Sun on the sheet, and its share.


func _init(r: Ride) -> void:
	ride = r
	whole = progress(minf(ride.map.length, ride.sun_time))
	if ride.map.route:
		take_route()
		return
	give_bowls()
	var end := ride.place(ride.map.length)
	sun = end + Vector2(0, 150)
	place_bodies()


# ---------------------------------------------------------------- a journey laid out by the map

func take_route() -> void:
	var goes_round := ride.sun_time < INF
	sun = ride.place(minf(ride.sun_time, ride.map.length))
	if goes_round:
		var h := ride.heading_at(ride.sun_time)
		sun += Vector2(-cos(h), sin(h)) * NEAREST
	else:
		sun += Vector2(0, 150)
	var out := {}
	knots = [Vector2.ZERO]
	var side := 1.0
	for r in ride.map.route:
		if r.has("sun"):
			out = r.get("out", {})
		if not r.has("body") or r.has("moon"):
			continue
		var i := BODIES.find_custom(func(b): return b[0] == r.body)
		knots.append(Vector2(share(BODIES[i][1]), progress(r.at) / whole))
		var n := ride.bowls.find_custom(func(b): return b.from == r.at and r.to > r.at)
		if n >= 0:
			ride.bowls[n].planet = i
		var body := body_of(i)
		if n >= 0:
			body.time = (r.at + r.to) / 2
			body.place = Vector2(ride.bowls[n].x, ride.bowls[n].z)
			body.still = r.to + 10.0        # We go with it while we circle it.
			for b in ride.bowls:
				if b.moon and b.body == r.body:
					body.still = maxf(body.still, b.to + 10.0)
			if ride.bowls[n].rings:
				body.size = ride.bowls[n].radius / RAIL.x
		else:
			side = -side
			body.time = r.at
			body.place = ride.place(r.at) + Vector2(side * maxf(body.size + 6.0, body.size * body.rings + 3.0), 0)
			body.drift = 29.78 / sqrt(BODIES[i][1]) * DRIFT / body.place.distance_to(sun)
		add_moons(body)
		bodies.append(body)
	knots.append(Vector2(share(PERIHELION) if goes_round else 1.0, 1.0))
	if goes_round:
		come_back(out)


## The way out crosses every orbit again. By then each planet has moved on, and we meet it there: the outer
## ones have had the longest for the same angle, so they go slowest, as they do.
func come_back(times: Dictionary) -> void:
	var t0 := ride.sun_time + Ride.WHIP + 0.05
	var a := ride.place(t0)
	var h := ride.heading_at(t0)
	var dir := Vector2(sin(h), cos(h))
	var w := a - sun
	var way := func(r: float) -> float: return -w.dot(dir) + sqrt(w.dot(dir) * w.dot(dir) - w.length_squared() + r * r)
	back = [Vector2(NEAREST, share(PERIHELION))]
	var stops: Array[Vector3] = []
	var side := 1.0
	for i in range(bodies.size() - 1, -1, -1):
		var body := bodies[i]
		var r: float = body.place.distance_to(sun)
		back.append(Vector2(r, share(body.au)))
		if not times.has(body.name):
			continue
		side = -side
		body.out = float(times[body.name])
		stops.append(Vector3(body.out, way.call(r), PASSING))
		var beside: float = body.size * LARGER * maxf(1.0, body.rings) + 8.0
		var there: Vector2 = a + dir * way.call(r) + Vector2(-dir.y, dir.x) * side * beside
		body.swing = (body.place - sun).angle_to(there - sun)
		body.out_place = sun + (there - sun).normalized() * r
	var last := stops[-1]
	stops.append(Vector3(ride.map.length + 20, last.y + PASSING * 2 * (ride.map.length + 20 - last.x), PASSING * 2))
	ride.lay_out(stops)


## Where a great well lies at a moment, its depth and its radius.
func bowl_at(b: Dictionary, t: float) -> Vector4:
	var p := Vector2(b.x, b.z)
	if ride.map.route:
		for body in bodies:
			if body.name == b.body:
				p = place_at(body, t)
				for m in body.moons:
					if m.name == b.moon:
						p = moon_place(body, m, t)
	return Vector4(p.x, p.y, b.depth, b.radius)


## Which way the axis of a body points. They all lean the same way, partly towards us, so that rings are seen from above.
static func axis_of(body: Dictionary) -> Basis:
	return Basis(Vector3(-0.77, 0, 0.64).normalized(), body.tilt)


## A point on the rings of a planet, from its middle, in the direction wanted as seen from above.
static func on_rings(body: Dictionary, towards: Vector2, radii: float) -> Vector3:
	var n := axis_of(body) * Vector3.UP
	return Vector3(towards.x, -(n.x * towards.x + n.z * towards.y) / n.y, towards.y).normalized() * radii * body.size


# ---------------------------------------------------------------- a place for everything in a single song


static func size_of(km: float) -> float:
	return maxf(0.6, 1.7 * pow(km / 1000.0, 0.47))


static func depth_of(escape: float) -> float:
	return 1.5 + (log(escape * escape * 5e5) / log(10.0) - 2.0) * 1.15


## How far in a distance from the Sun lies: 0 is where the song starts, 1 where it ends.
static func share(au: float) -> float:
	return log(OUTERMOST / au) / log(OUTERMOST / INNERMOST)


## The way ridden, with the time in a great well standing still.
func progress(t: float) -> float:
	var d := ride.distance(t) - ride.distance(0)
	for b in ride.bowls:
		d -= ride.distance(clampf(t, b.from, b.to)) - ride.distance(b.from)
	return d


func time_of(part: float) -> float:
	var low := 0.0
	var high: float = ride.map.length
	for i in 30:
		var middle := (low + high) / 2
		if progress(middle) < part * whole:
			low = middle
		else:
			high = middle
	return high


## Distance from the Sun at a moment, in astronomical units.
func au_at(t: float) -> float:
	if t > ride.sun_time:
		var r := ride.place(t).distance_to(sun)
		var k := clampi(back.size() - 2, 0, back.size())
		for i in back.size() - 1:
			if r < back[i + 1].x:
				k = i
				break
		var s := remap(r, back[k].x, back[k + 1].x, back[k].y, back[k + 1].y)
		return OUTERMOST * pow(INNERMOST / OUTERMOST, s)
	var x := clampf(progress(t) / whole, 0, 1)
	for i in knots.size() - 1:
		if x <= knots[i + 1].y:
			var s := remap(x, knots[i].y, knots[i + 1].y, knots[i].x, knots[i + 1].x)
			return OUTERMOST * pow(INNERMOST / OUTERMOST, s)
	return INNERMOST if ride.sun_time == INF else PERIHELION


## Each great well belongs to the planet that lies nearest to it, and the rest of the way is stretched to fit.
func give_bowls() -> void:
	var fit := range(4, BODIES.size() - 1).filter(func(i): return BODIES[i][2] > 3000)
	var best := []
	var least := INF
	var tries := []
	if ride.bowls.size() == 1:
		tries = Array(fit).map(func(i): return [i])
	elif ride.bowls.size() == 2:
		for i in fit:
			for k in fit:
				if k > i:
					tries.append([i, k])
	for one in tries:
		var off := 0.0
		for n in one.size():
			off += absf(share(BODIES[one[n]][1]) - progress(ride.bowls[n].from) / whole)
			if BODIES[one[n]][0] in ["Jupiter", "Saturn", "Earth"]:
				off -= 0.06
		if off < least:
			least = off
			best = one
	knots = [Vector2.ZERO]
	for n in best.size():
		ride.bowls[n].planet = best[n]
		knots.append(Vector2(share(BODIES[best[n]][1]), clampf(progress(ride.bowls[n].from) / whole, 0.02 + n * 0.02, 0.98)))
	knots.append(Vector2.ONE)


## The planets come first; a short song has no room for all of the small ones.
func place_bodies() -> void:
	const FIRST := ["Jupiter", "Saturn", "Earth", "Mars", "Neptune", "Uranus", "Venus", "Mercury", "Pluto", "Ceres", "Eris", "Haumea", "Makemake", "Vesta"]
	var found := {}
	for with_bowl: bool in [true, false]:
		for name: String in FIRST:
			var i := BODIES.find_custom(func(b): return b[0] == name)
			var body := body_of(i)
			if with_bowl == body.bowl.is_empty():
				continue
			if with_bowl:
				body.time = (body.bowl.from + body.bowl.to) / 2
				body.place = Vector2(body.bowl.x, body.bowl.z)
				found[i] = body
				continue
			var wanted := time_of(between(share(BODIES[i][1])))
			var times := [on_the_music(wanted), wanted]
			for k in range(1, 40):
				times.append(wanted + k * 0.4)
				times.append(wanted - k * 0.4)
			for t: float in times:
				if is_free(i, body, t, found):
					body.time = t
					found[i] = body
					break
	var side := 1.0
	for i in BODIES.size():
		if not found.has(i):
			continue
		var body: Dictionary = found[i]
		if not body.bowl:
			side = -side
			var near: float = maxf(body.size + 6.0, body.size * body.rings + 3.0)
			if ride.rails.any(func(r): return body.time > r.from - 3 and body.time < r.to + 3):
				near += 5.0
			body.place = ride.place(body.time) + Vector2(side * near, 0)
			body.drift = 29.78 / sqrt(BODIES[i][1]) * DRIFT / body.place.distance_to(sun)
		add_moons(body)
		bodies.append(body)


func body_of(i: int) -> Dictionary:
	var b: Array = BODIES[i]
	var body := {name = b[0], au = b[1], km = b[2], size = size_of(b[2]), depth = depth_of(b[3]), spin = b[4], tilt = deg_to_rad(b[5]), kind = b[6],
			color = b[7], second = b[8], rings = RINGS.get(b[0], 0.0), moons = [], bowl = {}, drift = 0.0}
	body.width = 3.2 + body.size * 0.95
	for w in ride.bowls:
		if w.get("planet", -1) == i:
			body.bowl = w
			body.size = w.radius * (0.30 if body.rings > 2.1 else 0.40)
	return body


## Whether a body can be passed at a time: in its order, with room on the sheet, and not in a great well.
func is_free(i: int, body: Dictionary, t: float, found: Dictionary) -> bool:
	if t < 1.5 or t > ride.map.length - 1.5 or ride.in_bowl(t):
		return false
	var p := ride.place(t)
	for w in ride.bowls:
		if p.distance_to(Vector2(w.x, w.z)) < w.radius * 2.6 + body.width * 1.5:
			return false
	for k: int in found:
		var other: Dictionary = found[k]
		if (k < i) != (other.time < t):
			return false
		if not other.bowl and p.distance_to(ride.place(other.time)) < (body.width + other.width) * 2.2 + 8.0:
			return false
	return true


func between(s: float) -> float:
	for i in knots.size() - 1:
		if s <= knots[i + 1].x:
			return remap(s, knots[i].x, knots[i + 1].x, knots[i].y, knots[i + 1].y)
	return 1.0


## A planet is passed as a part of the song begins, if one begins nearby.
func on_the_music(t: float) -> float:
	var best := ride.measure_before(t)
	var near := minf(8.0, ride.map.length * 0.03)
	for s in ride.map.sections:
		if absf(s.start - t) < near and s.start > 3:
			near = absf(s.start - t)
			best = s.start
	return best


func add_moons(body: Dictionary) -> void:
	var list: Array = MOONS.get(body.name, [])
	for i in list.size():
		var m: Array = list[i]
		var moon := {name = m[0], size = size_of(m[3]), kind = m[5], color = m[6], turn = MOON_TURN * m[2] / absf(list[0][2]), phase = 0.0,
				depth = depth_of(sqrt(2.0 * m[4] / m[3])) * 0.45}
		moon.width = 2.0 + moon.size * 0.9
		# In a great well the moons go round outside the ride, and otherwise nearly as far out as they are.
		if body.bowl:
			moon.reach = body.bowl.radius * (1.7 + 0.45 * i)
		else:
			moon.reach = body.size * maxf(1.5 + 0.55 * i, maxf(body.rings + 0.35, 1.0 + 0.5 * pow(m[1] / body.km, 0.45))) + moon.size
		# It sets out from where it keeps clear of us.
		var most := -1.0
		for k in 24:
			moon.phase = k * TAU / 24
			var least := INF
			for s in range(-24, 25):
				var t: float = body.time + s * 0.5
				if body.bowl:
					t = lerpf(body.bowl.from - 3, body.bowl.to + 3, (s + 24) / 48.0)
				least = minf(least, moon_place(body, moon, t).distance_to(ride.place(t)) - moon.size)
			if least > most:
				most = least
				moon.best = moon.phase
		moon.phase = moon.best
		for w in ride.bowls:              # One with a great well of its own stands where the ride goes round it.
			if w.get("moon", "") == m[0]:
				var off: Vector2 = Vector2(w.x, w.z) - body.place
				moon.bowl = w
				moon.size = w.radius * 0.40
				moon.reach = off.length()
				moon.phase = atan2(-off.y, off.x)
		body.moons.append(moon)


## Round the Sun, the way they all go: seen from out here, to the right.
func place_at(body: Dictionary, t: float) -> Vector2:
	if body.has("swing"):
		var from: float = body.get("still", body.time)
		var u: float = (t - from) / (body.out - from)
		if body.bowl:
			const E := 0.04                # It moves off gently.
			u = 0.0 if u < 0 else (u * u / (2 * E) if u < E else u - E / 2) / (1 - E / 2)
		return sun + (body.place - sun).rotated(body.swing * u)
	return sun + (body.place - sun).rotated(-body.drift * (t - body.time))


## How something at a place that is passed at a moment goes round the Sun, on the sheet.
func orbiting(p: Vector2, t: float) -> Vector2:
	var out := (p - sun).normalized()
	return Vector2(out.y, -out.x) * 29.78 / sqrt(au_at(t)) * DRIFT


func moon_place(body: Dictionary, moon: Dictionary, t: float) -> Vector2:
	var since: float = t - body.time
	if moon.has("bowl"):
		since = maxf(0.0, t - body.still)
	var a: float = moon.phase + since / moon.turn * TAU
	return place_at(body, t) + Vector2(cos(a), -sin(a)) * moon.reach


## The wells of a body and its moons at a moment. A great well is made by the ride itself.
func wells_of(body: Dictionary, t: float) -> Array[Vector4]:
	var out: Array[Vector4] = []
	var p := place_at(body, t)
	if not body.bowl:
		out.append(Vector4(p.x, p.y, body.depth, body.width))
	for m in body.moons:
		if m.has("bowl"):
			continue
		var q := moon_place(body, m, t)
		out.append(Vector4(q.x, q.y, m.depth, m.width))
	return out


func wells_near(p: Vector2, t: float, zero := Vector2.ZERO) -> Array[Vector4]:
	var out: Array[Vector4] = []
	for body in bodies:
		if place_at(body, t).distance_to(p) < 330:
			for w in wells_of(body, t):
				out.append(Vector4(w.x - zero.x, w.y - zero.y, w.z, w.w))
	return out


## How crowded with small bodies a distance from the Sun is: the two belts, and little elsewhere.
static func crowd(au: float) -> float:
	return maxf(smoothstep(1.9, 2.3, au) * (1 - smoothstep(3.1, 3.6, au)), 0.8 * smoothstep(36, 40, au) * (1 - smoothstep(48, 56, au)))
