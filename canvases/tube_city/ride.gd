extends RefCounted
## The ride through Tube City, worked out from a song's map: the rules by which the last eleven songs of the Rush video were made.
##
## Speed is a level: it steps up as something kicks in and stays there, and sinks only where the song mellows for a good while.
## Every measure is a round chamber. While a measure plays, its notes light up in the chamber ahead, each at its own place in the
## bar, and we fly in as the next one starts. The drums are built into the tube at the place we pass when they are played.
## We circle the tube one way only.
##
## The map may hold `city`, what is chosen for this song: looks, when, tints, depth, turn, spin, low, speed, floods, calm. What it leaves
## out is worked out here. _init() takes about a second and touches nothing on the screen. at() gives any moment.

const Held := preload("res://tube_city/held.gd")
const Looks := preload("res://tube_city/looks.gd")

const RATE := 60                   # Rows a second in the tables of the way.
const FIRST := 972.2               # Meters a second at the first speed: 3,500 km/h.
const FASTEST := 2.0               # Doublings of it.
const CELL := 48.828125            # Meters of tube to a cell of the table,
const ACROSS := 4096               # cells to a row of its picture,
const ROWS := 14                   # and rows that belong together.
const LEAD := 4000.0               # The table begins so far before our start,
const SEEN := 30000.0              # and ends so far after our end.
const BEFORE := 40000.0            # So much tube lies behind us at the start.
const LONGEST := 1.5               # Seconds that the light of a note on the wall lasts.
const FAR := 1e6
const CALM := 0.42                 # Under this intensity a section is a quiet one.

var map: SongMap
var city := {}
var length := 0.0
var beats := PackedFloat64Array()      # These four go on past the end, so that the tube ahead is never empty.
var eighths := PackedFloat64Array()
var measures := PackedFloat64Array()
var chambers: Array[Dictionary] = []   # from, to, whole (not the second half of a long measure)
var hoops := PackedFloat64Array()
var trusses: Array[Vector2] = []       # When we pass each, and whether it is a great one.
var trusses_at := PackedFloat64Array()
var parts: Array[Dictionary] = []      # The sections: from, to, power (0 to 1), voice, kind
var part_starts := PackedFloat64Array()
var hits: Array[Vector2] = []          # The big moments: time, strength
var lit: Array[Dictionary] = []        # What lights the wall: time, push, which, light, crunch, kick, fades, far, slot
var lit_times := PackedFloat64Array()
var plates: Array[PackedFloat64Array] = []    # The notes in the chambers: place, reach, lane, beside, both, half as long, strength, color
var drums := {}                        # kick, snare, fill and crash: [time, strength, step] each
var sweeps: Array[Vector4] = []        # start, lasts, strength, wide
var floods := PackedInt32Array()
var levels: Array[Vector2] = []        # time, doublings of the first speed

var way := PackedFloat64Array()        # Meters
var lanes := PackedFloat64Array()
var body := PackedFloat32Array()       # How strong the middle, the top and the bottom of the sound are, 30 times a second.
var sheen := PackedFloat32Array()
var bass := PackedFloat32Array()

var pace: Held
var spin: Held
var height: Held
var look: Held
var tint: Array[Held] = []
var held := {}                         # What each section holds.
var table: Image


func _init(song: SongMap) -> void:
	map = song
	length = song.length
	city = Looks.of(song)
	city.merge(song.city, true)
	count_time()
	take_sections()
	choose_looks()
	set_speed()
	lay_way()
	lay_chambers()
	hear_levels()
	big_moments()
	lay_notes()
	lay_drums()
	hold()
	table = write_table()


# ---------------------------------------------------------------- the time of the song

func count_time() -> void:
	for t in map.beats:
		if t >= 0.0 and t < length and (beats.is_empty() or t > beats[-1] + 0.05):
			beats.append(t)
	for t in map.measures:
		if t >= 0.0 and t < length and (measures.is_empty() or t > measures[-1] + 0.2):
			measures.append(t)
	if beats.size() < 2 and measures.size() >= 2:
		for i in measures.size() - 1:
			for k in 4:
				beats.append(lerpf(measures[i], measures[i + 1], k / 4.0))
		beats.append(measures[-1])
	elif beats.size() < 2:                       # Nothing says how it counts.
		beats = PackedFloat64Array(range(ceili(length * 2)).map(func(k): return k * 0.5))
	if measures.size() < 2:
		measures = PackedFloat64Array(range(0, beats.size(), 4).map(func(k): return beats[k]))
	var step := middle_step(beats, 60)
	var bar := middle_step(measures, 12)
	while beats[0] > step * 1.5:                 # A silent opening is counted back from the first beat,
		beats.insert(0, beats[0] - step)
	while measures[0] > bar * 1.5:
		measures.insert(0, measures[0] - bar)
	while beats[-1] < length + 46.0:             # and the end is counted on.
		beats.append(beats[-1] + step)
	while measures[-1] < length + 46.0:
		measures.append(measures[-1] + bar)
	for i in beats.size() - 1:                   # A bar of seven eighths ends with half a beat. That is not halved again.
		eighths.append(beats[i])
		var here := beats[i + 1] - beats[i]
		if here > step * 0.72:
			for k in range(1, maxi(2, roundi(here / step * 2.0))):
				eighths.append(beats[i] + here * k / maxi(2, roundi(here / step * 2.0)))
	eighths.append(beats[-1])


static func middle_step(times: PackedFloat64Array, last: int) -> float:
	var steps := PackedFloat64Array()
	for i in range(maxi(1, times.size() - last), times.size()):
		steps.append(times[i] - times[i - 1])
	steps.sort()
	return maxf(0.1, steps[steps.size() / 2]) if steps else 2.0


## The index of the last entry at or before a time, or 0.
static func last_at(times: PackedFloat64Array, t: float) -> int:
	return maxi(0, times.bsearch(t, false) - 1)


static func nearest(times: PackedFloat64Array, t: float) -> float:
	var i := clampi(times.bsearch(t), 1, times.size() - 1)
	return times[i - 1] if t - times[i - 1] < times[i] - t else times[i]


# ---------------------------------------------------------------- its parts

func take_sections() -> void:
	var kinds := []
	for s in map.sections:
		var key: String = s.alike if s.alike else str(s.start)
		if not kinds.has(key):
			kinds.append(key)
		var from: float = maxf(0.0, s.start)
		# Nothing stays the same for more than half a minute.
		var pieces := 1 if map.city.has("speed") else maxi(1, floori((s.end - from) / 25.0))
		var cuts := PackedFloat64Array([from])
		for k in range(1, pieces):
			var cut := nearest(measures, lerpf(from, s.end, k / float(pieces)))
			if cut > cuts[-1] + 5.0 and cut < s.end - 5.0:
				cuts.append(cut)
		for k in cuts.size():
			parts.append({from = cuts[k], to = cuts[k + 1] if k + 1 < cuts.size() else s.end, power = s.intensity, voice = s.voice, kind = kinds.find(key) + k * 3})
	for p in parts:
		part_starts.append(p.from - 0.07)


func part(t: float) -> Dictionary:
	return parts[last_at(part_starts, t)]


## A value that each section holds. It is reached fast where the song rises, slowly where it falls.
func by(value: Callable, glide := 0.0) -> Held:
	var c := Held.new(value.call(parts[0]))
	for i in range(1, parts.size()):
		var up: bool = parts[i].power > parts[i - 1].power - 0.05
		c.to(parts[i].from - (0.05 if up else 0.5), glide if glide else 0.12 if up else 1.4, value.call(parts[i]))
	return c


## The middle of the song gets colors of its own, and the last third again others.
func choose_looks() -> void:
	var when: Array = city.get("when", [])
	var many: int = city.looks.size()
	if when.is_empty() and many > 1:
		var best := [-INF, -INF]
		var found := [-1.0, -1.0]
		for p in parts:
			var here: float = (0.0 if p.voice else 1.0) + p.power - absf(p.from / length - 0.48)
			if p.from > 0.34 * length and p.from < 0.66 * length and here > best[0]:
				best[0] = here
				found[0] = p.from
		for p in parts:
			var here: float = (0.8 if p.voice else 0.0) + p.power - absf(p.from / length - 0.72)
			if found[0] > 0 and p.from > found[0] + 0.13 * length and p.from < 0.88 * length and here > best[1]:
				best[1] = here
				found[1] = p.from
		if found[0] > 0:
			when.append([found[0], 1])
		if found[1] > 0:
			when.append([found[1], 2 if many > 2 else 0])
	look = Held.new(0.0)
	for w in when:
		look.to(float(w[0]) - 0.02, 0.14, float(w[1]))
	# The tint belongs to the section, not to single hits.
	var used := -1
	for c in 3:
		tint.append(Held.new(1.0))
	for i in parts.size():
		var p := parts[i]
		var k: int = (p.kind + int(look.at(p.from + 0.2)) * 2) % city.tints.size()
		if k == used:
			k = (k + 1) % city.tints.size()
		used = k
		for c in 3:
			tint[c].to(p.from - 0.02, 0.12 if i == 0 or p.power > parts[i - 1].power - 0.05 else 1.2, 2.0 * city.tints[k][c])


# ---------------------------------------------------------------- how fast

func set_speed() -> void:
	if city.has("speed") and city.speed:
		for s in city.speed:
			levels.append(Vector2(s[0], log(float(s[1])) / log(2.0)))
	else:
		levels = speed_levels()
	pace = Held.new(levels[0].y)
	for i in range(1, levels.size()):
		if levels[i].y > levels[i - 1].y:          # It steps up by the moment the big part lands, not after it.
			pace.to(levels[i].x - 1.02, 1.05, levels[i].y)
		else:
			pace.to(levels[i].x - 0.3, 5.5, levels[i].y)


## A rise only counts if it lasts, a fall only if the song truly mellows: no fits and starts.
func speed_levels() -> Array[Vector2]:
	var low := log(1.35) / log(2.0)
	# Sections of about one intensity go together.
	var many := parts.size()
	var cost := PackedFloat64Array([0.0])
	var from := PackedInt32Array([0])
	for j in range(1, many + 1):
		var weight := 0.0
		var sum := 0.0
		var squares := 0.0
		cost.append(INF)
		from.append(0)
		for i in range(j - 1, -1, -1):
			var long: float = parts[i].to - parts[i].from
			weight += long
			sum += long * parts[i].power
			squares += long * parts[i].power * parts[i].power
			var here := cost[i] + squares - sum * sum / weight + 0.26 + maxf(0.0, 11.0 - weight) * 0.25
			if here < cost[j]:
				cost[j] = here
				from[j] = i
	var cuts := PackedInt32Array([many])
	while cuts[0] > 0:
		cuts.insert(0, from[cuts[0]])
	var starts := PackedFloat64Array()
	var level := PackedFloat64Array()
	var order: Array[Vector2] = []
	for k in cuts.size() - 1:
		var weight := 0.0
		var sum := 0.0
		for i in range(cuts[k], cuts[k + 1]):
			weight += parts[i].to - parts[i].from
			sum += (parts[i].to - parts[i].from) * parts[i].power
		starts.append(parts[cuts[k]].from)
		level.append(sum / weight)
		order.append(Vector2(sum / weight, weight))
	starts.append(length)
	order.sort()
	var share := func(s: float) -> float:
		var gone := 0.0
		for o in order:
			gone += o.y
			if gone >= s * (starts[-1] - starts[0]):
				return o.x
		return order[-1].x
	var top: float = share.call(0.96)
	var bottom: float = minf(share.call(0.06), top - 0.36)
	var usual := middle_step(beats, beats.size())
	var target := PackedFloat64Array()
	var full := PackedFloat64Array()
	for k in level.size():
		full.append(clampf((level[k] - bottom) / (top - bottom), 0.0, 1.0))
		var here := lerpf(low, FASTEST, clampf(0.72 * full[k] + 0.28 * clampf((level[k] - 0.22) / 0.60, 0.0, 1.0), 0.0, 1.0))
		var its := beats.slice(last_at(beats, starts[k]), last_at(beats, starts[k + 1]) + 1)       # A quicker beat is a quicker ride.
		here += clampf(0.9 * log(usual / middle_step(its, its.size())) / log(2.0), -0.55, 0.25) if its.size() > 3 else 0.0
		target.append(clampf(here, low, FASTEST))
	if target[0] > 1.45 or level.size() < 2:          # Every song keeps something back for the moment it first kicks in.
		var kick := -1.0
		var most := -INF
		for i in range(1, many):
			var t: float = parts[i].from
			if t > 6.0 and t < minf(clampf(0.33 * length, 45.0, 75.0), length * 0.5) and parts[i].power - parts[i - 1].power > most:
				most = parts[i].power - parts[i - 1].power
				kick = t
		if kick > 0:
			var was := target.duplicate()
			var at_ := last_at(starts, kick)
			if starts[at_] < kick - 0.01:
				starts.insert(at_ + 1, kick)
				for list: PackedFloat64Array in [target, full, level, was]:
					list.insert(at_ + 1, list[at_])
			for k in target.size():
				if starts[k] < kick - 0.01:
					target[k] = maxf(0.0, was[k] - 0.55)
					full[k] = 0.0
	var now := target[0]
	var peak := now
	var out: Array[Vector2] = [Vector2(0, now)]
	for k in range(1, target.size()):
		var j := k
		while j + 1 < target.size() and target[j + 1] >= target[k] - 0.36:
			j += 1
		var lasts := starts[j + 1] - starts[k] if j + 1 < target.size() else INF
		var m := k
		while m + 1 < target.size() and target[m + 1] < now - 0.30:
			m += 1
		if target[k] > now + 0.10 and lasts >= 34.0:
			now = maxf(target[k], peak if full[k] > 0.80 else target[k])
			peak = maxf(peak, now)
			out.append(Vector2(starts[k], now))
		elif target[k] < now - 0.36 and starts[m + 1] - starts[k] >= 16.0 and level[k] < 0.70:
			var weight := 0.0
			var sum := 0.0
			for i in range(k, m + 1):
				weight += starts[i + 1] - starts[i]
				sum += (starts[i + 1] - starts[i]) * target[i]
			now = maxf(target[k], sum / weight)
			out.append(Vector2(starts[k], now))
	return keep_a_gear(out)


## Where a song is flat out early and never falls, one more gear is kept back for its great turn, the solo most often.
func keep_a_gear(speeds: Array[Vector2]) -> Array[Vector2]:
	var turn := -1.0
	var most := -INF
	for i in range(1, parts.size()):
		var p := parts[i]
		var here: float = 1.5 * (p.power - parts[i - 1].power) + (0.0 if p.voice else 0.6) + 0.3 * p.power
		if p.from > 0.28 * length and p.from < 0.66 * length and here > most:
			most = here
			turn = p.from
	var fast := speeds.filter(func(s): return s.y > FASTEST - 0.30)
	if turn < 0 or fast.is_empty() or fast[0].x >= 0.40 * length or turn <= fast[0].x + 20.0:
		return speeds
	for s in speeds:
		if s.x > fast[0].x and s.x < turn + 30.0 and s.y < FASTEST - 0.5 or s.x > maxf(turn - 45.0, 0.01) and s.y > FASTEST - 0.3:
			return speeds
	var out: Array[Vector2] = []
	for s in speeds:
		out.append(Vector2(s.x, minf(s.y, FASTEST - 0.36)) if s.x < turn else s)
	out.append(Vector2(turn, FASTEST))
	out.sort()
	return out


func speed_at(t: float) -> float:
	return pow(2.0, pace.at(clampf(t, 0.0, length)))


# ---------------------------------------------------------------- the way

func lay_way() -> void:
	spin = by(degrees, 3.5)
	var rows := ceili(length * RATE) + 1
	way.resize(rows)
	lanes.resize(rows)
	var far := 0.0
	var lane := 69.5
	for i in rows:
		way[i] = far
		lanes[i] = lane
		far += speed_at((i + 0.5) / RATE) * FIRST / RATE
		lane += turning((i + 0.5) / RATE) / RATE


## How fast a section takes us round the tube, in degrees a second.
func degrees(p: Dictionary) -> float:
	for s in city.get("spin", []):
		if p.from >= float(s[0]) and p.from < float(s[1]):
			return float(s[2])
	return float(city.turn) * (3.0 + 2.0 * (p.kind % 3) if p.power < 0.40 else 13.0 if p.voice and p.power > 0.70 and p.kind % 2 else 10.0 if not p.voice and p.power > 0.66 else 4.0 + p.kind * 7 % 5)


## Lanes a second.
func turning(t: float) -> float:
	return spin.at(t) * Held.ease_in((t - 0.5) / 4.5) / 3.6


static func between(rows: PackedFloat64Array, at_: float) -> float:
	var i := clampi(int(at_), 0, rows.size() - 2)
	return lerpf(rows[i], rows[i + 1], at_ - i)


## How far we have come. After the end we would go on as we are.
func place(t: float) -> float:
	var end := (way.size() - 1) / float(RATE)
	return between(way, t * RATE) if t <= end else way[-1] + (t - end) * speed_at(length) * FIRST


func lane_at(t: float) -> float:
	return between(lanes, clampf(t, 0.0, length) * RATE)


## Which of the ten parts of the tube we ride.
func mine(t: float) -> int:
	return posmod(floori((lane_at(t) - 4.5) / 10.0), 10)


## A chamber for each measure. A very long one is halved, short ones go in pairs, so that each is 2.4 to 7.4 km long.
func lay_chambers() -> void:
	var i := 0
	while i < measures.size() - 1:
		var from := measures[i]
		var to := measures[i + 1]
		var long := place(to) - place(from)
		var half := nearest(eighths, (from + to) / 2.0)
		if long > 7400.0 and half > from + 0.5 and half < to - 0.5:
			chambers.append({from = from, to = half, whole = true})
			chambers.append({from = half, to = to, whole = false})
			i += 1
		elif long < 2400.0 and i + 2 < measures.size() and place(measures[i + 2]) - place(from) < 7400.0:
			chambers.append({from = from, to = measures[i + 2], whole = true})
			i += 2
		else:
			chambers.append({from = from, to = to, whole = true})
			i += 1
	for c in chambers:
		hoops.append(c.from)
		var half := nearest(eighths, (c.from + c.to) / 2.0)
		if half > c.from + 0.02:
			hoops.append(half)
		if c.from > 0.05:
			trusses.append(Vector2(c.from, float(c.whole)))
			trusses_at.append(place(c.from) + 12.0)


## Where something played now lies in the next chamber: at the same place in its bar.
func inside(t: float) -> Vector2:
	var low := 0
	var high := chambers.size() - 1
	while low < high:                            # The last chamber that has begun.
		var mid := (low + high + 1) / 2
		if chambers[mid].from <= t + 0.03:
			low = mid
		else:
			high = mid - 1
	low = mini(low, chambers.size() - 2)
	var c := chambers[low]
	var next := chambers[low + 1]
	var u := 0.03 + 0.94 * clampf((t - c.from) / (c.to - c.from), 0.0, 1.0)
	return Vector2(lerpf(place(next.from), place(next.to), u) - place(t), low)


# ---------------------------------------------------------------- what is heard

## How strong three parts of the sound are, each against the rest of the song. It rises at once and falls slowly.
func hear_levels() -> void:
	body = follow(4, 24, 4, 0.15, 1.6)            # 200 to 1,500 Hz
	sheen = follow(36, 79, 1, 0.15, 1.4)          # 2,500 to 9,000 Hz
	bass = follow(0, 4, 7, 0.05, 1.0)             # Under 200 Hz


## From the bars, which are the cube root of the strength at each pitch. Without them, from the parts of the sound.
func follow(from: int, to: int, lane: int, rise: float, fall: float) -> PackedFloat32Array:
	var loud := PackedFloat32Array()
	var many := SongMap.BARS
	if map.bars.size() >= many:
		for row in map.bars.size() / many:
			var sum := 1e-9
			for k in range(from, to):
				var v := map.bars[row * many + k] / 255.0
				sum += v * v * v * v * v * v
			loud.append(10.0 * log(sum) / log(10.0))
	else:
		for row in range(0, map.sound.size() / SongMap.LANES, 2):
			var sum := 0
			for k in 2:
				sum += map.sound[row * SongMap.LANES + clampi(lane + k - 1, 0, 7)] + map.sound[row * SongMap.LANES + 15 - clampi(lane + k - 1, 0, 7)]
			loud.append(sum / 1020.0 * 24.0)
	var order := loud.duplicate()
	order.sort()
	var top := order[int(order.size() * 0.90)]
	var low := maxf(order[int(order.size() * 0.14)], top - 24.0)
	var out := PackedFloat32Array()
	var up := 1.0 - exp(-1.0 / SongMap.BAR_RATE / rise)
	var down := 1.0 - exp(-1.0 / SongMap.BAR_RATE / fall)
	var now := clampf((loud[0] - low) / (top - low + 1e-6), 0.0, 1.0)
	for v in loud:
		var to_ := clampf((v - low) / (top - low + 1e-6), 0.0, 1.0)
		now += (to_ - now) * (up if to_ > now else down)
		out.append(now)
	return out


static func heard(rows: PackedFloat32Array, t: float) -> float:
	var at_ := clampf(t * SongMap.BAR_RATE, 0.0, rows.size() - 1.001)
	return lerpf(rows[int(at_)], rows[mini(int(at_) + 1, rows.size() - 1)], fposmod(at_, 1.0))


## How much of the light stays: less where too much of the picture would flash.
func calm(t: float) -> float:
	var out := 1.0
	for c in city.get("calm", []):
		out *= 1.0 - (1.0 - float(c[2])) * Held.ease_in((t - float(c[0]) + 0.6) / 0.6) * (1.0 - Held.ease_in((t - float(c[1])) / 0.6))
	return out


func big_moments() -> void:
	for b in map.big:
		hits.append(Vector2(clampf(b.time, 0.05, length), b.strength))
	if hits.is_empty():                       # Then each new section is one.
		for i in parts.size():
			var rises: float = parts[i].power - (parts[i - 1].power if i else 0.0)
			hits.append(Vector2(maxf(parts[i].from, 0.05), clampf(0.45 + 0.40 * parts[i].power + 0.7 * maxf(0.0, rises), 0.4, 1.0)))
	floods = PackedInt32Array(city.get("floods", []))
	var dice := RandomNumberGenerator.new()
	dice.seed = int(length * 100)
	while floods.size() < hits.size():
		var k := dice.randi_range(0, 9)
		if floods.is_empty() or k != floods[-1]:
			floods.append(k)
	for h in hits:
		sweeps.append(Vector4(h.x, 3.0, 0.62 * h.y + 0.2, 17.0))
	for i in range(1, measures.size(), 3):
		if measures[i] < length and part(measures[i]).power < CALM and hits.all(func(h): return absf(h.x - measures[i]) > 3.5):
			sweeps.append(Vector4(measures[i], 4.4, 0.75, 22.0))
	sweeps.sort()


func lay_notes() -> void:
	var notes: Array[Dictionary] = []
	for n in map.notes:
		if n.time > 0.05 and n.time < length - 0.4 and n.instrument != "bass":
			notes.append({time = n.time, tone = n.tone, strength = n.strength, band = n.instrument in ["guitar", "lead"]})
	var early := 0
	var late := 0
	for j in notes.size():
		var n := notes[j]
		var in_ := inside(n.time)
		var p := part(n.time)
		while notes[early].time <= n.time - 7.0:
			early += 1
		while late < notes.size() and notes[late].time < n.time + 7.0:
			late += 1
		var under := 0.0
		for k in range(early, late):
			under += 1.0 if notes[k].tone < n.tone else 0.5 if notes[k].tone == n.tone else 0.0
		var gap := 1.0
		if j > 0:
			gap = minf(gap, n.time - notes[j - 1].time)
		if j + 1 < notes.size():
			gap = minf(gap, notes[j + 1].time - n.time)
		var up := 9.5 + 36.0 * under / (late - early)        # High notes high up the wall.
		var both: bool = n.band and n.strength > 0.62 and p.power > 0.45
		var side := 1.0 if (int(in_.y) + int(not n.band)) % 2 else -1.0
		plates.append(PackedFloat64Array([place(n.time) + in_.x, in_.x, lane_at(n.time), up if both else side * up, float(both),
				clampf(0.40 * gap * speed_at(n.time) * FIRST, 85.0, 300.0), n.strength * (1.0 if p.power < CALM else 0.88) * (0.55 + 0.45 * calm(n.time)), posmod(int(n.tone * 7), 10)]))
	# The wall itself glows where the strongest notes land, and the band's hardest chords move the tube.
	var last := -9.0
	var last_soft := -9.0
	var swing := false
	for n in notes:
		if not n.band:
			continue
		var p := part(n.time)
		var v: float = (n.strength - 0.35) / 0.9
		var g := minf(v, 0.6) / 0.6
		var q := calm(n.time)
		if n.time - last < 0.21 or v < 0.12 or p.power < 0.40:
			continue
		last = n.time
		var in_ := inside(n.time)
		var far := in_.x
		var opens := minf(absf(chambers[int(in_.y)].from - n.time), absf(chambers[int(in_.y) + 1].from - n.time)) < 0.09
		if opens and v > 0.3:
			light(n.time, -(80 + 70 * g), -1, (0.16 + 0.12 * g) * q, 45 + 40 * g, 0.6 + 0.6 * g, 1.7, far)
			continue
		var up := clampi(1 + floori((n.tone - 42) / 5.0), 1, 5)
		if v > 0.52:
			swing = not swing
			light(n.time, -(80 + 65 * g), -3 if swing else -2, (0.34 + 0.34 * g) * q, 45 + 40 * g, 0.5 + 0.6 * g, 2.6, far)
		elif not p.voice:
			swing = not swing
			light(n.time, 110 + 130 * g, posmod(mine(n.time) + (up if swing else -up), 10), (0.62 + 0.5 * g) * q, 45 + 40 * g, 0.35 + 0.7 * g, 2.4, far)
		else:
			light(n.time, 80 + 110 * g, 10 * clampi(int(2 + floorf((n.tone - 40) / 4.0)), 2, 6) + mine(n.time), (0.34 + 0.42 * g) * q, 30 + 35 * g, 0.25 + 0.5 * g, 3.0, far)
	for n in notes:
		if not n.band and part(n.time).power < CALM and n.time - last_soft > 0.16:
			last_soft = n.time
			swing = not swing
			var up := clampi(floori((n.tone - 40) / 9.0), 1, 5)
			light(n.time, 0.0, posmod(mine(n.time) + (up if swing else -up), 10), 0.50 + 0.45 * n.strength, 0.0, 0.08 * n.strength, 1.5, inside(n.time).x)
	for h in hits:
		light(h.x, -(75 + 75 * h.y), -1, (0.16 + 0.16 * h.y) * calm(h.x), 50 + 45 * h.y, 0.6 + 0.8 * h.y, 1.4, clampf(inside(h.x).x, 3000.0, 6000.0))
	lit.sort_custom(func(a, b): return a.time < b.time)
	var turn := 0
	for n in lit:
		lit_times.append(n.time)
		n.slot = 7 if n.which == -1 else turn % 7
		turn += int(n.which != -1)


## which: 0 to 9 one part of the tube, -1 all, -2 the even ones, -3 the odd ones, 20 to 69 a pair of them on both sides of ours.
func light(time: float, push: float, which: float, strength: float, crunch: float, kick: float, fades: float, far: float) -> void:
	lit.append({time = time, push = push, which = which, light = strength, crunch = crunch, kick = kick, fades = fades, far = far})


## Kick: a bar across the road. Snare: a riveted hoop. Crash: a white ring. What is played off the beat is a plate, each a step
## further round the tube, so that a roll is a spiral.
func lay_drums() -> void:
	drums = {kick = [], snare = [], fill = [], crash = []}
	var step := 0
	var last := -9.0
	for d in map.drums:
		var kind: String = d.kind if d.kind in drums else "fill" if d.kind in ["tom", "snare roll"] else ""
		if kind == "" or d.time < 0.0 or d.time > length:
			continue
		if kind == "fill":
			step = (3 if (mine(d.time) + 3) % 2 else 4) if d.time - last > 0.6 or step >= 9 else step + 1
			last = d.time
		drums[kind].append([d.time, 1.25 * d.strength * calm(d.time) * (1.05 - 0.25 * part(d.time).power), step])


# ---------------------------------------------------------------- what each section holds

func hold() -> void:
	held.arc = by(func(p): return 0.90 + 0.32 * p.power)
	held.floor = by(func(p): return 0.29 - 0.25 * p.power)
	held.outer = by(func(p): return 0.98 - 0.30 * p.power + 0.10 * ((p.kind * 3 + 3) % 5) / 4.0)
	held.strip = by(func(p): return 0.45 + 0.80 * p.power)
	held.power = by(func(p): return p.power)
	held.air = by(func(p): return 0.76 - 0.20 * p.power)
	held.alone = by(func(p): return 0.26 if p.power < 0.36 else 0.16 * float(p.voice) * (1.0 - p.power))
	held.opening = by(func(p): return 0.95 if p.power < 0.40 else [0.42, 0.90, 0.60, 0.80, 0.50][p.kind % 5])
	held.runner = by(func(p): return 1.05 * pow(p.power, 1.3))
	held.grow = by(func(p): return 0.10 * p.power * p.power)
	held.heat = by(func(p): return 0.06 + 0.66 * pow(p.power, 1.6))
	# Low and fast, high in the open, or afloat in the middle where the song mellows.
	var high := func(p: Dictionary) -> float:
		if p.power < 0.34:
			return 620.0 + 45.0 * (p.kind % 5)
		if p.power < 0.46:
			return 300.0 + 60.0 * (p.kind % 4)
		return [46.0, 120.0, 70.0, 310.0, 170.0, 56.0, 430.0][p.kind % 7] / float(city.low)
	height = Held.new(high.call(parts[0]))
	var last := -INF
	for i in range(1, parts.size()):
		var a: float = high.call(parts[i - 1])
		var b: float = high.call(parts[i])
		var takes := clampf(absf(b - a) / 90.0, 2.6, 8.0)
		last = maxf(last, parts[i].from - (takes * 0.85 if parts[i].power > parts[i - 1].power + 0.10 else 0.4))
		height.to(last, takes, b)


# ---------------------------------------------------------------- the table of what lies along the tube

## The place of the first cell.
func table_start() -> float:
	return -LEAD


## For each cell of the tube what is nearest to its middle. Rows 0 to 2 are the drums, 3 and 4 the marks of the time, 5 to 12 the
## notes in four layers, 13 how wide the tube opens. city.gdshaderinc reads it.
func write_table() -> Image:
	var cells := ceili((place(length) + SEEN + LEAD) / CELL)
	var folds := ceili(cells / float(ACROSS))
	var rows: Array[PackedFloat32Array] = []
	for r in ROWS:
		var row := PackedFloat32Array()
		row.resize(folds * ACROSS * 4)
		rows.append(row)
	for i in range(0, rows[0].size()):
		rows[0][i] = 1e5
	var k := 0
	for kind: Array in [["kick", 900.0, 1300.0, 1900.0], ["snare", 1300.0, 1900.0, 2800.0], ["fill", 2900.0, 2600.0, 3400.0], ["crash", 1700.0, 2400.0, 3300.0]]:
		var list := []
		for d: Array in drums[kind[0]]:
			var quick: float = pace.at(d[0]) / 2.0            # The faster we go, the further ahead it is seen being struck.
			var reach := lerpf(kind[2], kind[1], clampf(-quick / 0.78, 0, 1)) if quick < 0 else lerpf(kind[2], kind[3], clampf(quick, 0, 1))
			list.append([place(d[0]) + reach + LEAD, d[1], fposmod((floorf((lane_at(d[0]) - 4.5) / 10.0) + d[2]) * 10.0 + 9.5, 100.0), clampf(pow(2.0, 2.0 * quick) * 70.0, 150.0, 190.0), reach])
		list.sort_custom(func(a, b): return a[0] < b[0])
		each_nearest(list.map(func(e): return e[0]), cells, func(cell: int, n: int, off: float) -> void:
			rows[0][cell * 4 + k] = clampf(off, -1e5, 1e5)
			rows[1][cell * 4 + k] = list[n][1]
			if k == 2:
				rows[2][cell * 4] = list[n][2]
				rows[2][cell * 4 + 1] = list[n][3]
				rows[2][cell * 4 + 2] = list[n][4])
		k += 1
	k = 0
	for times: Array in [Array(beats), Array(hoops), Array(eighths), trusses.map(func(t): return t.x)]:
		var places := times.map(func(t): return place(t) + 12.0 + LEAD)
		each_nearest(places, cells, func(cell: int, n: int, off: float) -> void:
			rows[3][cell * 4 + k] = clampf(off, -1e5, 1e5)
			if k == 2:
				rows[4][cell * 4] = n % 2048
			elif k == 1:
				var next := clampi(n + int(off < 0.0), 1, places.size() - 1)
				rows[4][cell * 4 + 1] = clampf((places[next] - places[next - 1]) / 2.0, 60.0, 4000.0))
		k += 1
	for layer in 4:
		var list: Array[PackedFloat64Array] = []
		for i in range(layer, plates.size(), 4):
			list.append(plates[i])
		list.sort_custom(func(a, b): return a[0] < b[0])
		each_nearest(list.map(func(p): return p[0] + LEAD), cells, func(cell: int, n: int, off: float) -> void:
			var p := list[n]
			var at_ := cell * 4
			if absf(off) > p[5] + 380.0:
				return
			rows[5 + 2 * layer][at_] = off
			rows[5 + 2 * layer][at_ + 1] = p[5]
			rows[5 + 2 * layer][at_ + 2] = fposmod(p[2], 100.0)
			rows[5 + 2 * layer][at_ + 3] = p[1]
			rows[6 + 2 * layer][at_] = p[6]
			rows[6 + 2 * layer][at_ + 1] = p[7]
			rows[6 + 2 * layer][at_ + 2] = p[3]
			rows[6 + 2 * layer][at_ + 3] = p[4])
	var mouth := place(maxf(0.8, hits[0].x + 0.6)) + LEAD         # The tube begins plain.
	for i in chambers.size():
		var c := chambers[i]
		var from := place(c.from) + 190.0 + LEAD
		var to := place(c.to) + 12.0 + LEAD
		var p := part(minf(c.from, length - 1.0))
		var deep: float = clampf(0.24 * (place(c.to) - place(c.from)) / 1000.0, 0.55, 1.25) * float(city.depth) * (1.12 - 0.25 * p.power) * (1.22 if i % 4 == 0 else 1.0) * (1.0 if c.whole else 0.82)
		for cell in range(maxi(0, int(from / CELL)), mini(cells, ceili(to / CELL))):
			var u := clampf((cell * CELL - from) / (to - from), 0.0, 1.0)
			rows[13][cell * 4] = maxf(rows[13][cell * 4], minf(deep, 1.55) * pow(4.0 * u * (1.0 - u), 0.72) * Held.ease_in((cell * CELL - mouth) / 2600.0))
	var bytes := PackedByteArray()
	for fold in folds:
		for row in rows:
			bytes.append_array(row.slice(fold * ACROSS * 4, (fold + 1) * ACROSS * 4).to_byte_array())
	return Image.create_from_data(ACROSS, folds * ROWS, false, Image.FORMAT_RGBAF, bytes)


## Calls back for each cell with the entry nearest to its middle and how far on that is.
static func each_nearest(places: Array, cells: int, then: Callable) -> void:
	if places.is_empty():
		return
	var n := 0
	for cell in cells:
		var middle := (cell + 0.5) * CELL
		while n + 1 < places.size() and absf(places[n + 1] - middle) <= absf(places[n] - middle):
			n += 1
		then.call(cell, n, places[n] - middle)


# ---------------------------------------------------------------- any moment

## The strongest of the lit notes at a moment, each fading from when it was played.
func struck(t: float, what: String, fades: float, comes := 0.0) -> float:
	var most := 0.0
	var i := last_at(lit_times, t)
	while i >= 0 and lit_times and lit_times[i] > t - 9.0 * fades:
		var since := t - lit_times[i]
		if since >= 0.0:
			most = maxf(most, lit[i][what] * exp(-since / fades) * (1.0 - exp(-since / comes) if comes else 1.0))
		i -= 1
	return most


func wall_power(t: float) -> float:
	return maxf((0.14 + 0.34 * heard(body, t)) * held.arc.at(t), held.floor.at(t)) + struck_wide(t)


## Each big moment lifts the light a little.
func struck_wide(t: float) -> float:
	var sum := 0.0
	for h in hits:
		if t >= h.x - 0.02 and t < h.x + 9.0:
			sum += 0.10 * h.y * calm(h.x) * exp(-maxf(t - h.x, 0.0))
	return sum


func at(t: float) -> Dictionary:
	var ease_in := Held.ease_in
	var quick: float = pace.at(t)
	var speed := pow(2.0, quick)
	var power: float = held.power.at(t)
	var middle := heard(body, t)
	var kick := struck_wide(t)
	var ground: float = held.floor.at(t)
	var arc: float = held.arc.at(t)
	var thump := struck(t, "kick", 0.26)
	var wall := maxf((0.14 + 0.34 * middle) * arc, ground) + kick
	var far := place(t)
	var out := {
		far = far, lane = lane_at(t), speed = speed, rate = quick / 2.0,
		turn = turning(t) * TAU / 100.0 * 800.0 / (speed * FIRST),
		height = clampf(height.at(t), 24.0, 1200.0) + 6.0 * struck(t, "kick", 0.16, 0.03),
		lens = (1.0 - 0.13 * quick / 2.0) * (1.0 - 0.045 * struck(t, "kick", 0.20, 0.02)),
		phase = beat_at(t) + 400.0,
		fade = ease_in.call((t + 0.2) / 0.8) * (1.0 - ease_in.call((t - length + 4.2) / 3.95)),
		look = look.at(t), tint = Vector3(tint[0].at(t), tint[1].at(t), tint[2].at(t)),
		amb = 1.12 - 0.11 * power, lamp = 0.50 + 0.50 * power, ring = 0.62 + 0.42 * power, strip = (0.30 + 0.75 * heard(bass, t)) * held.strip.at(t),
		air = held.air.at(t), alone = held.alone.at(t), border = 0.5 + 0.6 * power, opening = held.opening.at(t),
		runner = (0.25 + 0.75 * middle) * held.runner.at(t),
		wall = wall, before = wall, front = 0.0, glow = 0.0,
		road = 0.82 * (maxf((0.10 + 0.20 * middle + 0.28 * heard(bass, t)) * arc, 1.1 * ground) + 0.8 * kick) + 0.08 * thump,
		outer = held.outer.at(t) * (0.72 + 0.45 * heard(sheen, t)) + 0.10 * thump,
		grow = held.grow.at(t), crunch = struck(t, "crunch", 0.28), heat = held.heat.at(t) * (0.25 + 0.95 * minf(1.1, struck(t, "kick", 0.42) * 0.9)),
		hit = 0.0, flood = 0.0, flood_tone = 0,
		shots = PackedVector4Array(), sweeps = PackedVector4Array([Vector4(0, 0, 13, 0), Vector4(0, 0, 13, 0)]), notes = PackedVector4Array()}
	for k in 4:
		out.shots.append(Vector4(FAR, 0, 100, 0))
	for k in 8:
		out.notes.append(Vector4(FAR, 0, 0, 0))
	for i in hits.size():
		var h := hits[i]
		if t < h.x - 1.2:
			break
		var since := t - h.x
		var its := speed_at(h.x)
		if since >= -1.15 and since < 1.6:             # A ring of light comes up the tube and is with us on the moment itself.
			var early := maxf(-since, 0.0)
			var at_ := maxf((2100.0 + 5200.0 * early + 3800.0 * early * early) * pow(its, 0.6) - maxf(far - place(h.x), 0.0), 1.0)
			var bright: float = ease_in.call((1.15 - early) / 0.75) * (0.40 + 0.60 * exp(-early * 3.0)) if since < 0 else exp(-since * 2.4) * (1.0 - ease_in.call((since - 1.0) / 0.6))
			out.shots[i % 4] = Vector4(at_, h.y * calm(h.x) * bright, 80.0 + 0.055 * at_, 0.0)
		if since >= 0.0:
			out.hit = maxf(out.hit, h.y * exp(-since / 0.22))
		if h.y >= 0.6 and since >= -0.02 and since < 2.6:      # The light runs towards us and leaves the tube brighter behind it.
			var a := since + 0.03
			out.front = 3600.0 * pow(maxf(0.0, 1.0 - a / (0.55 / sqrt(its))), 1.3)
			out.before = wall_power(maxf(0.0, h.x - 0.07))
			out.glow = 0.30 * h.y * calm(h.x) * exp(-a * 1.4) * (1.0 - ease_in.call((a - 1.8) / 0.8))
		var next := hits[i + 1].x if i + 1 < hits.size() else length + 3.0
		if since >= -0.012 and t < next - 0.012:       # Each brings a color of its own, that stays a while.
			out.flood = flooded(i, t, next)
			out.flood_tone = floods[i]
	for i in sweeps.size():
		var s := sweeps[i]
		if t >= s.x and t < s.x + s.y:
			var f := (t - s.x) / s.y
			out.sweeps[i % 2] = Vector4(14.0 + 92.0 * (1.0 - pow(1.0 - f, 1.35)), 0.8 * s.z * calm(s.x) * ease_in.call(f / 0.22) * (1.0 - ease_in.call((f - 0.60) / 0.40)), s.w, 1.0)
	var i := maxi(0, lit_times.bsearch(t - LONGEST))
	while i < lit.size() and lit[i].time <= t + 0.012:
		var n := lit[i]
		var since := maxf(t - n.time, 0.0)
		var centre := maxf(clampf(n.far, 2000.0, 7500.0) - (far - place(n.time)), 150.0)
		var ends: float = 1.0 - ease_in.call((since - LONGEST + 0.6) / 0.6)
		out.notes[n.slot] = Vector4(centre, n.push * exp(-since * 1.1) * (1.0 - exp(-(since + 0.004) / 0.022)) * minf(centre / 1500.0, 1.0) * ends, n.which, n.light * exp(-since * n.fades) * ends)
		i += 1
	return out


func flooded(i: int, t: float, next: float, first := true) -> float:
	var h := hits[i]
	var since := maxf(t - h.x, 0.0)
	var was := flooded(i - 1, h.x - 0.029, h.x, false) if first and i > 0 and since < 0.03 else 0.0
	var full := (0.33 + 0.27 * h.y) * (0.6 + 0.4 * calm(h.x)) * (0.30 + 0.70 * exp(-since / 1.5))
	return lerpf(was, full, Held.ease_in((since + 0.012) / 0.03)) * clampf((next - t) / 0.15, 0.0, 1.0)


func beat_at(t: float) -> float:
	var i := clampi(beats.bsearch(t, false) - 1, 0, beats.size() - 2)
	return i + (t - beats[i]) / (beats[i + 1] - beats[i])
