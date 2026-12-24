extends RefCounted
## The default score for Space-time: from a song's map, where the ride goes, how fast, and which
## trick answers which moment. Everything is known before the song starts, so any moment can be shown.
##
## The ride goes from well to well. It drops into one, whips all the way round it, is thrown out over the
## rim, makes its trick in the air and lands in the next one on a measure. One part of a song goes round
## them all the same way, so that it never sways.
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

## We are small and the wells are vast: it takes ten seconds or more to go round one, and a jump off its rim
## hangs for four or five.

const Tricks := preload("res://space_time/tricks.gd")

const STEP := 1.0 / 60.0
const BEFORE := 4.0          # Seconds of road before the song and after it.
const AFTER := 16.0
const PULL := 10.0           # What draws us back to the sheet, in its units and seconds. For arcs that must be true.
const WHIP := 4.5            # Half the time it takes to swing round the Sun,
const ROUND := 45.0          # how fast that goes,
const BOOST := 0.5         # How much faster a comet leaves us,
const SPENT := 3.0           # and how long that lasts.
const BEND := 0.22           # The share of a turn taken to bend in, and out again.
const SWOOP := 0.6           # How much faster we are down in a well than on its rim,
const HANGS := 0.25          # and how much slower at the top of a jump.
const ONTO := 4.5            # Seconds of the jumps on to the rings of a planet or a rock, and off again,
const OVER := 1.7            # and over the gap in the rings.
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
var loops: Array[Dictionary] = []      # from, to, x, z, radius, depth: the wells we whip round between two jumps.
var carves: Array[Dictionary] = []     # from, to, turn: every stretch in which the way bends. In the air it is straight.
var dealt := [0, 0]                    # How many maneuvers have been given out, calm and loud.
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
	choose_moves()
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
			var ends: float = r.stones[-1]
			var kept: Array[float] = []        # Not all of them: it takes a few seconds to fly from one to the next.
			for s in r.stones:
				if kept.is_empty() or s == ends or (s - kept[-1] > 3.7 and ends - s > 3.7):
					kept.append(float(s))
			for i in kept.size():
				stones.append({time = kept[i], first = i == 0, last = i == kept.size() - 1})
		elif r.has("body") and r.to > r.at:
			bowls.append({from = r.at, to = r.to, section = section_at(r.at + 1), body = r.body, moon = r.get("moon", ""), turn = r.get("turn", 1),
					wide = r.get("radius", 21.0), rings = r.has("rings"), gap = float(r.get("gap", INF))})


func section_at(t: float) -> int:
	return maxi(0, starts.bsearch(t, false) - 1)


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


## Cuts the song into stretches that are open, or inside a great well, and fills each with jumps.
func choose_moves() -> void:
	var greatest := {}             # Only one trick in a song is the great one: the last of the strongest.
	for b in map.big:
		if greatest.is_empty() or b.strength >= greatest.strength:
			greatest = b
	var taken: Array[Dictionary] = []      # Stretches that are ridden in some other way: from, to, jump (long, into it)
	for r in rails:
		taken.append({from = r.from, to = r.to + 2.6, jump = 3.0})
		tricks.append({from = r.to, to = r.to + 2.6, kind = "air"})
	for f in floats:
		taken.append({from = f.from, to = f.to, jump = 0.0})
		tricks.append({from = f.from, to = f.to, kind = "float"})
	var row := 0.0
	for i in stones.size():
		var s := stones[i]
		if s.first:
			row = s.time
		if s.last:
			taken.append({from = row - 0.11, to = s.time + ONTO, jump = ONTO - 0.11})
			tricks.append({from = s.time + 0.11, to = s.time + ONTO, kind = "back"})
		else:
			var off: float = s.time + 0.11
			var land: float = stones[i + 1].time - 0.11
			tricks.append({from = off, to = land, kind = ["air", "tweak", "barrel", "half"][i % 4]})
	for b in bowls:
		if b.get("rings", false):
			taken.append({from = b.from, to = b.to + ONTO, jump = ONTO})
			hop_along(b)
		else:
			taken.append({from = b.from, to = b.to, jump = 0.0, bowl = b})
	if sun_time < INF:
		taken.append({from = sun_time - 14.0, to = INF, jump = 0.0})
	taken.sort_custom(func(a, b): return a.from < b.from)
	var heading := 0.0
	var at := 1.0
	for w in taken + [{from = map.length + 2.0, to = INF, jump = 0.0}]:
		if w.from - at > 0.5:
			var into: bool = w.has("bowl")
			heading = fill(at, w.from, w.jump, into, {}, heading, 0.0 if not is_finite(w.to) else INF, greatest)
		if w.has("bowl"):
			heading = fill(w.from, w.to, 0.0, true, w.bowl, heading, heading, greatest)
		at = w.to
	for r in map.route:
		if r.has("roll"):
			var middle: float = (r.at + r.to) / 2
			var half := maxf(3.0, (r.to - r.at) / 2)
			tricks.append({from = middle - half, to = middle + half, kind = {tuck = "barrel", spin = "cork"}.get(r.roll, r.roll), height = 0.0})
	for k in tricks:
		if not k.has("height"):
			k.height = 60.0 if k.kind == "float" else PULL * pow(k.to - k.from, 2) / 8
	tricks.sort_custom(func(a, b): return a.from < b.from)
	carves.sort_custom(func(a, b): return a.from < b.from)
	loops.sort_custom(func(a, b): return a.from < b.from)


## Fills a stretch with turn and jump, turn and jump. Every landing is on a measure, if there is one near.
## jump is how long the last jump must be, or 0 to choose; lands says that the stretch ends with a landing.
## Gives back the heading in which it leaves.
func fill(from: float, to: float, jump: float, lands: bool, bowl: Dictionary, heading: float, leave: float, greatest: Dictionary) -> float:
	var marks: Array[float] = [from]
	while marks[-1] < to:
		var last := marks[-1]
		var level: float = map.sections[section_at(last + 0.5)].level if map.sections else 0.5
		var next := next_landing(last, lerpf(19.0, 14.5, level) if bowl.is_empty() else lerpf(13.0, 10.5, level))
		if last > fall_time - 3:   # Great wide sweeps in the fall to the Sun, as it is fast.
			next = next_landing(last, 16.0, 12.0)
		if to - next < 8.5:
			next = to if to - last < 19 else next_landing(last, (to - last) / 2)
			if to - next < 7:
				next = to
		marks.append(next)
	var inside: Array[Dictionary] = []
	for i in marks.size() - 1:
		var a := marks[i]
		var b := marks[i + 1]
		var ends := i == marks.size() - 2
		var air := minf(b - a, clampf((b - a) * 0.38, 3.2, 5.4))
		var great := greatest and absf(greatest.time - b) < 0.3
		if great:
			air = minf(6.0, (b - a) * 0.5)
		if ends and jump:
			air = jump
		elif ends and not lands:
			air = 0.0
		var turn := {from = a, to = b - air, turn = 0.0}
		if air > 0:
			tricks.append({from = b - air, to = b, kind = "great" if great else maneuver(section_at(b - 0.5), air), open = bowl.is_empty()})
		if turn.to - turn.from < 0.4:
			continue
		carves.append(turn)
		if bowl:
			inside.append(turn)
			continue
		var section := section_at(a + 0.5)
		var way_round := 1.0 if section % 2 else -1.0
		var h := fposmod(sin((a + 3.1) * 127.1) * 43758.5, 1.0)
		var next_heading := (h - 0.5) * 1.3
		if ends and is_finite(leave):
			next_heading = leave
		if turn.to - turn.from > 5.0:
			turn.turn = way_round * TAU + next_heading - heading
			turn.rim = loops.size() % 4 == 2       # Now and then along the edge, with the whole pit below us.
			loops.append(turn)
		else:                      # No time to go all the way round.
			turn.turn = next_heading - heading
		heading = next_heading
	if bowl:
		bowl.turning = inside
	return heading


## The best place to land about so many seconds on: a measure, sooner one in which something begins.
func next_landing(last: float, wanted: float, soonest := 8.0) -> float:
	var best := last + wanted
	var least := INF
	for i in range(maxi(0, map.measures.bsearch(last + soonest)), map.measures.size()):
		var t: float = map.measures[i]
		if t > last + wanted + 5.0:
			break
		var off := absf(t - last - wanted)
		var j := starts.bsearch(t - 0.3)
		if j < starts.size() and starts[j] < t + 0.3:
			off -= 3.0
		for b in map.big.slice(SongMap.first(map.big, t - 0.2), SongMap.first(map.big, t + 0.2)):
			off -= b.strength * 2
		if off < least:
			least = off
			best = t
	return best


## The next one in turn, for a loud part or for a calm one.
func maneuver(section: int, air: float) -> String:
	if air < 2.0:
		return "hop"
	var loud: bool = map.sections[section].level > 0.45 if map.sections else true
	var from: Array = Tricks.LOUD if loud else Tricks.CALM
	dealt[int(loud)] += 1
	var kind: String = from[(dealt[int(loud)] - 1) % from.size()]
	if air < {"mctwist": 4.9, "back": 4.4, "front": 4.4, "cork": 4.4, "barrel": 4.0, "invert": 4.0}.get(kind, 0.0):      # No time to turn over slowly.
		kind = ["tweak", "half", "air"][dealt[int(loud)] % 3]
	if tricks and tricks[-1].kind == kind:
		kind = "air" if kind != "air" else "tweak"
	return kind


## Along the rings of a planet, with a jump every few measures and one over the gap.
func hop_along(b: Dictionary) -> void:
	tricks.append({from = b.gap - OVER, to = b.gap, kind = "gap", height = PULL * OVER * OVER / 8 + 1.2})
	tricks.append({from = b.to, to = b.to + ONTO, kind = "back"})
	var i := 0
	for m in map.measures:
		if m > b.from + 6 and m < b.to - 4 and absf(m - 1.5 - b.gap) > 4.0:
			i += 1
			if i % 4 == 0:
				tricks.append({from = m - 3.0, to = m, kind = ["tweak", "half", "air"][i / 4 % 3]})


## A comet that overtakes us close by pulls us after it. It comes as we are thrown out of a well, where the
## music lifts first of all, and leads us through the jump.
func choose_boosts() -> void:
	var found: Array[Dictionary] = []
	for k in tricks:
		if k.get("open", false) and k.kind != "hop":
			var i := section_at(k.to + 0.3)
			var rise: float = map.sections[i].level - map.sections[i - 1].level if i > 0 and absf(starts[i] - k.to) < 0.4 else 0.0
			found.append({time = k.from, worth = 1.0 + rise if rise > 0.03 else minf(0.9, k.height / 40)})
	found.sort_custom(func(a, b): return a.time < b.time if is_equal_approx(a.worth, b.worth) else a.worth > b.worth)
	for b in found:
		if not boosts.any(func(o): return absf(o.time - b.time) < 30):
			boosts.append(b)
	boosts.sort_custom(func(a, b): return a.time < b.time)
	for i in boosts.size():
		boosts[i].side = 1.0 if i % 2 else -1.0


## A speed is held through a section. It is reached as the section begins.
func pace(level: float) -> float:
	return lerpf(11.0, 17.0, level)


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
		for i in range(int((b.time - 0.2 + BEFORE) / STEP), mini(count, int((b.time + 18 + BEFORE) / STEP))):
			var t: float = i * STEP - BEFORE - b.time
			speeds[i] *= 1 + BOOST * smoothstep(-0.2, 1.5, t) * exp(-maxf(0, t - 1.5) / SPENT)
	for w in carves:
		for i in range(int((w.from + BEFORE) / STEP), mini(count, int((w.to + BEFORE) / STEP))):
			speeds[i] *= 1 + SWOOP * pow(sin((i * STEP - BEFORE - w.from) / (w.to - w.from) * PI), 2)
	for k in tricks:
		if k.height > 0 and k.kind != "float":
			var slow := 0.6 if k.kind == "invert" else HANGS
			for i in range(int((k.from + BEFORE) / STEP), mini(count, int((k.to + BEFORE) / STEP))):
				speeds[i] *= 1 - slow * pow(sin((i * STEP - BEFORE - k.from) / (k.to - k.from) * PI), 2)
	for n in bowls.size():
		var w := bowls[n]
		if not w.get("rings", false):
			for c in w.turning:
				c.bowl = n
			if w.turning:
				w.turning[-1].leaves = true
			continue
		# Whole turns along the rings, so that the road goes on in the same direction afterwards.
		var length := 0.0
		for i in range(int((w.from + BEFORE) / STEP), int((w.to + BEFORE) / STEP)):
			length += speeds[i] * STEP
		w.turns = maxi(1, roundi(length / (TAU * w.wide * 1.5))) * w.turn
		w.turning = [{from = w.from, to = w.to, turn = w.turns * TAU, even = true}]
		carves.append_array(w.turning)
	carves.sort_custom(func(a, b): return a.from < b.from)
	var heading := 0.0
	var bent := 0.0                    # By the turns that are over.
	var swing := 0.0                   # How fast it bends in a great well.
	var k := 0
	for i in count:
		var t := i * STEP - BEFORE
		if i:
			way[i] = way[i - 1] + speeds[i] * STEP
			px[i] = px[i - 1] + sin(heading) * speeds[i] * STEP
			pz[i] = pz[i - 1] + cos(heading) * speeds[i] * STEP
		while k < carves.size() and t >= carves[k].to:
			bent += carves[k].turn
			k += 1
			swing = 0.0
		heading = bent
		if k < carves.size() and t > carves[k].from and carves[k].has("bowl"):
			var c := carves[k]
			var w := bowls[c.bowl]
			var here := Vector2(px[i], pz[i])
			var way_round := float(w.get("turn", 1))
			if not w.has("x"):         # We drop in beside its middle.
				w.leave = bent
				w.wide = maxf(26.0, w.get("wide", 24.0) * 1.4)
				var in_: Vector2 = here + Vector2(cos(bent), -sin(bent)) * way_round * w.wide * 1.25
				w.x = in_.x
				w.z = in_.y
				w.turns = 0.0
			if c.has("leaves"):
				if not c.has("bowl_turn"):     # The last bend brings us back to the heading in which we came.
					var least := deg_to_rad(clampf(remap(c.to - c.from, 5, 9, -30, 60), -30, 60))      # As far round as there is time for.
					c.bowl_turn = fposmod((w.leave - bent) * way_round - least, TAU) + least
					c.turn = c.bowl_turn * way_round
					w.turns = roundf((bent + c.turn - w.leave) / TAU)
			else:
				swing = steer(c, w, here, bent, speeds[i], t, swing)
				bent += swing * STEP
				heading = bent
		if k < carves.size() and t > carves[k].from and (not carves[k].has("bowl") or carves[k].has("leaves")):
			var u: float = (t - carves[k].from) / (carves[k].to - carves[k].from)
			var e := 0.06 if carves[k].has("even") else BEND
			var part := u * u / (2 * e) if u < e else (u - e / 2 if u < 1 - e else 1 - e - (1 - u) * (1 - u) / (2 * e))
			heading += part / (1 - e) * carves[k].turn
		if t > sun_time - WHIP:       # Round the Sun against the way of the planets, and out where they will be by then.
			var u := clampf((t - sun_time + WHIP) / (2 * WHIP), 0, 1)
			heading -= (PI - ASIDE) * u * u * u * (u * (u * 6 - 15) + 10)
		head[i] = heading
	for w in loops:
		find_middle(w, [w], 0.2, 0.8)
		if w.get("rim", false):
			w.radius *= 0.62
		w.depth = minf(60, w.radius * 1.5)
	for w in bowls:
		if w.get("rings", false) or w.turning.size() == 1:      # Once round: the well lies where that round has its middle.
			find_middle(w, w.turning, 0.1, 0.9)
		else:
			measure(w)
		w.depth = minf(66, w.radius * 1.5)           # As steep as a bank of 38 degrees where we circle.


## How fast the way bends on the wall of a great well, so that we keep going round its middle: along the wall,
## steeper down the further out the last jump has thrown us. It is straight as we take off and land.
func steer(c: Dictionary, w: Dictionary, here: Vector2, heading: float, speed: float, t: float, swing: float) -> float:
	var out := here - Vector2(w.x, w.z)
	var r := maxf(out.length(), 1.0)
	var way_round := float(w.get("turn", 1))
	var along := atan2(out.x, out.y) + way_round * PI / 2
	var wanted: float = along + way_round * clampf((r - w.wide) / w.wide, -0.5, 1.0) * 0.95
	var bend := clampf(way_round * speed / r + angle_difference(heading, wanted) * 1.5, -1.2, 1.2)
	return lerpf(swing, bend * smoothstep(0.0, 0.8, t - c.from) * smoothstep(0.0, 0.8, c.to - t), 0.06)


func measure(w: Dictionary) -> void:
	w.near = INF
	w.far = 0.0
	for i in range(int((w.from + BEFORE) / STEP), int((w.to - 1.5 + BEFORE) / STEP)):
		var d := Vector2(px[i], pz[i]).distance_to(Vector2(w.x, w.z))
		w.near = minf(w.near, d)
		w.far = maxf(w.far, d)
	w.radius = clampf(w.near * 1.25, 12, 60)


## The middle of what we go round, and how wide its floor is: a little wider than where we come nearest.
func find_middle(w: Dictionary, parts: Array, from: float, to: float) -> void:
	var sum := Vector2.ZERO
	var weight := 0.0
	var ways: Array[Vector2] = []
	for c in parts:
		for i in range(int((lerpf(c.from, c.to, from) + BEFORE) / STEP), int((lerpf(c.from, c.to, to) + BEFORE) / STEP)):
			ways.append(Vector2(px[i], pz[i]))
			var bends := absf(head[i + 1] - head[i])
			sum += ways[-1] * bends
			weight += bends
	var middle := sum / weight
	var near := INF
	var mean := 0.0
	var far := 0.0
	for p in ways:
		near = minf(near, p.distance_to(middle))
		far = maxf(far, p.distance_to(middle))
		mean += p.distance_to(middle) / ways.size()
	w.x = middle.x
	w.z = middle.y
	w.near = near
	w.far = far
	w.radius = clampf(mean if w.has("turning") else lerpf(near, mean, 0.5) * 1.15, 6, 60)


## A long fall gathers speed, and so does being thrown.
func hasten(speed: float, t: float) -> float:
	for f in floats:
		speed = lerpf(speed, 13.0, smoothstep(f.from - 1.0, f.from + 0.5, t) * (1 - smoothstep(f.to - 4.0, f.to + 1.0, t)))
	if t > fall_time:
		speed *= 1 + 1.2 * pow(clampf((t - fall_time) / (sun_time - fall_time), 0, 1), 2)
		speed = lerpf(speed, ROUND, smoothstep(sun_time - 11, sun_time - 2, t))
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
