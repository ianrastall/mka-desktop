class_name SongMap
extends RefCounted
## What is in a song, read from the draft map layout. A canvas asks; it never changes the map.

const LANES := 16            # The left channel from high to low, then the right one from low to high: the bass is in the middle.
const RATE := 60

var length := 0.0
var measures := PackedFloat64Array()
var sections: Array[Dictionary] = []   # start, end, level (0 quietest part of this song, 1 loudest), voice, alike
var drums: Array[Dictionary] = []      # time, kind, strength
var notes: Array[Dictionary] = []      # time, length, pitch (0 lowest for its instrument, 1 highest), strength, instrument
var voice: Array[Vector2] = []
var big: Array[Dictionary] = []        # time, strength
var lyrics: Array[Dictionary] = []     # time, end, words (time, text): from lyrics.lrc beside the map, if there is one
var notices: Array[Dictionary] = []    # time, text: what the display announces
var route: Array[Dictionary] = []      # at, and what is there: see flight.gd. Empty when the canvas may choose.
var sound := PackedByteArray()         # How strong each part of the sound is: LANES bytes for each row, RATE rows a second.
var error := ""


static func read(path: String) -> SongMap:
	var text := FileAccess.get_file_as_string(path)
	var data = JSON.parse_string(text) if text else null
	if not data is Dictionary:
		var none := SongMap.new()
		none.error = "Not a map: " + path
		return none
	var map := from(data)
	map.read_lyrics(path.get_base_dir().path_join("lyrics.lrc"))
	return map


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
		map.sections.append({start = float(s.start), end = float(s.end), voice = bool(s.get("voice", false)), alike = str(s.get("alike", "")), name = str(s.get("name", "")),
				level = (float(s.intensity) - low) / (high - low) if high - low > 0.02 else 0.5})
	if map.sections.is_empty():
		map.sections.append({start = 0.0, end = map.length, voice = false, alike = "", name = "", level = 0.5})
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
	for n in data.get("notices", []):
		map.notices.append({time = float(n[0]), text = str(n[1])})
	map.route.sort_custom(func(a, b): return a.at < b.at)
	for list in [map.drums, map.notes, map.big, map.notices, map.sections]:
		list.sort_custom(func(a, b): return a.get("time", a.get("start")) < b.get("time", b.get("start")))
	var given: Dictionary = data.get("sound", {})
	if int(given.get("rate", 0)) == RATE and int(given.get("lanes", 0)) == LANES:
		map.sound = Marshalls.base64_to_raw(str(given.get("rows", "")))
	if map.sound.size() < LANES or map.sound.size() % LANES:
		map.sound_from_cues()
	return map


## Without the sound itself, its drums and notes stand for it.
func sound_from_cues() -> void:
	var rows := int(length * RATE) + 1
	sound = PackedByteArray()
	sound.resize(rows * LANES)
	var hit := func(time: float, strength: float, lanes: Array, lasts: float) -> void:
		var from := int(time * RATE)
		for k in mini(int(lasts * 3 * RATE), rows - from):
			var v := int(255 * clampf(strength, 0, 1) * exp(-k / (lasts * RATE)))
			for lane: int in lanes:
				var i := (from + k) * LANES + lane
				sound[i] = maxi(sound[i], v)
	for d in drums:
		match d.kind:
			"kick": hit.call(d.time, d.strength, [6, 7, 8, 9], 0.10)
			"snare": hit.call(d.time, d.strength, [3, 4, 5, 10, 11, 12], 0.09)
			"crash": hit.call(d.time, d.strength, [0, 1, 2, 3, 12, 13, 14, 15], 0.35)
			_: hit.call(d.time, d.strength, [4, 5, 10, 11], 0.06)
	for n in notes:
		var lane := roundi((1 - n.pitch) * 6)
		hit.call(n.time, n.strength * 0.8, [lane, LANES - 1 - lane], clampf(n.length * 0.5, 0.1, 0.5))


## The place in a sorted list of the first entry at or after a time.
static func first(list: Array[Dictionary], time: float) -> int:
	return list.bsearch_custom({time = time}, func(a, b): return a.time < b.time)


func singing(t: float) -> float:
	var most := 0.0
	for v in voice:
		if t > v.x and t < v.y + 0.4:
			most = maxf(most, smoothstep(0, 0.2, t - v.x) * (1.0 - smoothstep(-0.2, 0.4, t - v.y)))
	return most


## Lines of an LRC file: "[mm:ss.cc]words". Words may have times of their own, "<mm:ss.cc>word", and a last time says when the line ends.
func read_lyrics(path: String) -> void:
	if not FileAccess.file_exists(path):
		return
	var stamp := RegEx.create_from_string("^((?:\\[\\d+:\\d+(?:\\.\\d+)?\\])+)(.*)$")
	var each := RegEx.create_from_string("[\\[<](\\d+):(\\d+(?:\\.\\d+)?)[\\]>]([^<\\[]*)")
	for line in FileAccess.get_file_as_string(path).split("\n"):
		var found := stamp.search(line.strip_edges())
		if not found:
			continue
		for at in each.search_all(found.get_string(1)):
			var time := float(at.get_string(1)) * 60 + float(at.get_string(2))
			var words: Array[Dictionary] = []
			var end := -1.0
			for w in each.search_all(found.get_string(2)):
				var when := float(w.get_string(1)) * 60 + float(w.get_string(2))
				if w.get_string(3).strip_edges():
					words.append({time = when, text = w.get_string(3).strip_edges()})
				else:
					end = when
			var plain := found.get_string(2).strip_edges()
			if words.is_empty() and plain:
				for text in plain.split(" ", false):
					words.append({time = time, text = text})
			lyrics.append({time = time, end = end, words = words})
	lyrics.sort_custom(func(a, b): return a.time < b.time)
	for i in lyrics.size():
		if lyrics[i].end < 0:
			lyrics[i].end = minf(lyrics[i].time + 5.0, lyrics[i + 1].time if i + 1 < lyrics.size() else INF)
	lyrics = lyrics.filter(func(l): return l.words.size() > 0)
