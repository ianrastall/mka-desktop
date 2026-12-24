class_name SongMap
extends RefCounted
## What is in a song, read from the draft map layout. A canvas asks; it never changes the map.

var length := 0.0
var measures := PackedFloat64Array()
var sections: Array[Dictionary] = []   # start, end, level (0 quietest part of this song, 1 loudest), voice, alike
var drums: Array[Dictionary] = []      # time, kind, strength
var notes: Array[Dictionary] = []      # time, length, pitch (0 lowest for its instrument, 1 highest), strength, instrument
var voice: Array[Vector2] = []
var big: Array[Dictionary] = []        # time, strength
var route: Array[Dictionary] = []      # at, and what is there: see ride.gd. Empty when the canvas may choose.
var error := ""


static func read(path: String) -> SongMap:
	var text := FileAccess.get_file_as_string(path)
	var data = JSON.parse_string(text) if text else null
	if not data is Dictionary:
		var none := SongMap.new()
		none.error = "Not a map: " + path
		return none
	return from(data)


static func from(data: Dictionary) -> SongMap:
	var map := SongMap.new()
	map.length = float(data.get("length", 0))
	if not (map.length > 0 and map.length < 36000):
		map.error = "The map has no usable length."
		return map
	for t in data.get("measures", []):
		map.measures.append(float(t))
	var low := INF
	var high := -INF
	for s in data.get("sections", []):
		low = minf(low, float(s.intensity))
		high = maxf(high, float(s.intensity))
	for s in data.get("sections", []):
		map.sections.append({start = float(s.start), end = float(s.end), voice = bool(s.get("voice", false)), alike = str(s.get("alike", "")),
				level = (float(s.intensity) - low) / (high - low) if high - low > 0.02 else 0.5})
	if map.sections.is_empty():
		map.sections.append({start = 0.0, end = map.length, voice = false, alike = "", level = 0.5})
	for d in data.get("drums", []):
		map.drums.append({time = float(d[0]), kind = str(d[1]), strength = float(d[2])})
	for i in range(1, map.sections.size()):        # Too short to be a change of pace.
		if map.sections[i].end - map.sections[i].start < 4:
			map.sections[i].level = map.sections[i - 1].level
	var span := {}                                 # The lowest and highest pitch of each instrument.
	for n in data.get("notes", []):
		var s: Vector2 = span.get(str(n[4]), Vector2(INF, -INF))
		span[str(n[4])] = Vector2(minf(s.x, float(n[2])), maxf(s.y, float(n[2])))
	for n in data.get("notes", []):
		var s: Vector2 = span[str(n[4])]
		map.notes.append({time = float(n[0]), length = float(n[1]), pitch = (float(n[2]) - s.x) / maxf(1, s.y - s.x), strength = float(n[3]), instrument = str(n[4])})
	for v in data.get("voice", []):
		map.voice.append(Vector2(v[0], v[1]))
	for b in data.get("big", []):
		map.big.append({time = float(b[0]), strength = float(b[1])})
	for r in data.get("route", []):
		map.route.append(r.merged({at = float(r.at), to = float(r.get("to", r.at))}, true))
	map.route.sort_custom(func(a, b): return a.at < b.at)
	for list in [map.drums, map.notes, map.big, map.sections]:
		list.sort_custom(func(a, b): return a.get("time", a.get("start")) < b.get("time", b.get("start")))
	return map


## The place in a sorted list of the first entry at or after a time.
static func first(list: Array[Dictionary], time: float) -> int:
	return list.bsearch_custom({time = time}, func(a, b): return a.time < b.time)


func singing(t: float) -> float:
	var most := 0.0
	for v in voice:
		if t > v.x and t < v.y + 0.4:
			most = maxf(most, smoothstep(0, 0.2, t - v.x) * (1.0 - smoothstep(-0.2, 0.4, t - v.y)))
	return most
