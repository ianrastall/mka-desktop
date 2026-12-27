extends RefCounted
## Where we truly are: the planets stand where they stood on one day, and we go straight from one to the next.
##
## The flight (flight.gd) says when we are at which world and how fast the picture goes by. This says what that means out there:
## how far each world is and how fast we go, in kilometers. Close to a world both are the same thing at another size: a world is
## drawn so many units large, and it is so many kilometers large. On the way between two the kilometers go by faster
## and faster, and slower again before we arrive, so that the whole of the true distance is behind us when we get there.
##
## Every world is then drawn as large as it looks from that distance.
##
## The places are those JPL's Horizons gives (ssd.jpl.nasa.gov/horizons, read 2026-12-24), seen from the Sun, along the plane of the
## Earth's orbit. The orbits from JPL's "Approximate Positions of the Planets" are here to test them.

const AU := 1.495978707e8       # Kilometers.
const LIGHT := 299792.458       # Kilometers a second.
const SUN := 695700.0           # Radius of the Sun.
const DAY := 9854.0             # The day the planets stand still at: noon on 24 December 2026, in days since noon on 1 January 2000.
const EACH := 0.25              # Seconds between the moments that are worked out.
const EDGE := 120.0            # Where the wind of the Sun ends, in au. Voyager 1 crossed it at 121.6 and Voyager 2 at 119.0. We come from there and go there.
const RISES := 14.0             # For how many seconds we gain speed after a world, and lose it before the next.

# In kilometers, at noon on 24 December 2026.
const PLACES := {
	"Mercury": [-14774870.0, -68105350.0, -4210767.0],
	"Venus": [-67987511.0, 83090978.0, 5064768.0],
	"Earth": [-5917229.0, 147020756.0, -9434.0],
	"Mars": [-141268852.0, 200784403.0, 7671538.0],
	"Jupiter": [-591343432.0, 535544266.0, 11005901.0],
	"Saturn": [1366282661.0, 333022126.0, -60186240.0],
	"Uranus": [1291226739.0, 2603451573.0, -7072984.0],
	"Neptune": [4461297868.0, 246298011.0, -107882123.0],
}

# The same for the moons, seen from their planet.
const MOONS := {
	"Moon": [-53005.0, 352049.0, 21598.0],
	"Triton": [-227018.0, -267817.0, -51063.0],
	"Titania": [243705.0, -101724.0, -346418.0],
	"Oberon": [-438248.0, 41044.0, -383093.0],
	"Titan": [-861197.0, 837616.0, -346221.0],
	"Rhea": [167254.0, -447671.0, 221458.0],
	"Miranda": [75842.0, -8132.0, 104973.0],
	"Ariel": [39473.0, 17187.0, 186085.0],
	"Umbriel": [259014.0, -51560.0, 34569.0],
	"Mimas": [-26806.0, -161974.0, 93339.0],
	"Enceladus": [-212267.0, 103627.0, -33757.0],
	"Tethys": [-58790.0, -252537.0, 139919.0],
	"Dione": [-19140.0, 333971.0, -172981.0],
	"Iapetus": [1321480.0, -3249086.0, 481233.0],
	"Io": [420219.0, -9858.0, 5692.0],
	"Europa": [-623572.0, 231637.0, -5510.0],
	"Ganymede": [921677.0, -539217.0, -7111.0],
	"Callisto": [-948461.0, -1635284.0, -63978.0],
}

# Half the long axis (au), eccentricity, inclination, mean longitude, longitude of the perihelion and of the node (degrees),
# each with its change in a century.
const ORBITS := {
	"Mercury": [0.38709927, 0.00000037, 0.20563593, 0.00001906, 7.00497902, -0.00594749, 252.25032350, 149472.67411175, 77.45779628, 0.16047689, 48.33076593, -0.12534081],
	"Venus": [0.72333566, 0.00000390, 0.00677672, -0.00004107, 3.39467605, -0.00078890, 181.97909950, 58517.81538729, 131.60246718, 0.00268329, 76.67984255, -0.27769418],
	"Earth": [1.00000261, 0.00000562, 0.01671123, -0.00004392, -0.00001531, -0.01294668, 100.46457166, 35999.37244981, 102.93768193, 0.32327364, 0.0, 0.0],
	"Mars": [1.52371034, 0.00001847, 0.09339410, 0.00007882, 1.84969142, -0.00813131, -4.55343205, 19140.30268499, -23.94362959, 0.44441088, 49.55953891, -0.29257343],
	"Jupiter": [5.20288700, -0.00011607, 0.04838624, -0.00013253, 1.30439695, -0.00183714, 34.39644051, 3034.74612775, 14.72847983, 0.21252668, 100.47390909, 0.20469106],
	"Saturn": [9.53667594, -0.00125060, 0.05386179, -0.00050991, 2.48599187, 0.00193609, 49.95424423, 1222.49362201, 92.59887831, -0.41897216, 113.66242448, -0.28867794],
	"Uranus": [19.18916464, -0.00196176, 0.04725744, -0.00004397, 0.77263783, -0.00242939, 313.23810451, 428.48202785, 170.95427630, 0.40805281, 74.01692503, 0.04240589],
	"Neptune": [30.06992276, 0.00026291, 0.00859048, 0.00005105, 1.77004347, 0.00035372, -55.12002969, 218.45945325, 44.96476227, -0.32241464, 131.78422574, -0.00508664],
}


## A place in kilometers. Vector3 has too few digits for it.
class Place:
	var x := 0.0
	var y := 0.0
	var z := 0.0

	func _init(a := 0.0, b := 0.0, c := 0.0) -> void:
		x = a
		y = b
		z = c

	func far(o: Place) -> float:
		return sqrt((x - o.x) * (x - o.x) + (y - o.y) * (y - o.y) + (z - o.z) * (z - o.z))

	func way_to(o: Place) -> Vector3:
		var d := far(o)
		if d < 1.0:                # The same place.
			return Vector3(0, 0, 1)
		return Vector3((o.x - x) / d, (o.y - y) / d, (o.z - z) / d)

	func beside(way: Vector3, much: float) -> Place:
		return Place.new(x + way.x * much, y + way.y * much, z + way.z * much)

	func towards(o: Place, u: float) -> Place:
		return Place.new(x + (o.x - x) * u, y + (o.y - y) * u, z + (o.z - z) * u)


## Every world we come to, in order: name, from and to (when we are there), place, km (its radius), x and z (where it stands in the
## picture), size (its radius there). The first and the last have no world: we come from there, and go on to there.
var stops: Array[Dictionary] = []
var ways: Array[Dictionary] = []       # Between each stop and the next: from, long, gone (km behind us at each moment), quick
var flight: RefCounted


func _init(f: RefCounted, met: Array[Dictionary]) -> void:
	flight = f
	var first := met[0]
	var last := met[-1]
	var begins: Place = first.place
	var out := outward(begins, first.from)
	stops.append({name = "", from = -100.0, to = 0.0, place = Place.new(begins.x * out, begins.y * out, begins.z * out), km = 1.0, size = 0.0})
	stops.append_array(met)
	if last.name != "Sun":                 # Straight out from there, to the edge.
		var from: Place = last.place
		var far := outward(from, f.map.length - last.to)
		stops.append({name = "", from = maxf(f.map.length, last.to) + 4.0, to = INF, place = Place.new(from.x * far, from.y * far, from.z * far), km = 1.0, size = 0.0, never = true})
	for i in stops.size() - 1:
		ways.append(go(stops[i], stops[i + 1]))


## How many times further out the way begins or ends: at the edge, or nearer if there is little time for it.
static func outward(place: Place, time: float) -> float:
	var au := maxf(place.far(Place.new()) / AU, 1e-6)
	return maxf(1.02, minf(EDGE, au + 0.021 * time * time) / au)


static func planet(name: String) -> Place:
	var p: Array = PLACES.get(name, [0.0, 0.0, 0.0])
	return Place.new(p[0], p[1], p[2])


## The same from the orbits.
static func from_orbit(name: String) -> Place:
	if not ORBITS.has(name):
		return Place.new()
	var o: Array = ORBITS[name]
	var c := DAY / 36525.0
	var e: float = o[2] + o[3] * c
	var a: float = (o[0] + o[1] * c) * AU
	var tilt := deg_to_rad(o[4] + o[5] * c)
	var node := deg_to_rad(o[10] + o[11] * c)
	var turned := deg_to_rad(o[8] + o[9] * c) - node
	var mean := deg_to_rad(fposmod(o[6] + o[7] * c - o[8] - o[9] * c, 360.0))
	var E := mean + e * sin(mean)
	for k in 12:                           # Kepler's equation.
		E -= (E - e * sin(E) - mean) / (1 - e * cos(E))
	var p := a * (cos(E) - e)
	var q := a * sqrt(1 - e * e) * sin(E)
	var u := p * cos(turned) - q * sin(turned)
	var v := p * sin(turned) + q * cos(turned)
	return Place.new(u * cos(node) - v * sin(node) * cos(tilt), u * sin(node) + v * cos(node) * cos(tilt), v * sin(tilt))


## How far we are from a world that we are at: as many of its radii as in the picture.
func close_by(s: Dictionary, t: float) -> float:
	if s.size <= 0.0:
		return 0.0
	var dx: float = flight.at_x(t) - s.x
	var dz: float = flight.at_z(t) - s.z
	return sqrt(dx * dx + dz * dz) / s.size * s.km


## The way from one stop to the next. A unit of the picture is worth more kilometers the further we are from both;
## how many in the middle is what makes the whole as long as it is.
func go(a: Dictionary, b: Dictionary) -> Dictionary:
	var from: float = a.to
	var many := maxi(4, ceili((b.from - from) / EACH))
	var step: float = (b.from - from) / many
	var left := close_by(a, from)
	var right := close_by(b, b.from)
	var long: float = maxf(a.place.far(b.place), (left + right) * 1.02)
	var all := long - left - right
	var speeds := PackedFloat64Array()
	var near_a := PackedFloat64Array()     # How much the world behind us still counts, and the one before us already.
	var near_b := PackedFloat64Array()
	var rises := minf(RISES, (b.from - from) * 0.45)
	var free_a: bool = a.size <= 0.0
	var free_b: bool = b.size <= 0.0
	for k in many + 1:
		var t := from + k * step
		speeds.append(flight.speed_at(t))
		near_a.append(0.0 if free_a else 1.0 - smoothstep(0, rises, t - from))
		near_b.append(0.0 if free_b else 1.0 - smoothstep(0, rises, b.from - t))
	var worth_a: float = 0.0 if free_a else log(a.km / a.size)
	var worth_b: float = 0.0 if free_b else log(b.km / b.size)
	var low := -12.0
	var high := 30.0
	var quick := PackedFloat64Array()
	quick.resize(many + 1)
	for n in 44:
		var middle := (low + high) / 2
		var sum := 0.0
		for k in many + 1:
			quick[k] = speeds[k] * exp(lerpf(lerpf(middle, worth_a, near_a[k]), worth_b, near_b[k]))
			sum += quick[k] * (0.5 if k == 0 or k == many else 1.0)
		if sum * step > all:
			high = middle
		else:
			low = middle
	var gone := PackedFloat64Array([left])
	for k in many:
		gone.append(gone[-1] + (quick[k] + quick[k + 1]) / 2 * step)
	return {from = from, step = step, long = long, gone = gone, quick = quick}


## Which way we are on: from stop n to the next. While we are at a stop it is the way that begins there.
func way_at(t: float) -> int:
	var n := 0
	while n < ways.size() - 1 and t >= stops[n + 1].from:
		n += 1
	return n


## Everything about a moment: the stops before and after, how far from each (km), whether we are at the first, our speed (km/s) and our place.
func at(t: float) -> Dictionary:
	var n := way_at(t)
	var a := stops[n]
	var b := stops[n + 1]
	var there: bool = t < a.to and a.size > 0.0
	if there:
		var close := close_by(a, t)
		# We come to it on the side where we were before, go round, and leave it on the side where we go on.
		var came: Vector3 = a.place.way_to(stops[n - 1].place)
		var leaves: Vector3 = a.place.way_to(b.place)
		var place: Place = a.place.beside(round_(came, leaves, smoothstep(a.from, a.to, t)), close)
		return {n = n, there = true, behind = close, before = place.far(b.place), quick = flight.speed_at(t) * a.km / a.size, place = place}
	var way := ways[n]
	var u: float = clampf((t - way.from) / way.step, 0.0, way.gone.size() - 1.001)
	var k := int(u)
	u -= k
	var h: float = way.step
	var p: float = way.gone[k]
	var q: float = way.gone[k + 1]
	var va: float = way.quick[k] * h
	var vb: float = way.quick[k + 1] * h
	var gone := p + u * (va + u * (3 * (q - p) - 2 * va - vb + u * (2 * (p - q) + va + vb)))
	return {n = n, there = false, behind = gone, before = maxf(way.long - gone, 0.0), quick = lerpf(way.quick[k], way.quick[k + 1], u), place = a.place.towards(b.place, gone / way.long)}


## From one direction to another, round and not through the middle, even if they are opposite.
static func round_(a: Vector3, b: Vector3, u: float) -> Vector3:
	var axis := a.cross(b)
	axis = axis.normalized() if axis.length() > 0.02 else Vector3(0, 0, 1).cross(a).cross(a).normalized() * -1.0
	return a.rotated(axis, a.signed_angle_to(b, axis) * u).normalized()


## How far we are from the Sun, in astronomical units.
func au_at(t: float) -> float:
	var now := at(t)
	return from_sun(now)


func from_sun(now: Dictionary) -> float:
	if now.there and stops[now.n].name == "Sun":
		return now.behind / AU
	if not now.there and stops[now.n + 1].name == "Sun":
		return now.before / AU
	if not now.there and stops[now.n].name == "Sun":
		return now.behind / AU
	var place: Place = now.place
	return place.far(Place.new()) / AU


## How far a world is from us at such a moment, in kilometers.
func far_from(now: Dictionary, name: String, place: Place) -> float:
	if stops[now.n].name == name and stops[now.n].size > 0.0:
		return now.behind
	if stops[now.n + 1].name == name:
		return now.before
	return place.far(now.place)
