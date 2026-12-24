extends RefCounted
## The flight: from a song's map, where we are at every moment and which way we look. All of it is known before the song begins.
##
## Gravity does everything. We fall into the well of a world, gain the speed that the fall gives, are swung round the
## world, run up the far wall and are thrown off it, because the wall bends away faster than we fall. Then nothing holds us:
## the way through the air is a true arc, until it meets the wall of the next well.
##
## The whole system is ridden like an empty pool: each great world is a deep end that we are thrown out of and drop back into,
## from another side each time, over the wells of what lies round it. Only then do we go on to the next one.
##
## The music says when we land and when we are thrown. How large each well is and how far apart they lie follows from that.
##
## A map may bring a route of its own, for a journey through a whole mix. Each stop has "at" and one of these:
##   body             the world passed about that time, or with "to", circled from "at" until then
##     moon           it is that moon; turn: -1 circles the other way
##     rings          circled just over its rings, across the gap in them at "gap"
##   float            thrown so far that we do not land until "to"
##   sun              the lowest point: round the Sun, and out again past the bodies in "out", each with its time

const Land := preload("res://space_time/land.gd")
const Drama := preload("res://space_time/drama.gd")

const SCALE := 3.0           # Everything below is worked out small, and made this much larger and faster at the end.
const STEP := 1.0 / 60.0
const BEFORE := 4.0          # Seconds of flight before the song and after it.
const AFTER := 20.0
const G := 100.0              # What draws us down, in units and seconds. In the air it is less in a calm part and more in a full one.
const FROM := 700.0          # How high we are when the song begins.
const HIGHEST := 2600.0      # A long flight goes no higher: there gravity is weaker.
const ENTERS := 1.10         # Where on the wall of a well we land,
const LEAVES := 1.05         # and where it throws us, in radii.
const NEAREST := 0.72        # How near to the middle we come, if there is the time.
const ROUND_SUN := 8.5       # Half the time it takes to swing round the Sun,
const BACK := 2              # How often we come back to a world at most, before we go on,
const ON := 2                # and past how many others at least, to the next one that we stay with.
const DRIFT := 0.012         # How fast we drift while there is nothing yet, against how fast we land.
const FAR_ROUND := 3.3        # How far round a well we rather go at most: more makes one giddy.
const TURNED := 0.55         # and how far from the way we came the way back out lies.
const LARGE := {"Jupiter": 4800.0, "Saturn": 4800.0, "Uranus": 3400.0, "Neptune": 3400.0}

var map: SongMap
var drama: Drama                       # The ups and downs of the song. They decide when we fly, how long, how fast and how we turn.
var count := 0
var px := PackedFloat64Array()         # Where we are at each step. The way is a million units long, so 32 bits are not enough.
var pz := PackedFloat64Array()
var py := PackedFloat64Array()         # Height over the Sun's slope.
var speeds := PackedFloat32Array()
var ahead := PackedVector3Array()      # Which way we go, smoothed as a gaze is, over the slope,
var above := PackedVector3Array()      # and which way is up for us.
var legs: Array[Dictionary] = []       # from (lands), to (is thrown), home (the leg that came to this well first), sense, turn, x, z, radius, depth, near, body, and how it runs
var flights: Array[Dictionary] = []    # from, to, g, up (speed), height
var raises := PackedVector2Array()     # Where the way had to be carried over the sheet: the time, and how far.
var rough := false                     # While the layout is still being looked for.
var needs := PackedFloat64Array()      # What each flight needs at least, to clear the ridge under it.
var stunts: Array[Dictionary] = []     # from, to, axis (of the ship: right, up, back), turns, wide (how far round its way it rolls), wall
var sun_time := INF
var fall_time := INF
var starts := PackedFloat64Array()     # Where the sections begin.
var bodies: Array[Dictionary] = []     # name, at: the worlds the route wants, as often as it wants them.
var outward := {}                      # The same, for the way out.


func _init(song: SongMap) -> void:
	map = song
	drama = Drama.new(map)
	count = int((map.length + BEFORE + AFTER) / STEP) + 2
	for s in map.sections:
		starts.append(s.start)
	set_times()
	name_stops()
	make_pools()
	for w in legs:
		w.in_ = 0.6
		w.out_ = 0.6
		w.radius = 2500.0
	needs.resize(legs.size() + 1)
	for i in legs.size() + 1:
		flights.append({from = -BEFORE - 1.0 if i == 0 else legs[i - 1].to, to = map.length + AFTER + 5 if i == legs.size() else legs[i].from, v = 900.0})
		var f := flights[-1]
		f.full = mean(f.from + 0.3, f.to - 0.3)
		f.hang = lerpf(0.55, 0.12, f.full) + 0.3 * drama.still((f.from + f.to) / 2)      # How much slower we are at the top than at both ends.
		f.waits = 0.0
	if drama.begins > 0:               # Before the music starts we hang there, and fall when it does.
		var f := flights[0]
		f.waits = (drama.begins - f.from) / (f.to - f.from)
		f.hang = 1.0 / (DRIFT + (1 - DRIFT) * (1 - f.waits) / 2.5) - 1.0
	# Where the wells lie, how steeply we are thrown and how high the ridges between are depend on each other,
	# so it is done over again until it stands still. Which way round we go is settled early.
	for k in 15:
		rough = k < 11
		place_wells(k < 11)
		if k > 3 and k < 11:
			let_go()
		if k >= 3:
			clear_ridges(0.5 if k < 12 else 0.97)
		throw()
	place_wells(false)
	fly()
	look()
	enlarge()
	choose_stunts()


# ---------------------------------------------------------------- when

func section_at(t: float) -> int:
	return maxi(0, starts.bsearch(t, false) - 1)


func leg(from: float, to: float, more := {}) -> Dictionary:
	return {from = from, to = to, pace = 0.0, body = "", sense = 0.0, turns = 0, rings = false, sun = false, out = false}.merged(more, true)


func set_times() -> void:
	var fixed: Array[Dictionary] = []
	for r in map.route:
		if r.has("sun"):
			sun_time = r.at
			fall_time = r.get("fall", r.at - 60)
			fixed.append(leg(r.at - ROUND_SUN, r.at + ROUND_SUN, {sun = true, body = "Sun"}))
			outward = r.get("out", {})
			var last: float = r.at + ROUND_SUN
			var names := outward.keys()
			names.sort_custom(func(a, b): return outward[a] < outward[b])
			for i in names.size():
				var at := float(outward[names[i]])
				var next: float = float(outward[names[i + 1]]) if i + 1 < names.size() else at + 14.0
				var half := minf(4.6, (next - at) * 0.31)
				var lands: float = maxf(last + 2.2, at - half)
				var least := INF
				for m: float in map.measures:      # On the first beat that lies nearest, or rather where the song kicks in.
					var off := absf(m - at + half) - (3.0 if drama.change(m) > 0.2 else 0.0)
					if m >= last + 2.0 and absf(m - at + half) < 4.5 and off < least:
						least = off
						lands = m
				last = lands + 2 * half
				fixed.append(leg(lands, last, {body = names[i], out = true}))
		elif r.has("float"):
			fixed.append({float = true, from = r.at, to = r.to})
		elif r.has("body") and r.to > r.at:
			var from: float = r.at if r.has("rings") else nearest_change(r.at, 1.0)      # A great world is met where the song kicks in, and left where it falls away.
			var to: float = r.to if r.has("rings") else nearest_change(r.to, -1.0)
			if to - from < 12.0 or fixed and from < fixed[-1].to + 2.5:
				from = r.at
				to = r.to
			fixed.append(leg(from, to, {body = r.get("moon", r.body), sense = float(r.get("turn", 1)), rings = r.has("rings"), gap = float(r.get("gap", INF)), turns = -1}))
		elif r.has("body"):
			bodies.append({name = r.body, at = float(r.at)})
	if map.route.is_empty():
		choose_long()
		for w in legs:
			fixed.append(w)
		legs.clear()
	fixed.sort_custom(func(a, b): return a.from < b.from)
	var thrown := -BEFORE - 1.0
	for w in fixed + [{end = true, from = map.length + AFTER, to = INF}]:
		if w.has("float"):         # From the throw before it to the landing after it.
			var next: float = map.length
			if legs:
				legs[-1].to = maxf(legs[-1].to, w.from - 1.5)
				thrown = legs[-1].to
			legs.append(leg(w.to, next_measure(w.to + 9.0), {fresh = true}))
			thrown = legs[-1].to
			continue
		if w.has("end"):
			fill(thrown, map.length + 3.0, true)
			break
		fill(thrown, w.from, false)
		legs.append(w)
		thrown = w.to


## The strongest change of a kind close to a time, or the time itself.
func nearest_change(t: float, kind: float) -> float:
	var best := t
	var most := 0.22
	for x in drama.turns:
		var much: float = x.change * kind - absf(x.time - t) * 0.03
		if absf(x.time - t) < 9.0 and much > most:
			most = much
			best = x.time
	return best


## The worlds that the route only names a time for lie in the wells we are in about then.
func name_stops() -> void:
	for b in bodies:
		var best := {}
		for w in legs:
			if w.body == "" and w.from < sun_time and (best.is_empty() or absf(w.from + w.to - 2 * b.at) < absf(best.from + best.to - 2 * b.at)):
				best = w
		if best:
			best.body = b.name


## Which wells we come back to.
func make_pools() -> void:
	var hub := 0
	var times := 0
	for i in legs.size():
		var w := legs[i]
		w.home = i
		w.pool = false             # We come back to this one.
		w.back = false             # The leg after this one goes back to a well we know.
		var alone: bool = w.rings or w.sun or w.out or w.turns < 0 or w.body != "" or w.get("fresh", false)
		if alone or i == 0 or legs[hub].rings or legs[hub].sun or legs[hub].out or times >= BACK and i - hub > 2 * BACK + ON:
			hub = i
			times = 0
		elif (i - hub) % 2 == 0 and times < BACK:
			w.home = hub
			legs[hub].pool = true
			legs[i - 1].back = true
			times += 1


## Songs without a route: a calm stretch or two are ridden round a great world for longer.
func choose_long() -> void:
	for n in 2:
		var best := {}
		for i in range(1, map.sections.size() - 1):
			var s := map.sections[i]
			var long: float = s.end - s.start
			var at: float = (s.start + s.end) / 2 / map.length
			if s.voice or long < 8 or at < 0.3 or at > 0.85 or legs.any(func(w): return s.start < w.to + 60 and s.end > w.from - 60):
				continue
			var worth: float = minf(long, 24) * (1.2 - s.level)
			if best.is_empty() or worth > best.worth:
				best = {worth = worth, from = s.start, to = minf(s.end, s.start + 30)}
		if best:
			legs.append(leg(best.from, best.to, {turns = -1}))


## How full the song sounds between two times.
func mean(from: float, to: float) -> float:
	var sum := 0.0
	for k in 7:
		sum += drama.at(lerpf(from, to, (k + 0.5) / 7))
	return sum / 7


## Lands and throws between two times, all on measures. The first is a throw and the last a landing, unless the song ends there.
## Of all the ways to do it the best is taken: where the song kicks in we land, where it falls away we are thrown,
## in calm parts we float long and in full ones we go quickly from one well to the next.
func fill(from: float, to: float, ends: bool) -> void:
	var beats := PackedFloat64Array()
	var into := PackedFloat64Array()       # How much the song kicks in at each,
	var off := PackedFloat64Array()        # and how much it falls away,
	var into_sum := PackedFloat64Array([0.0])
	var off_sum := PackedFloat64Array([0.0])
	for t in drama.beats:
		if t > from + 2.4 and t < minf(to - 2.4, map.length - 2.0):
			var change := drama.change(t)
			beats.append(t)
			into.append(maxf(0, change))
			off.append(maxf(0, -change))
			into_sum.append(into_sum[-1] + into[-1])
			off_sum.append(off_sum[-1] + off[-1])
	var many := beats.size()
	var landed := PackedFloat64Array()     # The least cost of having landed at a measure, and of being thrown there,
	var thrown := PackedFloat64Array()
	var threw := PackedInt32Array()        # and the measure before it.
	var lands := PackedInt32Array()
	var opens := -1.0                      # After an empty opening we land where the beat comes in.
	if from < 0 and drama.begins > 0:
		for t in beats:
			if t > drama.begins + 3 and (opens < 0 or t < drama.begins + 14 and drama.change(opens) < 0.01 and not starts.has(opens) and starts.has(t)):
				opens = t
	var air := func(a: float, b: float) -> float:
		return 3.0 * pow(log((b - a) / lerpf(10.0, 4.3, mean(a, b))), 2)
	for k in many:
		var least := INF
		var before := -1
		var at := beats[k]
		if at - from < 20.0 and opens < 0 or at == opens:
			least = air.call(from, at) + 3.0 * into_sum[k]
		for j in range(k - 1, -1, -1):
			var long := at - beats[j]
			if long > 16.0:
				break
			if long < 3.0:
				continue
			var cost: float = thrown[j] + air.call(beats[j], at) + 3.0 * (into_sum[k] - into_sum[j + 1])
			if cost < least:
				least = cost
				before = j
		landed.append(least - 5.0 * into[k] + 1.5 * off[k])
		threw.append(before)
		least = INF
		before = -1
		for j in range(k - 1, -1, -1):
			var long := at - beats[j]
			if long > 22.0:
				break
			if long < 4.2:
				continue
			var cost: float = landed[j] + 3.0 * pow(log(long / lerpf(12.0, 6.6, mean(beats[j], at))), 2) + 3.5 * (into_sum[k] - into_sum[j + 1]) + 0.8 * (off_sum[k] - off_sum[j + 1])
			if cost < least:
				least = cost
				before = j
		thrown.append(least - 3.5 * off[k] + 1.5 * into[k])
		lands.append(before)
	var best := INF if many else 0.0
	var last := -1
	for k in many:
		var left := to - beats[k]
		var cost := INF
		if ends:                       # The last one lasts until the song has ended.
			if left > 4.2 and left < 26.0:
				cost = landed[k]
		elif left > 2.6 and left < 20.0:
			cost = thrown[k] + air.call(beats[k], to) + 3.0 * (into_sum[many] - into_sum[k + 1])
		if cost < best:
			best = cost
			last = k
	if last < 0 or not ends and to - from < 20.0 and air.call(from, to) + 3.0 * into_sum[many] < best:
		return
	var found: Array[Dictionary] = []
	var flying := not ends
	var until := to
	while last >= 0:
		if flying:                     # last is a throw.
			until = beats[last]
			last = lands[last]
		else:
			found.push_front(leg(beats[last], until))
			last = threw[last]
			if last >= 0:
				until = beats[last]
				last = lands[last]
			continue
		flying = false
	legs.append_array(found)


func next_measure(wanted: float) -> float:
	var i := map.measures.bsearch(wanted)
	var best := wanted
	var least := 1.4
	for k in range(maxi(0, i - 2), mini(map.measures.size(), i + 2)):
		var off := absf(map.measures[k] - wanted)
		var j := starts.bsearch(map.measures[k] - 0.3)
		if j < starts.size() and starts[j] < map.measures[k] + 0.3:
			off -= 1.2             # Rather where something begins.
		if off < least:
			least = off
			best = map.measures[k]
	return best


## How fast we are far from any well: slow where the song is calm, and at once fast where it kicks in.
func rim_speed(t: float) -> float:
	var v := lerpf(330.0, 1600.0, drama.at(t))
	if t > fall_time:
		v *= lerpf(1.0, 1.35, pow(clampf((t - fall_time) / (sun_time - fall_time), 0, 1), 1.6))
	v *= 1 - 0.7 * drama.still(t)
	return v


## How much of a flight is behind us, for a part of its time: we lose speed on the way up and gain it on the way down.
static func gone(f: Dictionary, u: float) -> float:
	if f.waits > 0.0:
		return (DRIFT * u + (1 - DRIFT) * (1 - f.waits) / 2.5 * pow(maxf(0, (u - f.waits) / (1 - f.waits)), 2.5)) * (1 + f.hang)
	return u + f.hang * sin(TAU * u) / TAU


# ---------------------------------------------------------------- how each well is run

## The run through a well, for a radius of 1: angle and distance from the middle at each point.
## in_ and out are the angles at which we come down the wall and go up it, away from the way straight round.
func curve(w: Dictionary) -> void:
	var sweep: float = w.turn + w.in_ + w.out_
	var many := maxi(36, int(sweep * 12)) if rough else maxi(90, int(sweep * 36))
	# How much of the way the bend inwards and the bend outwards take, for the nearest point wanted.
	var inwards: float = tan(w.in_) * sweep / 2
	var outwards: float = tan(w.out_) * sweep / 2
	var nearest: float = maxf(log(NEAREST), (log(ENTERS) / inwards + log(LEAVES) / outwards - 0.96) / (1 / inwards + 1 / outwards))
	var a: float = (log(ENTERS) - nearest) / inwards
	var b: float = (log(LEAVES) - nearest) / outwards
	var angles := PackedFloat64Array()
	var away := PackedFloat64Array()
	var r := log(ENTERS)
	var least := INF
	var waves := maxi(1, roundi((w.to - w.from) / 11.0))
	var dips := 0.0 if w.rings else minf(0.26, 0.035 * pow(sweep / waves, 2))      # No more than leaves the way bent round the middle.
	for k in many + 1:
		var u := float(k) / many
		var beta := 0.0
		if u < a:
			beta = tan(w.in_) * (1 - smoothstep(0, 1, u / a))
		elif u > 1 - b:
			beta = -tan(w.out_) * smoothstep(0, 1, (u - 1 + b) / b)
		if k:
			r -= beta * sweep / many
		var swing := -dips * (1 - cos(u * TAU * waves)) / 2      # We fall nearer and are carried out again, as anything in orbit is.
		if w.rings:                # Across the gap.
			swing = lerpf(-0.045, 0.045, smoothstep(-0.03, 0.03, u - (w.gap - w.from) / (w.to - w.from))) * smoothstep(0, 0.2, u) * smoothstep(1, 0.8, u)
		angles.append(u * sweep)
		away.append(exp(r + swing))
		least = minf(least, away[-1])
	w.angles = angles
	w.away = away
	w.least = least


## Runs a well of the radius it has, and gives back how long that takes. times gets the moment of each point.
func run(w: Dictionary, landing: float, leaving: float) -> float:
	var angles: PackedFloat64Array = w.angles
	var away: PackedFloat64Array = w.away
	var R: float = w.radius
	var t := 0.0
	var times := PackedFloat64Array([0.0])
	var quick := PackedFloat32Array()
	var v0 := rim_speed(w.from)
	var v1 := rim_speed(w.to)
	var many := angles.size() - 1
	var long_: float = w.to - w.from
	var paces := PackedFloat64Array()
	var pulls := PackedFloat64Array()      # In a calm part the fall gives us less, too.
	for k in 21:
		var when: float = lerpf(w.from, w.to, k / 20.0)
		paces.append(rim_speed(when))
		pulls.append(2 * G * lerpf(0.40, 1.15, drama.at(when)))
	var deep := func(rho: float) -> float: return R * Land.STEEP * (Land.well(rho * rho) if not w.rings else 0.55)
	var start_ := sqrt(v0 * v0 + pulls[0] * deep.call(away[0]))
	var end_ := sqrt(v1 * v1 + pulls[20] * deep.call(away[-1]))
	w.natural = start_
	if landing <= 0:
		landing = start_
	for k in many + 1:
		var u := float(k) / many
		var drop := R * Land.STEEP * Land.well(away[k] * away[k])
		if w.rings:
			drop = R * Land.STEEP * 0.55
		var part := int(minf(u * 20, 19.0))
		var v := sqrt(pow(lerpf(paces[part], paces[part + 1], u * 20 - part), 2) + lerpf(pulls[part], pulls[part + 1], u * 20 - part) * drop)
		# What we come with beyond that is spent on the way in; what we need beyond it is gained on the way out.
		v += (landing - start_) * pow(1 - minf(1, u * maxf(1.6, long_ / 2.2)), 2) + (leaving - end_ if leaving > 0 else 0.0) * pow(1 - minf(1, (1 - u) * maxf(1.6, long_ / 2.6)), 2)
		v *= 1 + w.get("pace", 0.0) * pow(sin(PI * u), 2)
		quick.append(v)
		if k:
			var d := angles[k] - angles[k - 1]
			var long := sqrt(pow(away[k] - away[k - 1], 2) + pow((away[k] + away[k - 1]) / 2 * d, 2)) * R
			t += long * 2 / (v + quick[k - 1])
			times.append(t)
	w.times = times
	w.quick = quick
	return t


static func way(angle: float) -> Vector2:
	return Vector2(sin(angle), cos(angle))


## Lays the wells out one after another, each where the flight before it ends and as large as the time in it asks for.
## A well we come back to stays where it is: then the flight and the run through the well fit themselves to it.
func place_wells(choose: bool) -> void:
	var x := 0.0
	var z := 0.0
	var heading := -0.45
	for i in legs.size():
		var w := legs[i]
		var f := flights[i]
		var long: float = f.to - f.from
		if i == 0:
			f.v = sqrt(pow(rim_speed(w.from), 2) + 2 * G * w.radius * Land.STEEP * Land.well(ENTERS * ENTERS))
		f.heading = heading
		if w.home < i:
			var h := legs[w.home]
			w.radius = h.radius
			w.x = h.x
			w.z = h.z
			w.first = heading - w.sense * (PI / 2 + w.in_)
			var at: Vector2 = way(w.first) * ENTERS * w.radius
			f.v = Vector2(w.x + at.x - x, w.z + at.y - z).length() / long * (1 + f.hang)
			go_round(w, i, f.v, choose)
		else:
			w.pace = 0.0
			x += sin(heading) * f.v * long / (1 + f.hang)
			z += cos(heading) * f.v * long / (1 + f.hang)
			if w.back:
				go_back(w, i, x, z, heading, f.v, choose)
			else:
				if choose or not w.has("turn"):
					choose_turn(w, i, x, z, heading)
				curve(w)
				for k in 3:
					w.radius = clampf(w.radius * (w.to - w.from) / run(w, f.v, 0.0), 60.0, 12000.0)
			fit(w, f.v, flights[i + 1].v if w.back else 0.0)
			settle(w, x, z, heading)
		var last: float = w.first + w.sense * w.angles[-1]
		x = w.x + sin(last) * w.away[-1] * w.radius
		z = w.z + cos(last) * w.away[-1] * w.radius
		heading = last + w.sense * (PI / 2 - w.out_)
		flights[i + 1].v = w.quick[-1]
	flights[-1].heading = heading
	finish()


## Where a well we come back to does not suit the time we have, or the speed, we go on to a new one instead.
func let_go() -> void:
	for i in range(1, legs.size()):
		var w := legs[i]
		if w.home == i:
			continue
		var fast: float = flights[i].v / w.natural
		if fast < 0.53 or fast > 1.9 or absf(w.pace) > 0.6 or w.turn > 5.0 or legs[i - 1].turn > 5.0:
			for later: Dictionary in legs.slice(i + 1):      # Who would have come back there after us comes back here.
				if later.home == w.home:
					later.home = i
					w.pool = true
			w.home = i
			legs[i - 1].back = false
			for o: Dictionary in [w, legs[i - 1]]:
				if o.home == legs.find(o):
					o.erase("turn")


## What little is left between the time a run takes and the time it has, we make good at its deepest point.
func fit(w: Dictionary, landing: float, leaving: float) -> void:
	for k in 6:
		var part: float = run(w, landing, leaving) / (w.to - w.from)
		if absf(part - 1) < 0.0005:
			return
		w.pace = clampf((1 + w.pace) * lerpf(1.0, part, 1.7) - 1, -0.6, 2.5)
	run(w, landing, leaving)


func settle(w: Dictionary, x: float, z: float, heading: float) -> void:
	w.first = heading - w.sense * (PI / 2 + w.in_)
	w.x = x - sin(w.first) * ENTERS * w.radius
	w.z = z - cos(w.first) * ENTERS * w.radius


## How much a well of a size at a place would lie on others that are there already.
func crowds(x: float, z: float, radius: float, i: int, partner: int) -> float:
	var much := 0.0
	for k in i:
		if legs[k].home == k and k != partner:
			var room: float = 2.1 * (radius + legs[k].radius)
			much += pow(maxf(0.0, 1.0 - Vector2(legs[k].x - x, legs[k].z - z).length() / room), 1.5)
	return much


## Rather a place that lies further on our way, in tens of thousands of units.
func behind(x: float, z: float, i: int, from: int) -> float:
	var goal := way(outward_way(i))
	return -((x - legs[from].x) * goal.x + (z - legs[from].z) * goal.y) / 10000.0


## The way towards the Sun, and after it the way out.
func outward_way(i: int) -> float:
	for k in i:
		if legs[k].sun:
			return legs[k].sense * (PI - TURNED)
	return 0.0


## Which way round a new well, and how far, if we go on from it to another new one.
func choose_turn(w: Dictionary, i: int, x: float, z: float, heading: float) -> void:
	var long: float = w.to - w.from
	var goal := outward_way(i)
	if w.sun:
		if w.sense == 0.0:
			w.sense = 1.0 if heading < 0 else -1.0
		w.turn = fposmod(w.sense * (w.sense * (PI - TURNED) - heading), TAU)
		return
	if w.turns < 0 or w.out:
		if w.sense == 0.0:
			w.sense = 1.0 if wrapf(heading - goal, -PI, PI) < 0 else -1.0
		if not w.out and not w.has("rounds"):
			w.rounds = maxi(1, roundi(long * 1000.0 / (TAU * 0.8 * LARGE.get(w.body, 3400.0))))
		w.turn = TAU * w.get("rounds", 1) + wrapf(w.sense * (goal - 0.3 * w.sense - heading), -PI, PI)
		if w.out:                      # One sweep past each, to one side and then to the other of the way out.
			var turned := wrapf(heading - goal, -PI, PI)
			w.sense = -1.0 if turned > 0 else 1.0
			w.turn = clampf(absf(turned) + 0.7, 0.8, 2.6)
		return
	var best := INF
	for sense: float in [-1.0, 1.0]:
		for off: float in [-1.1, -0.7, -0.35, 0.0, 0.35, 0.7, 1.1]:
			var turn := fposmod(sense * (goal + off - heading) - 0.6, TAU) + 0.6
			var radius: float = long * lerpf(900.0, 1900.0, mean(w.from, w.to)) / (0.82 * (turn + 1.0))
			var middle: Vector2 = Vector2(x, z) - way(heading - sense * (PI / 2 + w.in_)) * ENTERS * radius
			var bad := crowds(middle.x, middle.y, radius, i, -1) * 12 + (behind(middle.x, middle.y, i, i - 1) * 0.8 if i else 0.0) + absf(log(radius / 4600.0)) * (2.0 if w.pool else 1.0) + absf(off) * 0.2 + 2.0 * maxf(0.0, turn - FAR_ROUND) + (1.2 if i and sense != legs[i - 1].sense else 0.0)
			if bad < best:
				best = bad
				w.sense = sense
				w.turn = turn


## Round a new well and back to the one we came from. The way back is the line that leaves this one and meets the wall
## of that one as steeply as we need; how large this one is follows from the time.
func go_back(w: Dictionary, i: int, x: float, z: float, heading: float, landing: float, choose: bool) -> void:
	var next := legs[i + 1]
	var h := legs[next.home]
	var best := INF
	var kept := [w.sense, next.sense]
	var ways := [[1.0, 1.0], [1.0, -1.0], [-1.0, 1.0], [-1.0, -1.0]] if choose else [kept]
	for pair: Array in ways:
		w.sense = pair[0]
		var turn := 0.0
		var far := 0.0
		for k in 5:
			settle(w, x, z, heading)
			var to := Vector2(h.x - w.x, h.z - w.z)
			var d := to.length()
			var aside: float = asin(clampf((pair[1] * ENTERS * h.radius * cos(next.in_) - w.sense * LEAVES * w.radius * cos(w.out_)) / d, -0.95, 0.95))
			far = d * cos(aside) - ENTERS * h.radius * sin(next.in_) - LEAVES * w.radius * sin(w.out_)
			w.turn = fposmod(w.sense * (atan2(to.x, to.y) - aside - heading) - 0.5, TAU) + 0.5
			curve(w)
			for m in 2:
				w.radius = clampf(w.radius * (w.to - w.from) / run(w, landing, maxf(300.0, far / (next.from - w.to) * (1 + flights[i + 1].hang))), 300.0, 9000.0)
		if ways.size() > 1:
			var speed: float = far / (next.from - w.to) * (1 + flights[i + 1].hang)
			var bad := crowds(w.x, w.z, w.radius, i, next.home) * 12 + behind(w.x, w.z, i, next.home) * 0.6 + absf(log(maxf(speed, 100.0) / landing)) * 3 + absf(log(w.radius / 3000.0)) + 3.0 * maxf(0.0, w.turn - FAR_ROUND) + (1.2 if i and w.sense != legs[i - 1].sense else 0.0) + (1.2 if pair[1] != w.sense else 0.0)
			if bad < best:
				best = bad
				kept = [w.sense, pair[1]]
	if ways.size() > 1:
		w.sense = kept[0]
		next.sense = kept[1]
		go_back(w, i, x, z, heading, landing, false)


## Round a well we know: as far as the time allows.
func go_round(w: Dictionary, i: int, landing: float, choose: bool) -> void:
	var paces := [0.0, -0.5, 0.5, -1.0, 1.0, -1.5, 1.5, 2.0, 2.5] if choose else [0.0]
	w.pace = 0.0
	if choose or not w.has("aim"):
		w.aim = 0.0
	if not w.has("turn"):
		w.turn = 3.0
	for k in 5:
		curve(w)
		w.turn = clampf((w.turn + w.in_ + w.out_) * (w.to - w.from) / run(w, landing, 0.0) - w.in_ - w.out_, 0.4, 14.0)
	if i + 1 < legs.size() and choose:         # Which way to be thrown, so that there is room: a little further round, or less far.
		var free: float = w.turn
		var best := INF
		for more: float in paces:
			var turn := maxf(0.4, free + more)
			var pace: float = (turn + w.in_ + w.out_) / (free + w.in_ + w.out_)
			if more != 0.0 and (pace < 0.72 or pace > 1.4):      # Not at another speed than the fall gives us.
				continue
			var last: float = w.first + w.sense * (turn + w.in_ + w.out_)
			var goes: float = last + w.sense * (PI / 2 - w.out_)
			var radius: float = 3000.0
			var middle: Vector2 = Vector2(w.x, w.z) + way(last) * LEAVES * w.radius + way(goes) * (w.quick[-1] * (legs[i + 1].from - w.to) / (1 + flights[i + 1].hang) + radius * 0.6)
			var bad := crowds(middle.x, middle.y, radius, i, w.home) * 12 + behind(middle.x, middle.y, i, w.home) * 0.8 + absf(more) * 0.4
			if bad < best:
				best = bad
				w.aim = turn - free
	if w.aim != 0.0:               # Then we go slower or faster round.
		w.turn = maxf(0.4, w.turn + w.aim)
		curve(w)
	fit(w, landing, 0.0)


## The speeds that each throw and each landing need, and from them how steeply we go up the walls and come down them.
func throw() -> void:
	for i in flights.size():
		var f := flights[i]
		var long: float = f.to - f.from
		f.g = minf(lerpf(80.0, 210.0, f.full), HIGHEST * 8 / (long * long))
		var a := legs[i - 1] if i else {}
		var b := legs[i] if i < legs.size() else {}
		var y0 := stand(a, a.first + a.sense * a.angles[-1], a.away[-1], i - 1) if a else FROM
		var y1 := stand(b, b.first, b.away[0], i) if b else y0 + 900.0
		if a.is_empty():               # The song begins with a fall.
			f.g = 2 * (y0 - y1) / (long * long)
		if f.waits > 0.0:
			f.down = 1.6 * (y0 - y1) / (long / (1 + f.hang))
			b.in_ = lerpf(b.in_, asin(clampf(f.down / f.v / Land.slope(ENTERS), 0.12, 0.88)), 0.6)
			f.up = 0.0
			continue
		for k in 12:                   # Weaker, if the wall is not steep enough to throw us so.
			f.up = (y1 - y0) / long + f.g * long / 2
			f.down = f.g * long / 2 - (y1 - y0) / long
			var most := maxf(f.up / f.v / Land.slope(LEAVES) if a else 0.0, f.down / f.v / Land.slope(ENTERS) if b else 0.0)
			if most < 0.88 or f.g < needs[i]:
				break
			f.g *= 0.85
		f.g = maxf(f.g, needs[i])
		f.up = (y1 - y0) / long + f.g * long / 2
		f.down = f.g * long / 2 - (y1 - y0) / long
		if a and not a.rings:
			a.out_ = lerpf(a.out_, asin(clampf(f.up / f.v / Land.slope(LEAVES), 0.12, 0.88)), 0.6)
		if b and not b.rings:
			b.in_ = lerpf(b.in_, asin(clampf(f.down / f.v / Land.slope(ENTERS), 0.12, 0.88)), 0.6)


## How strongly we must be drawn down in each flight, and so how hard we are thrown up, to clear what lies under it.
func clear_ridges(kept: float) -> void:
	for i in legs.size():
		var f := flights[i]
		var b := legs[i]
		var long: float = f.to - f.from
		var far: float = f.v * long / (1 + f.hang)
		var x0: float = b.x + sin(b.first) * b.away[0] * b.radius - sin(f.heading) * far
		var z0: float = b.z + cos(b.first) * b.away[0] * b.radius - cos(f.heading) * far
		var y0 := FROM
		if i:
			var a := legs[i - 1]
			y0 = stand(a, a.first + a.sense * a.angles[-1], a.away[-1], i - 1)
		var y1 := stand(b, b.first, b.away[0], i)
		needs[i] *= kept           # What an earlier layout asked for fades.
		for k in range(1, 48):
			var u := k / 48.0
			var s := long * u
			var gap := relief(x0 + sin(f.heading) * far * gone(f, u), z0 + cos(f.heading) * far * gone(f, u), i) + 60.0 * minf(1, 6 * minf(u, 1 - u)) - lerpf(y0, y1, u)
			needs[i] = maxf(needs[i], minf(minf(450.0, 8 * 16000.0 / (long * long)), gap * 2 / (s * (long - s))))


## What follows from where the wells lie.
func finish() -> void:
	for w in legs:
		w.depth = w.radius * Land.STEEP
		w.near = w.least * w.radius
	for w in legs:                 # A world must leave room for the nearest of all the times we come by.
		var h := legs[w.home]
		h.near = minf(h.near, w.near)
	for i in legs.size():          # The wells that reach so far that they are felt here.
		var w := legs[i]
		w.close = []
		for k in legs.size():
			var o := legs[k]
			if o.home == k and Vector2(o.x - w.x, o.z - w.z).length() < o.radius * Land.PULL + w.radius * 1.2 + 9000:
				w.close.append(o)
		if i and legs[legs[i - 1].home] not in w.close:      # We come from so far that the well we leave is not among them.
			w.close.append_array(legs[i - 1].close.filter(func(o): return o not in w.close))
		if w.rings:                # The rings lean as Saturn does, and we come to them where they go down.
			w.lean = tan(deg_to_rad(26.73))
			w.highest = w.first + w.sense * PI / 2 + PI * 0.05
			var out: float = w.near * 1.19
			w.stands = -w.depth * Land.well(pow(out / w.radius, 2)) + out * w.lean + 220.0


## How far below the slope the sheet lies, as the wells of the way press it down.
func relief(x: float, z: float, i: int) -> float:
	var y := 0.0
	for w: Dictionary in legs[clampi(i, 0, legs.size() - 1)].close:
		var q: float = ((x - w.x) * (x - w.x) + (z - w.z) * (z - w.z)) / (w.radius * w.radius)
		if q < Land.PULL * Land.PULL:
			y -= w.depth * Land.well(q)
	return y


## The plane of the rings, over the slope, at an angle from the middle and a distance.
func ring_height(w: Dictionary, angle: float, r: float) -> float:
	return w.stands - r * w.lean * cos(angle - w.highest)


func fly() -> void:
	px.resize(count)
	pz.resize(count)
	py.resize(count)
	speeds.resize(count)
	ahead.resize(count)
	above.resize(count)
	var x := 0.0
	var z := 0.0
	var first := flights[0]
	x = legs[0].x + sin(legs[0].first) * legs[0].away[0] * legs[0].radius
	z = legs[0].z + cos(legs[0].first) * legs[0].away[0] * legs[0].radius
	x -= sin(first.heading) * first.v * (first.to - first.from) / (1 + first.hang)
	z -= cos(first.heading) * first.v * (first.to - first.from) / (1 + first.hang)
	var i := 0
	var flying := true
	var k := 0
	var begun := false
	var x0 := x
	var z0 := z
	var x1 := x
	var z1 := z
	var y0 := 0.0
	var y1 := 0.0
	for n in count:
		var t := n * STEP - BEFORE
		while i < legs.size() and (flying and t >= legs[i].from or not flying and t >= legs[i].to):
			if flying:
				flying = false
				k = 0
			else:
				flying = true
				i += 1
			begun = false
		if flying:
			var f := flights[i]
			if not begun:
				begun = true
				if i:
					var a := legs[i - 1]
					var last: float = a.first + a.sense * a.angles[-1]
					x0 = a.x + sin(last) * a.away[-1] * a.radius
					z0 = a.z + cos(last) * a.away[-1] * a.radius
					y0 = stand(a, last, a.away[-1], i - 1)
				x1 = x0 + sin(f.heading) * f.v * (f.to - f.from) / (1 + f.hang)
				z1 = z0 + cos(f.heading) * f.v * (f.to - f.from) / (1 + f.hang)
				if i < legs.size():
					x1 = legs[i].x + sin(legs[i].first) * legs[i].away[0] * legs[i].radius
					z1 = legs[i].z + cos(legs[i].first) * legs[i].away[0] * legs[i].radius
					y1 = stand(legs[i], legs[i].first, legs[i].away[0], i)
				else:
					y1 = y0 + 900.0
				if i == 0:
					y0 = FROM
				f.height = maxf(0.0, f.g * pow(f.to - f.from, 2) / 8)
			var s: float = t - f.from
			var long: float = f.to - f.from
			px[n] = lerpf(x0, x1, gone(f, s / long))
			pz[n] = lerpf(z0, z1, gone(f, s / long))
			py[n] = y0 + (y1 - y0) * s / long + f.g * s * (long - s) / 2
			if f.waits > 0.0:
				py[n] = lerpf(y0, y1, pow(gone(f, s / long), 1.6))
			speeds[n] = f.v * (1 + f.hang * cos(TAU * s / long)) / (1 + f.hang)
			if f.waits > 0.0:
				speeds[n] = f.v * lerpf(DRIFT, 1.0, pow(clampf((s / long - f.waits) / (1 - f.waits), 0, 1), 1.5))
			above[n] = Vector3.UP
		else:
			var w := legs[i]
			var times: PackedFloat64Array = w.times
			var s: float = (t - w.from) * times[-1] / (w.to - w.from)
			while k + 2 < times.size() and times[k + 1] < s:
				k += 1
			var part := clampf((s - times[k]) / (times[k + 1] - times[k]), 0, 1)
			var angle: float = w.first + w.sense * lerpf(w.angles[k], w.angles[k + 1], part)
			var r: float = lerpf(w.away[k], w.away[k + 1], part)
			px[n] = w.x + sin(angle) * r * w.radius
			pz[n] = w.z + cos(angle) * r * w.radius
			py[n] = stand(w, angle, r, i)
			speeds[n] = lerpf(w.quick[k], w.quick[k + 1], part)
			var tilt := Land.slope(r) * 0.8
			above[n] = Vector3(-sin(angle) * tilt, 1, -cos(angle) * tilt).normalized()
			if w.rings:
				above[n] = Vector3(cos(w.highest - PI / 2) * 0.0 + sin(w.highest) * w.lean, 1, cos(w.highest) * w.lean).normalized()
				py[n] += 70.0 * pow(maxf(0, 1 - pow((t - w.gap) / 1.6, 2)), 2)      # Over the gap.


func stand(w: Dictionary, angle: float, r: float, i: int) -> float:
	if w.rings:
		return ring_height(w, angle, r * w.radius)
	return relief(w.x + sin(angle) * r * w.radius, w.z + cos(angle) * r * w.radius, i)


## Wherever the way still comes under the sheet it is carried over it, by degrees.
func lift() -> void:
	const EACH := 4
	var many := count / EACH + 1
	var under := PackedFloat64Array()
	under.resize(many)
	for k in many:
		var n := mini(k * EACH, count - 1)
		under[k] = maxf(0.0, relief(px[n], pz[n], leg_at(n * STEP - BEFORE)) - py[n])
	var more := PackedFloat64Array()
	more.resize(count)
	const NEAR := 18               # More than a second to both sides.
	var most := PackedFloat64Array()
	most.resize(many)
	for k in many:
		if under[k] > 0.0:
			raises.append(Vector2(k * EACH * STEP - BEFORE, under[k]))
			for j in range(maxi(0, k - NEAR), mini(many, k + NEAR + 1)):
				most[j] = maxf(most[j], under[k])
	for n in count:
		more[n] = lerpf(most[n / EACH], most[mini(n / EACH + 1, many - 1)], float(n % EACH) / EACH)
	even(more, 0.55)
	even(more, 0.55)
	for n in count:
		py[n] += more[n]


## Makes all of it larger. Every angle and every moment stays as it was; how far and how fast we go grows.
func enlarge() -> void:
	for n in count:
		px[n] *= SCALE
		py[n] *= SCALE
		pz[n] *= SCALE
		speeds[n] *= SCALE
	for w in legs:
		for what in ["x", "z", "radius", "depth", "near", "stands"]:
			if w.has(what):
				w[what] *= SCALE
	for f in flights:
		for what in ["v", "g", "up", "down", "height"]:
			if f.has(what):
				f[what] *= SCALE


## Which way we look: where we go, as a head follows it, and the horizon as the seat of our balance feels it.
func look() -> void:
	even(py, 0.24)
	even(py, 0.24)
	lift()
	for n in range(1, count - 1):
		var d := Vector3(px[n + 1] - px[n - 1], py[n + 1] - py[n - 1], pz[n + 1] - pz[n - 1])
		ahead[n] = d.normalized()
	ahead[0] = ahead[1]
	ahead[count - 1] = ahead[count - 2]
	even_all(ahead, 0.55)
	even_all(ahead, 0.55)
	even_all(above, 0.8)
	even_all(above, 0.8)


## The acrobatics: only where the song is at its fullest, so that they mean something, and never two close together.
## We roll round the way we go, so that what we fly to stays in the middle, or go over backwards once where we are thrown
## up most steeply. The rest of the time the view is steady.
func choose_stunts() -> void:
	var found: Array[Dictionary] = []
	for i in range(1, flights.size()):
		var f := flights[i]
		var long: float = minf(f.to, map.length - 1.0) - f.from
		if long < 3.2 or f.full < 0.5 and long < 20:
			continue
		var worth: float = f.full + 0.8 * maxf(0.0, drama.change(legs[i - 1].from)) + 0.15 * minf(long, 6.0)
		for b in map.big:
			if absf(b.time - f.from) < 1.5:
				worth += 0.4 * b.strength
				break
		found.append({worth = worth, flight = i})
	found.sort_custom(func(x, y): return x.worth > y.worth)
	var steepest := found.map(func(x): return flights[x.flight].up / flights[x.flight].v)
	steepest.sort()
	for x in found:
		var i: int = x.flight
		var f := flights[i]
		var end: float = minf(f.to, map.length - 1.0)
		var long: float = end - f.from
		var lasts: float = clampf(long - 0.9, 2.5, 5.5)
		var from: float = f.from + minf(0.35, (long - lasts) / 2) if long < 20 else f.from + long / 2 - lasts / 2
		if stunts.any(func(o): return absf(o.from - from) < 24.0):
			continue
		var side: float = legs[i - 1].sense
		var loop: bool = lasts > 3.4 and steepest.bsearch(f.up / f.v) > steepest.size() * 0.75
		var s := {from = from, to = from + lasts, axis = Vector3.RIGHT if loop else Vector3(0, 0, -side), turns = 1.0, wide = 0.0 if loop else 60.0 * SCALE, wall = false, kind = "loop" if loop else "roll"}
		for m in range(3, 18):     # No wider than there is room for.
			var t: float = lerpf(s.from, s.to, m / 20.0)
			s.wide = clampf(height(t) - relief(at_x(t), at_z(t), i), 0.0, s.wide / 0.7) * 0.7
		stunts.append(s)
	stunts.sort_custom(func(x, y): return x.from < y.from)


## How the ship is turned against the way it goes at a moment, and how far beside its way it is, in its own directions.
func stunt_at(t: float) -> Dictionary:
	var low := 0
	var high := stunts.size()
	while low < high:
		var m := (low + high) / 2
		if stunts[m].to < t:
			low = m + 1
		else:
			high = m
	if low == stunts.size() or t <= stunts[low].from:
		return {turn = Basis.IDENTITY, beside = Vector3.ZERO, kind = ""}
	var s := stunts[low]
	var u: float = (t - s.from) / (s.to - s.from)
	const E := 0.24                    # The jets start the turn and stop it; between them it goes on by itself.
	var done := 0.0
	if u < E:
		done = u * u / (2 * E)
	elif u > 1 - E:
		done = 1 - E - (1 - u) * (1 - u) / (2 * E)
	else:
		done = u - E / 2
	var turn := Basis(s.axis, done / (1 - E) * TAU * s.turns)
	var out: float = pow(sin(PI * u), 2) * s.wide
	return {turn = turn, beside = (Vector3.UP * out * 1.6 if s.wall else -(turn * Vector3.UP) * out), kind = s.kind}


static func even(list: PackedFloat64Array, seconds: float) -> void:
	var half := int(seconds / STEP)
	var old := list.duplicate()
	var sum := 0.0
	for n in range(0, mini(2 * half + 1, old.size())):
		sum += old[n]
	for n in range(half, old.size() - half):
		if n > half:
			sum += old[n + half] - old[n - half - 1]
		list[n] = sum / (2 * half + 1)


static func even_all(list: PackedVector3Array, seconds: float) -> void:
	var half := int(seconds / STEP)
	var old := list.duplicate()
	var sum := Vector3.ZERO
	for n in range(0, mini(2 * half + 1, old.size())):
		sum += old[n]
	for n in range(half, old.size() - half):
		if n > half:
			sum += old[n + half] - old[n - half - 1]
		if n % 2000 == 0:          # So that small errors do not add up.
			sum = Vector3.ZERO
			for m in range(n - half, n + half + 1):
				sum += old[m]
		list[n] = sum / (2 * half + 1)


# ---------------------------------------------------------------- asked every frame

func _step(t: float) -> Vector2:
	var x := clampf((t + BEFORE) / STEP, 0, count - 2.001)
	return Vector2(int(x), x - int(x))


func at_x(t: float) -> float:
	var s := _step(t)
	return lerpf(px[int(s.x)], px[int(s.x) + 1], s.y)


func at_z(t: float) -> float:
	var s := _step(t)
	return lerpf(pz[int(s.x)], pz[int(s.x) + 1], s.y)


func height(t: float) -> float:
	var s := _step(t)
	return lerpf(py[int(s.x)], py[int(s.x) + 1], s.y)


func speed_at(t: float) -> float:
	var s := _step(t)
	return lerpf(speeds[int(s.x)], speeds[int(s.x) + 1], s.y)


func ahead_at(t: float) -> Vector3:
	var s := _step(t)
	return ahead[int(s.x)].lerp(ahead[int(s.x) + 1], s.y).normalized()


func above_at(t: float) -> Vector3:
	var s := _step(t)
	return above[int(s.x)].lerp(above[int(s.x) + 1], s.y).normalized()


## The leg we are in or fly to.
func leg_at(t: float) -> int:
	var low := 0
	var high := legs.size()
	while low < high:
		var m := (low + high) / 2
		if legs[m].to < t:
			low = m + 1
		else:
			high = m
	return mini(low, legs.size() - 1)
