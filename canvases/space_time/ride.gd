extends RefCounted
## The default score for Space-time: from a song's map, where the ride goes, how fast, and which
## trick answers which moment. Everything is known before the song starts, so any moment can be shown.

const STEP := 1.0 / 60.0
const BEFORE := 4.0          # Seconds of road before the song and after it.
const AFTER := 16.0

var map: SongMap
var count := 0
var way := PackedFloat32Array()        # Distance ridden at each step.
var px := PackedFloat32Array()
var pz := PackedFloat32Array()
var head := PackedFloat32Array()       # Heading; 0 is along +z.
var tricks: Array[Dictionary] = []     # from, to (lands), kind, height
var bowls: Array[Dictionary] = []      # from, to, x, z, depth, radius, section
var rails: Array[Dictionary] = []      # from, to


func _init(song: SongMap) -> void:
	map = song
	count = int((map.length + BEFORE + AFTER) / STEP) + 2
	choose_bowl()
	choose_rail()
	choose_tricks()
	lay_road()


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
		var inside := bowls.any(func(w): return land > w.from + 1 and land < w.to + 2.5) or rails.any(func(r): return land > r.from + 1 and land < r.to + 2)
		if inside:
			continue
		var off := measure_before(land - (3.0 if great else 1.4))
		off = maxf(off, land - (4.4 if great else 2.6))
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
		tricks.append({from = off, to = land, kind = kind, height = {"hop": 5.0, "drop": 7.0, "great": 34.0}.get(kind, 4.0 + 5.5 * long)})
		free = land + 1.5
	for r in rails:            # Off the string at its end, or a hop on when no big moment gives one.
		if not tricks.any(func(k): return absf(k.to - r.from) < 1):
			tricks.append({from = r.from - 1.2, to = r.from, kind = "hop", height = 4.0})
		if not tricks.any(func(k): return k.from < r.to + 1.1 and k.to > r.to):
			tricks.append({from = r.to, to = r.to + 1.1, kind = "hop", height = 2.5})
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


## A speed is held through a section. It is reached as the section begins.
func pace(level: float) -> float:
	return lerpf(9.0, 27.0, level)


func held(t: float, value: Callable) -> float:
	var v: float = value.call(map.sections[0])
	for i in range(1, map.sections.size()):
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
		speeds[i] = held(i * STEP - BEFORE, func(s): return pace(s.level))
	for w in bowls:
		# Whole turns, so the road goes on in the same direction afterwards.
		var from := int((w.from + BEFORE) / STEP)
		var to := int((w.to + BEFORE) / STEP)
		var length := 0.0
		for i in range(from, to):
			length += speeds[i] * STEP
		w.turns = clampi(roundi(length / (TAU * 21.0)), 1, 4)
		w.radius = clampf(length / (TAU * w.turns), 8, 40)
	var heading := 0.0
	for i in count:
		var t := i * STEP - BEFORE
		if i:
			way[i] = way[i - 1] + speeds[i] * STEP
			px[i] = px[i - 1] + sin(heading) * speeds[i] * STEP
			pz[i] = pz[i - 1] + cos(heading) * speeds[i] * STEP
		heading = 0.0
		for w in bowls:
			var u := clampf((t - w.from) / (w.to - w.from), 0, 1)
			const E := 0.12       # The share of the time taken to bend in, and out again.
			var part := u * u / (2 * E) if u < E else (u - E / 2 if u < 1 - E else 1 - E - (1 - u) * (1 - u) / (2 * E))
			heading += part / (1 - E) * TAU * w.turns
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
		w.depth = w.radius * 1.32          # As steep as a bank of 41 degrees where we circle.


func _between(list: PackedFloat32Array, t: float) -> float:
	var x := clampf((t + BEFORE) / STEP, 0, count - 2.001)
	var i := int(x)
	return lerpf(list[i], list[i + 1], x - i)


func distance(t: float) -> float:
	return _between(way, t)


func place(t: float) -> Vector2:
	return Vector2(_between(px, t), _between(pz, t))


func heading_at(t: float) -> float:
	return _between(head, t)


## The time at which a distance is reached.
func time_at(d: float) -> float:
	return clampi(way.bsearch(d), 0, count - 1) * STEP - BEFORE


func in_bowl(t: float) -> bool:
	return bowls.any(func(w): return t > w.from and t < w.to)
