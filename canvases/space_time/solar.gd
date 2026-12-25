extends RefCounted
## The solar system the flight goes through: which world lies in which well, how it looks, and the small bodies between.
##
## Radii, masses, rotation and orbits are from JPL Solar System Dynamics (ssd.jpl.nasa.gov: physical
## parameters, satellite elements and approximate positions, read 2026-12-24). How far everything is from us, and so how large
## it looks, is worked out in journey.gd. In the picture larger worlds are larger.

const Flight := preload("res://space_time/flight.gd")
const Land := preload("res://space_time/land.gd")
const Journey := preload("res://space_time/journey.gd")

const SUN_SIZE := 0.5        # The Sun's radius, against how near we come to its middle.
const TOGETHER := 95.0       # A planet's moons are met within so many seconds before it and after it.
const HEIGHT := 20000.0     # Kilometers over the ground at which we pass every world, so that a large one looks large and a small one small.
const APART := 62.0          # Seconds from one planet to the next, at least, in a song without a route.
const RAIL := 1.985          # The gap in the rings of Saturn, in radii of the planet. We fly along both its edges.
const SCALE := Flight.SCALE
const CELL := 4100.0 * SCALE  # Our way is cut into squares of this size, to look for what lies near it.
const STEP := 15                     # Of the samples of our way, how many we go on at a time to keep things clear of it.
const PATCH := 12.0          # The rocks are drawn in patches of so many seconds of flight.

# name, distance from the Sun (au), radius (km), escape speed (km/s), rotation (days), tilt (degrees)
const BODIES := [
	["Eris", 67.9, 1200, 1.36, 1.079, 0],
	["Makemake", 45.4, 714, 0.76, 0.937, 0],
	["Haumea", 43.1, 715, 0.78, 0.1631, 28],
	["Pluto", 39.5, 1188.3, 1.21, 6.3872, 119.6],
	["Neptune", 30.07, 24764, 23.56, 0.67125, 28.32],
	["Uranus", 19.19, 25559, 21.38, -0.71833, 97.77],
	["Saturn", 9.537, 60268, 36.09, 0.44401, 26.73],
	["Jupiter", 5.203, 71492, 60.20, 0.41354, 3.13],
	["Ceres", 2.77, 469.7, 0.51, 0.378, 4],
	["Vesta", 2.36, 262.7, 0.36, 0.2226, 29],
	["Mars", 1.524, 3396.19, 5.03, 1.02596, 25.19],
	["Earth", 1.0, 6378.14, 11.19, 0.99727, 23.44],
	["Venus", 0.7233, 6051.8, 10.36, -243.018, 177.36],
	["Mercury", 0.3871, 2440.53, 4.25, 58.6462, 0.03],
]

# name, distance from its planet (km), days to go round, radius (km), GM (km3/s2)
const MOONS := {
	"Pluto": [["Charon", 19596, 6.387, 606, 106.1]],
	"Neptune": [["Triton", 354759, -5.877, 1352.6, 1428.5]],
	"Uranus": [["Miranda", 129900, 1.413, 235.8, 4.3],
		["Ariel", 190900, 2.520, 578.9, 83.5],
		["Umbriel", 266000, 4.144, 584.7, 85.1],
		["Titania", 436300, 8.706, 788.9, 227],
		["Oberon", 583500, 13.463, 761.4, 205.3]],
	"Saturn": [["Enceladus", 238000, 1.370, 252.1, 7.21],
		["Tethys", 294700, 1.888, 531.1, 41.2],
		["Dione", 377400, 2.737, 561.4, 73.1],
		["Rhea", 527100, 4.518, 763.8, 153.9],
		["Titan", 1221900, 15.945, 2574.7, 8978]],
	"Jupiter": [["Io", 421800, 1.7627, 1821.5, 5959.9],
		["Europa", 671100, 3.5255, 1560.8, 3202.7],
		["Ganymede", 1070400, 7.1556, 2631.2, 9887.8],
		["Callisto", 1882700, 16.6904, 2410.3, 7179.3]],
	"Mars": [["Phobos", 9375, 0.3187, 11.08, 0.00071],
		["Deimos", 23457, 1.2625, 6.2, 0.0001]],
	"Earth": [["Moon", 384400, 27.322, 1737.4, 4902.8]],
}

# Where the north pole of each points: right ascension and declination (degrees), as the IAU gives them. The regular moons
# stand as their planet does. North is the side of the plane of the planets the Earth's north is on, so Venus and Uranus turn backwards.
const POLES := {
	"Mercury": [281.01, 61.42], "Venus": [272.76, 67.16], "Earth": [0.0, 90.0], "Mars": [317.68, 52.89],
	"Jupiter": [268.06, 64.50], "Saturn": [40.59, 83.54], "Uranus": [257.31, -15.18], "Neptune": [299.36, 43.46],
	"Pluto": [132.99, -6.16], "Moon": [269.99, 66.54], "Triton": [303.5, 21.0],
}

# How far the rings reach, in radii of the planet.
const RINGS := {"Jupiter": 1.81, "Saturn": 2.27, "Uranus": 2.0, "Neptune": 2.54}

# What each world is drawn with: map, tint, how rough its ground is, its air (color, and in alpha how thick).
# Eris, Makemake, Haumea and Vesta have no map that could be used: they wear the ground of a world like them, in their own color.
const LOOKS := {
	"Eris": ["rhea", Color(1.25, 1.22, 1.2), 0.8, Color(0, 0, 0, 0)],
	"Makemake": ["callisto", Color(1.9, 1.35, 1.1), 0.5, Color(0, 0, 0, 0)],
	"Haumea": ["tethys", Color(1.15, 1.17, 1.2), 0.8, Color(0, 0, 0, 0)],
	"Pluto": ["pluto", Color(1, 1, 1), 0.8, Color(0.35, 0.55, 1.0, 0.25)],
	"Neptune": ["neptune", Color(1, 1, 1), 0.0, Color(0.55, 0.82, 1.0, 0.7)],
	"Uranus": ["uranus", Color(1, 1, 1), 0.0, Color(0.60, 0.90, 1.0, 0.7)],
	"Saturn": ["saturn", Color(1, 1, 1), 0.0, Color(1.0, 0.85, 0.60, 0.6)],
	"Jupiter": ["jupiter", Color(1, 1, 1), 0.0, Color(1.0, 0.80, 0.62, 0.5)],
	"Ceres": ["ceres", Color(0.85, 0.86, 0.88), 1.0, Color(0, 0, 0, 0)],
	"Vesta": ["phobos", Color(1.1, 1.0, 0.9), 1.0, Color(0, 0, 0, 0)],
	"Mars": ["mars", Color(1, 1, 1), 0.7, Color(1.0, 0.62, 0.42, 0.45)],
	"Earth": ["earth", Color(1, 1, 1), 0.25, Color(0.32, 0.58, 1.0, 1.0)],
	"Venus": ["venus", Color(1, 1, 1), 0.0, Color(1.0, 0.88, 0.62, 0.9)],
	"Mercury": ["mercury", Color(1, 1, 1), 0.9, Color(0, 0, 0, 0)],
	"Titan": ["titan", Color(1, 1, 1), 0.0, Color(1.0, 0.76, 0.46, 1.0)],
	"Triton": ["triton", Color(1, 1, 1), 0.7, Color(0.5, 0.6, 1.0, 0.12)],
	"Io": ["io", Color(1, 1, 1), 0.5, Color(0, 0, 0, 0)],
	"Moon": ["moon", Color(1.1, 1.1, 1.1), 1.0, Color(0, 0, 0, 0)],
}

# Maps that are colored too strongly, and the color of that world to the eye, over the mean brightness of its map. Neptune is nearly
# as pale as Uranus (Irwin and others, 2024), Venus a yellowish white, Titan a dull orange.
const PLAIN := {
	"Neptune": Vector4(2.223, 3.842, 4.597, 0.9),
	"Venus": Vector4(1.564, 1.418, 1.077, 0.9),
	"Titan": Vector4(1.776, 1.011, 0.308, 0.9),
}

var flight: Flight
var worlds: Array[Dictionary] = []     # One in each well of our way. See add_world.
var sun_x := 0.0
var sun_z := 0.0
var start := 1.0                       # How far from the Sun the journey begins.
var patches: Array[Dictionary] = []    # Rocks: x, z, places, colors
var journey: Journey                   # How far we truly are from everything.
var dice := RandomNumberGenerator.new()
var trail := {}                        # Our way, cut into squares, to keep things clear of it.


func _init(f: Flight) -> void:
	flight = f
	dice.seed = 11
	var goes_round := flight.legs.find_custom(func(w): return w.sun)
	if goes_round >= 0:
		sun_x = flight.legs[goes_round].x
		sun_z = flight.legs[goes_round].z
	else:                          # The song ends before we reach it.
		var h: float = flight.flights[-1].heading
		sun_x = flight.px[-1] + sin(h) * 120000.0 * SCALE
		sun_z = flight.pz[-1] + cos(h) * 120000.0 * SCALE
	start = from_sun(flight.px[0], flight.pz[0])
	for n in range(0, flight.count, STEP):
		var key := Vector2i(floori(flight.px[n] / CELL), floori(flight.pz[n] / CELL))
		if not trail.has(key):
			trail[key] = PackedInt32Array()
		trail[key].append(n)
	name_wells()
	scatter_rocks()


## A direction in the sky, from right ascension and declination, along the plane of the planets: z to the spring point, y to its north.
static func pole_of(at: Array) -> Vector3:
	var a := deg_to_rad(at[0])
	var d := deg_to_rad(at[1])
	var e := deg_to_rad(23.4392911)
	var v := Vector3(cos(d) * cos(a), cos(d) * sin(a), sin(d))
	return Vector3(v.y * cos(e) + v.z * sin(e), v.z * cos(e) - v.y * sin(e), v.x).normalized()


static func upright(up: Vector3) -> Basis:
	var side := up.cross(Vector3(0, 0, 1) if absf(up.z) < 0.9 else Vector3(1, 0, 0)).normalized()
	return Basis(side, up, side.cross(up))


func from_sun(x: float, z: float) -> float:
	return sqrt((x - sun_x) * (x - sun_x) + (z - sun_z) * (z - sun_z))


## The slope towards the Sun under a place.
func fall(x: float, z: float) -> float:
	return Land.fall(from_sun(x, z), start)


# ---------------------------------------------------------------- which world lies in which well

func name_wells() -> void:
	var legs := flight.legs
	var middle := func(w: Dictionary) -> float: return (w.from + w.to) / 2
	if flight.map.route.is_empty():      # As many planets as there is time for, in their order.
		var order := Journey.ORBITS.keys()
		order.reverse()
		var many := clampi(int(flight.map.length / APART), 1, order.size())
		var some := ["Jupiter", "Saturn", "Earth", "Mars", "Neptune", "Venus", "Uranus", "Mercury"].slice(0, many)
		some.sort_custom(func(a, b): return order.find(a) < order.find(b))
		for i in some.size():
			var wanted: float = (i + 0.4) * flight.map.length / some.size()
			var best := {}
			for w in legs:
				if w.body == "" and (best.is_empty() or absf(middle.call(w) - wanted) < absf(middle.call(best) - wanted)):
					best = w
			if best:
				best.body = some[i]
	# The moons lie in the wells nearest to their planet, the inner ones nearer.
	var planets := legs.filter(func(w): return MOONS.has(w.body))
	for w: Dictionary in planets:
		var near := legs.filter(func(o): return o.body == "" and absf(middle.call(o) - middle.call(w)) < TOGETHER and o.from < flight.sun_time \
				and legs.all(func(p): return au_of(p.body) <= 0 or p == w or absf(middle.call(o) - middle.call(p)) > 1.6 * absf(middle.call(o) - middle.call(w))))
		near.sort_custom(func(a, b): return absf(middle.call(a) - middle.call(w)) < absf(middle.call(b) - middle.call(w)))
		var moons: Array = MOONS[w.body].filter(func(m): return Journey.MOONS.has(m[0]) and legs.all(func(o): return o.body != m[0]))
		for k in mini(moons.size(), near.size()):
			near[k].body = moons[k][0]
	for w: Dictionary in planets:
		order_moons(w.body)
	for i in legs.size():
		if legs[i].body and not legs[i].sun:
			add_world(legs[i], i)
	plan_journey()
	for i in legs.size():                # Elsewhere there is nothing, but in the belts there are small bodies.
		if legs[i].body == "" and crowd(au_at((legs[i].from + legs[i].to) / 2)) > 0.3:
			add_world(legs[i], i)


## Where a world truly is.
static func truly(name: String) -> Journey.Place:
	var home := Journey.planet(system_of(name))
	var at: Array = Journey.MOONS.get(name, [0.0, 0.0, 0.0])
	return Journey.Place.new(home.x + at[0], home.y + at[1], home.z + at[2])


## We go straight from one moon to the next, and their planet must not stand in the way: they come in the order that keeps us
## furthest from it.
func order_moons(planet: String) -> void:
	var named := flight.legs.filter(func(w): return w.body != "")
	var ours := named.filter(func(w): return w.body != planet and system_of(w.body) == planet)
	if ours.is_empty():
		return
	var orders: Array[Array] = [[]]
	for w in ours:
		var more: Array[Array] = []
		for o in orders:
			for k in o.size() + 1:
				var n := o.duplicate()
				n.insert(k, w.body)
				more.append(n)
		orders = more
	var best: Array = ours.map(func(w): return w.body)
	var most := -1.0
	for o in [best] + orders:
		for k in ours.size():
			ours[k].body = o[k]
		var least := INF
		for k in named.size() - 1:
			var a: String = named[k].body
			var b: String = named[k + 1].body
			if a != planet and b != planet and planet in [system_of(a), system_of(b)]:
				least = minf(least, passes(truly(a), truly(b), Journey.planet(planet)) / km_of(planet))
		if minf(least, 6.0) > most + 0.01:        # Further than that is far enough.
			most = minf(least, 6.0)
			best = o
	for k in ours.size():
		ours[k].body = best[k]


## How near the straight way from one place to another comes to a third.
static func passes(a: Journey.Place, b: Journey.Place, by: Journey.Place) -> float:
	var long := a.far(b)
	var way := a.way_to(b)
	var along := clampf((by.x - a.x) * way.x + (by.y - a.y) * way.y + (by.z - a.z) * way.z, 0.0, long)
	return a.beside(way, along).far(by)


func plan_journey() -> void:
	var met: Array[Dictionary] = []
	for i in flight.legs.size():
		var w := flight.legs[i]
		if w.sun:
			met.append({name = "Sun", leg = i, from = w.from, to = w.to, place = Journey.Place.new(), km = Journey.SUN, x = w.x, z = w.z, size = w.near * SUN_SIZE})
		elif w.body:
			var found := worlds.filter(func(o): return o.leg == i)
			met.append({name = w.body, leg = i, from = w.from, to = w.to, place = Journey.planet(w.body), km = found[0].km, x = w.x, z = w.z, size = found[0].size})
	for m in met:
		var home := system_of(m.name)
		if home != m.name:
			m.place = truly(m.name)
	journey = Journey.new(flight, met)
	for w in worlds:
		w.place = met[met.find_custom(func(o): return o.leg == w.leg)].place


## The planet that a moon goes round, or the world itself.
static func system_of(name: String) -> String:
	for planet: String in MOONS:
		if MOONS[planet].any(func(m): return m[0] == name):
			return planet
	return name


## Distance from the Sun at a moment, in astronomical units.
func au_at(t: float) -> float:
	return journey.au_at(t)


static func km_of(name: String) -> float:
	return BODIES[BODIES.find_custom(func(b): return b[0] == name)][2]


static func au_of(name: String) -> float:
	var i := BODIES.find_custom(func(b): return b[0] == name)
	return BODIES[i][1] if i >= 0 else 0.0


func add_world(w: Dictionary, i: int) -> void:
	if w.sun:
		return
	var world := {name = w.body, leg = i, x = w.x, z = w.z, from = w.from, to = w.to, place = null, tilt = 0.1, spin = 0.5, km = 100.0, shape = Vector3.ONE, rugged = 0.0, seed = float(i), rings = 0.0}
	for b: Array in BODIES:
		if b[0] == w.body:
			world.merge({km = b[2], spin = b[4], tilt = deg_to_rad(b[5]), rings = RINGS.get(w.body, 0.0)}, true)
	for planet: String in MOONS:
		for m: Array in MOONS[planet]:
			if m[0] == w.body:
				world.merge({km = m[3], spin = m[2], planet = planet}, true)
	world.size = w.near * world.km / (world.km + HEIGHT)
	if w.body == "":               # A small body, of those there are thousands of.
		var au := au_at((w.from + w.to) / 2)
		var icy := au > 12
		var h := fposmod(sin(i * 127.1) * 43758.5, 1.0)
		world.size = minf(w.near * lerpf(0.13, 0.20, h), 480.0 * SCALE)
		world.rugged = lerpf(0.5, 1.0, fposmod(h * 7, 1))
		world.shape = Vector3(1.25 + 0.3 * h, 0.85, 1.0)
		world.spin = 0.12 + 0.2 * h
		world.look = [["phobos", "deimos", "ceres"][i % 3] if not icy else ["tethys", "rhea", "umbriel", "oberon"][i % 4],
				Color(0.95, 0.86, 0.78) if not icy else Color(1.0, 0.94, 0.9), 1.2, Color(0, 0, 0, 0)]
	else:
		world.look = LOOKS.get(w.body, [w.body.to_lower(), Color(1.1, 1.1, 1.1), 0.8, Color(0, 0, 0, 0)])
	match w.body:
		"Haumea": world.shape = Vector3(1.38, 0.68, 1.02)
		"Vesta":
			world.shape = Vector3(1.09, 0.85, 1.06)
			world.rugged = 0.25
		"Phobos", "Deimos": world.shape = Vector3(1.2, 0.85, 0.98)
	# It hangs over the floor of its well, about where we pass.
	var nearest := 0
	for k in w.away.size():
		if w.away[k] < w.away[nearest]:
			nearest = k
	var angle: float = w.first + w.sense * w.angles[nearest]
	world.y = flight.relief(w.x + sin(angle) * w.near, w.z + cos(angle) * w.near, i) + 0.12 * w.near
	world.y = maxf(world.y, flight.relief(w.x, w.z, i) + world.size * 1.06)
	# Our way may cross over it again. It hangs where it has the most room, and is no larger than that.
	if not w.rings:
		var stands: float = world.y
		var wide: float = maxf(1.0, world.shape.x) * (1 + 0.5 * world.rugged)
		var most_room := -INF
		for up: float in [0.0, -0.12, -0.24, -0.36, 0.15, 0.3]:
			var y: float = maxf(stands + up * w.near, flight.relief(w.x, w.z, i) + world.size * 0.8)
			var room := (room_at(w.x, y, w.z) - 190) / wide
			if minf(room, world.size) > most_room + 1:
				most_room = minf(room, world.size)
				world.y = y
		world.size = maxf(10.0 * SCALE, most_room)
	var pole: Array = POLES.get(w.body, POLES.get(system_of(w.body), []))
	if pole.is_empty():
		world.axis = Basis(Vector3(-0.77, 0, 0.64).normalized(), world.tilt)
	else:                          # Among the stars. space_time.gd turns it with them.
		world.axis = upright(pole_of(pole))
		world.with_stars = true
	if w.rings:                    # The rings lie where flight.gd says.
		world.size = w.near * 1.047 / RAIL
		world.y = w.stands
		# Our heights are counted from the slope towards the Sun, so the rings lean with it.
		var sx := (fall(w.x + 2000, w.z) - fall(w.x - 2000, w.z)) / 4000
		var sz := (fall(w.x, w.z + 2000) - fall(w.x, w.z - 2000)) / 4000
		var up := Vector3(w.lean * sin(w.highest) - sx, 1, w.lean * cos(w.highest) - sz).normalized()
		var side := up.cross(Vector3(0, 0, 1)).normalized()
		world.axis = Basis(side, up, side.cross(up))
		world.with_stars = false
	worlds.append(world)


# ---------------------------------------------------------------- the small ones

## How far a place is from our way, looking no further than one square.
func clear_of_us(x: float, z: float) -> float:
	var least := CELL * CELL
	var c := Vector2i(floori(x / CELL), floori(z / CELL))
	var at := Vector2(x, z)
	for i in range(-1, 2):
		for k in range(-1, 2):
			for n: int in trail.get(c + Vector2i(i, k), PackedInt32Array()):
				var a := Vector2(flight.px[n], flight.pz[n])
				if n + STEP < flight.count:      # To the line, not to its points: they lie far apart when we are fast.
					least = minf(least, at.distance_squared_to(Geometry2D.get_closest_point_to_segment(at, a, Vector2(flight.px[n + STEP], flight.pz[n + STEP]))))
				else:
					least = minf(least, at.distance_squared_to(a))
	return sqrt(least)


## How near our way comes to a point over the sheet.
func room_at(x: float, y: float, z: float) -> float:
	var least := CELL * CELL
	var at := Vector3(x, y, z)
	var c := Vector2i(floori(x / CELL), floori(z / CELL))
	for i in range(-1, 2):
		for k in range(-1, 2):
			for n: int in trail.get(c + Vector2i(i, k), PackedInt32Array()):
				var a := Vector3(flight.px[n], flight.py[n], flight.pz[n])
				var m := mini(n + STEP, flight.count - 1)
				least = minf(least, at.distance_squared_to(Geometry3D.get_closest_point_to_segment(at, a, Vector3(flight.px[m], flight.py[m], flight.pz[m]))))
	return sqrt(least)


## The two belts, and nothing elsewhere.
static func crowd(au: float) -> float:
	return maxf(smoothstep(1.9, 2.3, au) * (1 - smoothstep(3.1, 3.6, au)), 0.7 * smoothstep(36, 40, au) * (1 - smoothstep(48, 56, au)))


func scatter_rocks() -> void:
	var t := 0.0
	while t < flight.map.length + 10:
		var places: Array[Transform3D] = []
		var colors: Array[Color] = []
		var x0 := flight.at_x(t + PATCH / 2)
		var z0 := flight.at_z(t + PATCH / 2)
		var many := int(110 * crowd(au_at(t)))
		var icy := au_at(t) > 12
		var put := func(x: float, y: float, z: float, size: float) -> void:
			var shape := Vector3(size * dice.randf_range(0.9, 1.5), size * dice.randf_range(0.6, 0.95), size * dice.randf_range(0.8, 1.1))
			var turn := Basis(Vector3(dice.randf_range(-1, 1), dice.randf_range(-1, 1), 0.3).normalized(), dice.randf_range(0, TAU))
			places.append(Transform3D(turn * Basis.from_scale(shape), Vector3(x - x0, y + fall(x, z) - fall(x0, z0), z - z0)))
			var c := Color.from_hsv(dice.randf_range(0.05, 0.11), dice.randf_range(0.12, 0.42), dice.randf_range(0.25, 0.6)) if not icy else Color.from_hsv(dice.randf_range(0.02, 0.10), dice.randf_range(0.05, 0.35), dice.randf_range(0.45, 0.9))
			c.a = dice.randf()
			colors.append(c)
		for k in many:
			var when := t + dice.randf() * PATCH
			var i := flight.leg_at(when)
			var a := dice.randf_range(0, TAU)
			var far := 60.0 + 15000.0 * pow(dice.randf(), 1.8)
			var x := flight.at_x(when) + sin(a) * far
			var z := flight.at_z(when) + cos(a) * far
			var size := 7.0 + 230.0 * pow(dice.randf(), 4.0)
			if clear_of_us(x, z) > size * 1.6 + 290 and flight.legs[i].close.all(func(w): return Vector2(w.x - x, w.z - z).length() > w.near * 0.75):
				put.call(x, flight.relief(x, z, i) + size + dice.randf_range(4, 60) + 900 * SCALE * pow(dice.randf(), 2.5), z, size)
		patches.append({x = x0, z = z0, places = places, colors = colors})
		t += PATCH
