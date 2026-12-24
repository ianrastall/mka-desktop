extends RefCounted
## The default score for Space-time: from a song's map, where the ride goes, how fast, and which
## trick answers which moment. Everything is known before the song starts, so any moment can be shown.
##
## A map may bring a route of its own, for a journey through a whole mix. Each stop has "at" and one of these:
##   body             the planet passed at that time, or with "to", circled in its well until then
##     moon           the well is that of its moon
##     turn           -1 circles the other way; radius: about how wide
##     rings          circled on its rings instead, with a jump over the gap in them at "gap"
##   float            thrown clear of the sheet until "to"
##   stones           a list of times; at each we touch a rock, and fly from one to the next
##   sun              the lowest point: round the Sun, and out again past the bodies in "out", each with its time
##   roll             a whole turn in the air, until "to"

const STEP := 1.0 / 60.0
const BEFORE := 4.0          # Seconds of road before the song and after it.
const AFTER := 16.0
const PULL := 30.0           # What draws us back to the sheet, in its units and seconds. For arcs that must be true.
const WHIP := 2.6            # Half the time it takes to swing round the Sun,
const ROUND := 75.0          # how fast that goes,
const BOOST := 0.75         # How much faster a comet leaves us,
const SPENT := 1.5           # and how long that lasts.
const ASIDE := 0.17          # and how far, in radians, the way out lies from the way in.

var map: SongMap
var count := 0
var way := PackedFloat64Array()        # Distance ridden at each step.
var px := PackedFloat64Array()
var pz := PackedFloat64Array()
var head := PackedFloat32Array()       # Heading; 0 is along +z.
var tricks: Array[Dictionary] = []     # from, to (lands), kind, height. A true arc is PULL t2 / 8 high.
var bowls: Array[Dictionary] = []      # from, to, x, z, depth, radius, section
var rails: Array[Dictionary] = []      # from, to
var stones: Array[Dictionary] = []     # time, first and last of their row
var floats: Array[Dictionary] = []     # from, to
var sun_time := INF                    # When we are nearest to the Sun, if we go round it.
var fall_time := INF                   # When the fall towards it begins.
var boosts: Array[Dictionary] = []     # time, side: a comet overtakes us there, and its pull takes us along.
var starts := PackedFloat64Array()     # Where the sections begin.


func _init(song: SongMap) -> void:
	map = song
	count = int((map.length + BEFORE + AFTER) / STEP) + 2
	for s in map.sections:
		starts.append(s.start)
	if map.route:
		follow_route()
	else:
		choose_bowl()
		choose_rail()
	choose_tricks()
	choose_boosts()
	lay_road()


func follow_route() -> void:
	for r in map.route:
		if r.has("sun"):
			sun_time = r.at
			fall_time = r.get("fall", r.at - 60)
		elif r.has("float"):
			floats.append({from = r.at, to = r.to})
		elif r.has("stones"):
			for i in r.stones.size():
				stones.append({time = float(r.stones[i]), first = i == 0, last = i == r.stones.size() - 1})
		elif r.has("body") and r.to > r.at:
			bowls.append({from = r.at, to = r.to, section = section_at(r.at + 1), body = r.body, moon = r.get("moon", ""), turn = r.get("turn", 1),
					wide = r.get("radius", 21.0), rings = r.has("rings"), gap = float(r.get("gap", INF))})


func section_at(t: float) -> int:
	return maxi(0, starts.bsearch(t, false) - 1)


## The measure that begins at or before a time, so that things start on the music.
func measure_before(t: float) -> float:
	var i := map.measures.bsearch(t + 0.05) - 1
	return map.measures[i] if i >= 0 else t


func choose_bowl() -> void:
	# A calmer stretch in the middle of the song, without words, is ridden round the inside of a great well.
	# A long song may have two, well apart.
	for i in 2:
		choose_one_bowl()
	bowls.sort_custom(func(a, b): return a.from < b.from)


func choose_one_bowl() -> void:
	var best := {}
	for i in range(1, map.sections.size() - 1):
		var s := map.sections[i]
		var long: float = s.end - s.start
		var place: float = (s.start + s.end) / 2 / map.length
		if s.voice or long < 8 or place < 0.3 or place > 0.85 or s.level > 0.75:
			continue
		if bowls.any(func(w): return s.start < w.to + 60 and s.end > w.from - 60):
			continue
		var worth: float = minf(long, 24) * (1.2 - s.level)
		if best.is_empty() or worth > best.worth:
			best = {worth = worth, from = s.start, to = minf(s.end, s.start + 30), section = i}
	if best:
		bowls.append(best)


func choose_rail() -> void:
	# A busy stretch without words in the second half is ridden along a cosmic string.
	var best := {}
	for i in range(1, map.sections.size() - 1):
		var s := map.sections[i]
		var long: float = s.end - s.start
		if s.voice or long < 6 or s.start < map.length * 0.4 or bowls.any(func(w): return w.section == i):
			continue
		var many := 0.0
		for k in range(SongMap.first(map.notes, s.start), SongMap.first(map.notes, s.end)):
			many += map.notes[k].strength * (2.5 if map.notes[k].instrument == "lead" else 1.0)   # A solo above all.
		var worth: float = many / long * s.level
		if worth > 0.8 and (best.is_empty() or worth > best.worth):
			best = {worth = worth, from = s.start, to = minf(s.end, s.start + 40)}
	if best:
		rails.append(best)


func choose_tricks() -> void:
	const TURNS := ["flip", "spin", "back", "tuck"]
	var greatest := {}             # Only one trick in a song is the great one: the last of the strongest.
	for b in map.big:
		if greatest.is_empty() or b.strength >= greatest.strength:
			greatest = b
	var used := 0
	var free := 0.0
	for b in worth_a_trick(greatest):
		var land: float = b.time
		var great: bool = b == greatest
		var onto_rail := rails.any(func(r): return absf(r.from - land) < 1)
		var into_bowl := bowls.any(func(w): return absf(w.from - land) < 1)
		var inside := bowls.any(func(w): return land > w.from + 1 and land < w.to + (4.5 if w.get("rings", false) else 2.5)) or rails.any(func(r): return land > r.from + 1 and land < r.to + 2)
		inside = inside or stones.any(func(s): return land > s.time - 3.2 and land < s.time + 5.0) or floats.any(func(f): return land > f.from - 3 and land < f.to + 4)
		if inside or land > sun_time - 9:
			continue
		var off := measure_before(land - (2.6 if great else 1.4))
		off = maxf(off, land - (3.1 if great else 2.4))
		if off < free or off < 1:
			great = false
			off = maxf(free, land - 1.6)
			if land - off < 1.5 or off < 1:
				continue
		var kind: String = TURNS[used % TURNS.size()]
		if great:
			kind = "great"
		elif onto_rail:
			kind = "hop"
		elif into_bowl:
			kind = "drop"
		else:
			used += 1
		var long := land - off
		tricks.append({from = off, to = land, kind = kind, height = PULL * long * long / 8})
		free = land + 1.5
	for r in rails:            # Off the string at its end, or a hop on when no big moment gives one.
		if not tricks.any(func(k): return absf(k.to - r.from) < 1):
			tricks.append({from = r.from - 1.2, to = r.from, kind = "hop", height = PULL * 1.2 * 1.2 / 8})
		if not tricks.any(func(k): return k.from < r.to + 1.1 and k.to > r.to):
			tricks.append({from = r.to, to = r.to + 1.1, kind = "hop", height = PULL * 1.1 * 1.1 / 8})
	for s in stones:
		if s.first:
			tricks.append({from = s.time - 1.6, to = s.time - 0.11, kind = "hop", height = PULL * 1.49 * 1.49 / 8})
		if s.last:
			tricks.append({from = s.time + 0.11, to = s.time + 1.7, kind = "back", height = PULL * 1.59 * 1.59 / 8})
	for i in stones.size():
		if not stones[i].last:
			var off: float = stones[i].time + 0.11
			var land: float = stones[i + 1].time - 0.11
			tricks.append({from = off, to = land, kind = "tuck" if land - off > 2 else ["step", "hop", "step", "shove"][i % 4], height = PULL * (land - off) * (land - off) / 8})
	for f in floats:
		tricks.append({from = f.from, to = f.to, kind = "float", height = 52.0})
	for r in map.route:
		if r.has("roll"):
			tricks.append({from = r.at, to = r.to, kind = r.roll, height = 0.0})
	if map.route:
		for b in bowls:        # Down into each well, or over the ridge from the one before.
			if not tricks.any(func(k): return k.to > b.from - 3.5 and k.from < b.from + 1):
				tricks.append({from = b.from - 1.6, to = b.from, kind = "hop", height = PULL * 1.6 * 1.6 / 8})
			if b.rings:
				tricks.append({from = b.gap - 0.55, to = b.gap, kind = "gap", height = PULL * 0.55 * 0.55 / 8 + 1.2})
				tricks.append({from = b.to, to = b.to + 1.3, kind = "hop", height = PULL * 1.3 * 1.3 / 8})
	tricks.sort_custom(func(a, b): return a.from < b.from)


## The big moments that get a trick: the strongest first, and never two close together, so that
## a row of great chords is ridden and not tumbled through.
func worth_a_trick(greatest: Dictionary) -> Array[Dictionary]:
	const APART := 6.0
	var enters := func(b): return bowls.any(func(w): return absf(w.from - b.time) < 1) or rails.any(func(r): return absf(r.from - b.time) < 1)
	var order := map.big.filter(func(b): return b.strength >= 0.5 or b == greatest)
	var rank := func(b): return b.strength + (2.0 if b == greatest else 0.0) + (1.0 if enters.call(b) else 0.0)
	order.sort_custom(func(a, b): return a.time < b.time if is_equal_approx(rank.call(a), rank.call(b)) else rank.call(a) > rank.call(b))
	var chosen: Array[Dictionary] = []
	for b in order:
		if not chosen.any(func(c): return absf(c.time - b.time) < APART):
			chosen.append(b)
	chosen.sort_custom(func(a, b): return a.time < b.time)
	return chosen


## A comet that overtakes us close by pulls us after it. It comes where the music lifts: at the start of a
## stronger section, or as a trick lands.
func choose_boosts() -> void:
	var free := func(t: float) -> bool:
		return (t > 3 and t < minf(sun_time - 12, map.length - 6)
				and not bowls.any(func(w): return t > w.from - 6 and t < w.to + 1.5)
				and not rails.any(func(r): return t > r.from - 3 and t < r.to + 1.5)
				and not floats.any(func(f): return t > f.from - 5 and t < f.to + 2)
				and not stones.any(func(s): return absf(t - s.time) < 6)
				and not tricks.any(func(k): return t > k.from - 0.6 and t < k.to - 0.05))
	var found: Array[Dictionary] = []
	for i in range(1, map.sections.size()):
		var rise: float = map.sections[i].level - map.sections[i - 1].level
		if rise > 0.03:
			found.append({time = map.sections[i].start, worth = 1.0 + rise})
	for k in tricks:
		if k.height > 0:
			found.append({time = k.to, worth = minf(0.9, k.height / 40)})
	found = found.filter(func(b): return free.call(b.time))
	found.sort_custom(func(a, b): return a.time < b.time if is_equal_approx(a.worth, b.worth) else a.worth > b.worth)
	for b in found:
		if not boosts.any(func(o): return absf(o.time - b.time) < 14):
			boosts.append(b)
	boosts.sort_custom(func(a, b): return a.time < b.time)
	for i in boosts.size():
		boosts[i].side = 1.0 if i % 2 else -1.0


## A speed is held through a section. It is reached as the section begins.
func pace(level: float) -> float:
	return lerpf(9.0, 27.0, level)


func held(t: float, value: Callable) -> float:
	var near := maxi(0, starts.bsearch(t - 4.0) - 2)
	var v: float = value.call(map.sections[near])
	for i in range(near + 1, map.sections.size()):
		var s := map.sections[i]
		if t < s.start - 1.0:
			break
		v = lerpf(v, value.call(s), smoothstep(-1.0, 0.25, t - s.start))
	return v


func lay_road() -> void:
	way.resize(count)
	px.resize(count)
	pz.resize(count)
	head.resize(count)
	var speeds := PackedFloat32Array()
	speeds.resize(count)
	for i in count:
		speeds[i] = hasten(held(i * STEP - BEFORE, func(s): return pace(s.level)), i * STEP - BEFORE)
	for b in boosts:
		for i in range(int((b.time - 0.2 + BEFORE) / STEP), mini(count, int((b.time + 9 + BEFORE) / STEP))):
			var t: float = i * STEP - BEFORE - b.time
			speeds[i] *= 1 + BOOST * smoothstep(-0.1, 0.55, t) * exp(-maxf(0, t - 0.55) / SPENT)
	for w in bowls:
		# Whole turns, so the road goes on in the same direction afterwards.
		var from := int((w.from + BEFORE) / STEP)
		var to := int((w.to + BEFORE) / STEP)
		var length := 0.0
		for i in range(from, to):
			length += speeds[i] * STEP
		w.turns = clampi(roundi(length / (TAU * w.get("wide", 21.0))), 1, 4 if map.route.is_empty() else 12) * w.get("turn", 1)
		w.radius = clampf(length / (TAU * absi(w.turns)), 8, 40)
		w.length = length
		w.done = 0.0
	var heading := 0.0
	for i in count:
		var t := i * STEP - BEFORE
		if i:
			way[i] = way[i - 1] + speeds[i] * STEP
			px[i] = px[i - 1] + sin(heading) * speeds[i] * STEP
			pz[i] = pz[i - 1] + cos(heading) * speeds[i] * STEP
		heading = 0.0
		for w in bowls:
			if i and t > w.from and t < w.to:
				w.done += speeds[i] * STEP
			var u: float = clampf(w.done / w.length, 0, 1) if t < w.to else 1.0      # By distance, so that the circle stays round when the speed changes.
			const E := 0.12       # The share of the time taken to bend in, and out again.
			var part := u * u / (2 * E) if u < E else (u - E / 2 if u < 1 - E else 1 - E - (1 - u) * (1 - u) / (2 * E))
			heading += part / (1 - E) * TAU * w.turns
		if t > sun_time - WHIP:       # Round the Sun against the way of the planets, and out where they will be by then.
			var u := clampf((t - sun_time + WHIP) / (2 * WHIP), 0, 1)
			heading -= (PI - ASIDE) * u * u * u * (u * (u * 6 - 15) + 10)
		head[i] = heading
	for w in bowls:
		var from := int((lerpf(w.from, w.to, 0.15) + BEFORE) / STEP)
		var to := int((lerpf(w.from, w.to, 0.85) + BEFORE) / STEP)
		var least := Vector2(INF, INF)
		var most := -least
		for i in range(from, to):
			least = least.min(Vector2(px[i], pz[i]))
			most = most.max(Vector2(px[i], pz[i]))
		var middle := (least + most) / 2
		w.x = middle.x
		w.z = middle.y
		w.radius = (most.x - least.x + most.y - least.y) / 4
		w.depth = w.radius * 1.5           # As steep as a bank of 38 degrees where we circle.


## A long fall gathers speed, and so does being thrown.
func hasten(speed: float, t: float) -> float:
	for f in floats:
		speed = lerpf(speed, 30.0, smoothstep(f.from - 1.0, f.from + 0.5, t) * (1 - smoothstep(f.to - 4.0, f.to + 1.0, t)))
	if t > fall_time:
		speed *= 1 + 1.3 * pow(clampf((t - fall_time) / (sun_time - fall_time), 0, 1), 2)
		speed = lerpf(speed, ROUND, smoothstep(sun_time - 7, sun_time - 1, t))
	return speed


## The way out from the Sun: straight, and as far along at each time as the knots say (time, distance, speed).
func lay_out(knots: Array[Vector3]) -> void:
	var from := int((sun_time + WHIP + BEFORE) / STEP) + 1
	var a := Vector2(px[from], pz[from])
	var d := way[from]
	var dir := Vector2(sin(head[from]), cos(head[from]))
	var all: Array[Vector3] = [Vector3(from * STEP - BEFORE, 0, ROUND)]
	all.append_array(knots)
	var k := 0
	for i in range(from, count):
		var t := i * STEP - BEFORE
		while k + 2 < all.size() and t > all[k + 1].x:
			k += 1
		var p := all[k]
		var q := all[k + 1]
		var long := q.x - p.x
		var u := (t - p.x) / long
		var s := q.y + (t - q.x) * q.z
		if u < 1:
			s = (2 * u * u * u - 3 * u * u + 1) * p.y + (u * u * u - 2 * u * u + u) * long * p.z + (3 * u * u - 2 * u * u * u) * q.y + (u * u * u - u * u) * long * q.z
		px[i] = a.x + dir.x * s
		pz[i] = a.y + dir.y * s
		way[i] = d + s


func _between(list, t: float) -> float:
	var x := clampf((t + BEFORE) / STEP, 0, count - 2.001)
	var i := int(x)
	return lerpf(list[i], list[i + 1], x - i)


func distance(t: float) -> float:
	return _between(way, t)


func place(t: float) -> Vector2:
	return Vector2(_between(px, t), _between(pz, t))


## The place seen from another, without losing what is small beside a long way.
func place_from(t: float, zero: Vector2) -> Vector2:
	return Vector2(_between(px, t) - zero.x, _between(pz, t) - zero.y)


func speed_at(t: float) -> float:
	return (distance(t + STEP) - distance(t - STEP)) / (2 * STEP)


func heading_at(t: float) -> float:
	return _between(head, t)


## The time at which a distance is reached.
func time_at(d: float) -> float:
	return clampi(way.bsearch(d), 0, count - 1) * STEP - BEFORE


func in_bowl(t: float) -> bool:
	return bowls.any(func(w): return t > w.from and t < w.to)
