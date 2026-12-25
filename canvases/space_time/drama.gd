extends RefCounted
## The ups and downs of a song, from how it sounds: stretches of one level each, and the moments where it kicks in or falls away.
##
## A level is held until the music truly changes, as the ear has it. 0 is the calmest the song gets, 1 the fullest.
## It is measured half against the whole song and half against the minutes around, so that a long mix keeps its contrasts.

const SHORTEST := 5.0        # Seconds that a change must last to be one.
const PENALTY := 0.16        # What a new stretch must be worth.

var stretches: Array[Dictionary] = []      # from, to, level
var turns: Array[Dictionary] = []          # time, change: more than 0 where it kicks in, less where it falls away
var silences: Array[Vector2] = []          # Where there is nothing: from, to. Then nothing happens in the picture either.
var tunes: Array[bool] = []            # Whether something soft is played in each of them.
var begins := 0.0                          # When the music starts, if it does not at once.
var beats := PackedFloat64Array()          # The measures, and times between them where a song has none.
var _levels := PackedFloat32Array()        # Ten a second.


func _init(map: SongMap) -> void:
	var at := 0.0
	for m in Array(map.measures) + [map.length]:
		while m - at > 4.2:
			at += minf(2.4, (m - at) / 2)
			beats.append(at)
		if m < map.length:
			beats.append(m)
		at = m
	var bins := beats.duplicate()
	if bins.is_empty() or bins[0] > 0.5:
		bins.insert(0, 0.0)
	bins.append(map.length)
	split(measure(map, bins), bins)
	find_silences(map)
	smooth(map.length)


## How full each measure sounds, as its place among the others.
func measure(map: SongMap, bins: PackedFloat64Array) -> PackedFloat64Array:
	const L := SongMap.LANES
	var full := PackedFloat64Array()
	var rows := map.sound.size() / L
	for k in bins.size() - 1:
		var sum := 0.0
		var hits := 0.0
		var many := 0
		var last := 0.0
		for row in range(int(bins[k] * SongMap.RATE), mini(rows, int(bins[k + 1] * SongMap.RATE)), 3):
			var here := 0
			for lane in range(0, L, 1):
				here += map.sound[row * L + lane]
			var loud := here / 255.0 / L
			sum += loud
			hits += maxf(0.0, loud - last)
			last = loud
			many += 1
		full.append((sum + hits * 0.9) / maxi(1, many))
	var order := full.duplicate()
	order.sort()
	var out := PackedFloat64Array()
	for k in full.size():
		var under := 0
		var near := 0
		for j in range(k, -1, -1):
			if bins[k] - bins[j] > 75:
				break
			near += 1
			under += int(full[j] < full[k])
		for j in range(k + 1, full.size()):
			if bins[j] - bins[k] > 75:
				break
			near += 1
			under += int(full[j] < full[k])
		out.append(0.5 * order.bsearch(full[k]) / maxi(1, full.size() - 1) + 0.5 * under / maxi(1, near - 1))
	return out


## Into stretches of one level, so that what is left over in each and the number of them are least together.
func split(full: PackedFloat64Array, bins: PackedFloat64Array) -> void:
	var many := full.size()
	var sums := PackedFloat64Array([0.0])
	var squares := PackedFloat64Array([0.0])
	for v in full:
		sums.append(sums[-1] + v)
		squares.append(squares[-1] + v * v)
	var best := PackedFloat64Array([0.0])
	var from := PackedInt32Array([0])
	for k in range(1, many + 1):
		var least := INF
		var start := 0
		for j in range(k - 1, -1, -1):
			var long := bins[k] - bins[j]
			if long > 90 and least < INF:
				break
			if long < SHORTEST and j > 0:
				continue
			var n := k - j
			var cost := best[j] + squares[k] - squares[j] - pow(sums[k] - sums[j], 2) / n + PENALTY
			if cost < least:
				least = cost
				start = j
		best.append(least)
		from.append(start)
	var at := many
	while at > 0:
		var j := from[at]
		stretches.push_front({from = bins[j], to = bins[at], level = clampf(remap((sums[at] - sums[j]) / (at - j), 0.12, 0.80, 0, 1), 0, 1)})
		at = j
	for k in range(1, stretches.size()):
		turns.append({time = stretches[k].from, change = stretches[k].level - stretches[k - 1].level})


## Where less than a third of what is usual sounds for some seconds. Before the music starts, noises do not count.
func find_silences(map: SongMap) -> void:
	const L := SongMap.LANES
	const EACH := 6                # Ten a second.
	var loud := PackedFloat32Array()
	for row in range(0, map.sound.size() / L, EACH):
		var here := 0
		for lane in L:
			here += map.sound[row * L + lane]
		loud.append(here)
	if loud.size() < 80:
		return
	var smoothed := PackedFloat32Array()
	var sum := 0.0
	for k in loud.size() + 5:
		sum += loud[k] if k < loud.size() else 0.0
		if k > 10:
			sum -= loud[k - 11]
		if k >= 5:
			smoothed.append(sum / 11)
	var order := smoothed.duplicate()
	order.sort()
	var usual: float = order[order.size() / 2]
	var played := []               # Instruments, not the noises of a room.
	for x in map.drums + map.notes:
		if x.time < 90:
			played.append(x.time)
	played.sort()
	for k in played.size() - 4:
		if played[k + 4] - played[k] < 3.0:
			begins = played[k]
			break
	if begins < 6.0:
		begins = 0.0
	else:
		silences.append(Vector2(-60, begins))
	var from := -1
	for k in range(int(begins * 10) + 10, smoothed.size() + 1):
		var nothing: bool = k < smoothed.size() and smoothed[k] < 0.34 * usual
		if nothing and from < 0:
			from = k
		elif not nothing and from >= 0:
			if silences and from / 10.0 - silences[-1].y < 2.5:
				silences[-1].y = k / 10.0
			else:
				silences.append(Vector2(from, k) / 10.0)
			from = -1
	silences = silences.filter(func(s): return s.y - s.x > 2.6)
	for s in silences:             # Soft, but something is played all along: then it is not dark.
		var notes := map.notes.filter(func(x): return x.time > s.x and x.time < s.y).size()
		tunes.append(s.x > 0 and notes > 1.5 * (s.y - s.x))


## 1 where there is nothing. It comes slowly, and is over at once when the music is back.
func still(t: float) -> float:
	for s in silences:
		if t > s.x - 0.5 and t < s.y + 0.3:
			return smoothstep(s.x - 0.5, s.x + 1.2, t) * (1 - smoothstep(s.y - 0.1, s.y + 0.3, t))
	return 0.0


## The same for what is lit: where something soft is played, it is dimmed and not out.
func dark(t: float) -> float:
	for k in silences.size():
		if tunes[k] and t > silences[k].x - 0.5 and t < silences[k].y + 0.3:
			return 0.12 * still(t)
	return still(t)


## It steps up at once, on the beat, and falls more slowly.
func smooth(length: float) -> void:
	var k := 0
	var level: float = stretches[0].level
	for n in int((length + 30) * 10) + 1:
		var t := n / 10.0
		while k < stretches.size() - 1 and t >= stretches[k].to:
			k += 1
		var to: float = stretches[k].level
		level = lerpf(level, to, 0.30 if to > level else 0.09)
		_levels.append(level)


func at(t: float) -> float:
	var x := clampf(t * 10, 0, _levels.size() - 1.001)
	return lerpf(_levels[int(x)], _levels[int(x) + 1], x - int(x))


## The strongest change within a moment of a time.
func change(t: float) -> float:
	for x in turns:
		if absf(x.time - t) < 0.4:
			return x.change
	return 0.0
