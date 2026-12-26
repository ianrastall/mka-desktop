extends "res://voyager/hud.gd"
## What is written over the picture, where a song's folder asks for it in show.json:
##
##   {"names": true, "speed": true, "fade": [10, 20], "words": [{"text": "...", "from": 1.0, "to": 2.5}]}
##
## The name of the world we come to, how far it is and how wide; how fast we truly go; words that are spoken in the music.
## With "frame": "line" a thin frame stands round the picture, as the edge of a screen before us, and names and numbers stand in its
## lower line: the worlds pass above, and there the ground is dark. With "frame": "plain" the frame is the same and the name stays beside its world.
## With "running": true what is struck and played runs through the strip outside the frame. It starts at the top in the middle the moment
## it sounds, goes out to both corners and down the sides, and dims on its way: drums as marks on the frame, notes as dashes outside them.
## Fades from black and to black in so many seconds. All of it depends on the moment alone.
## The words belong to their writers and are never kept in the repository.

const EDGE := 44.0                # How far in the frame stands.
const HIGH := 25.0                # The letters in its line.
const RUN := 210.0                # So far a mark goes along the strip in a second.
const CORNER := 34.0              # The way round a corner of the frame.
const FIRE := Color(1.0, 0.56, 0.20)
const LEAST := 1.3               # Seconds a line of words stays at least, if the next one leaves it the time.

var about := {}
var ride: Node3D


static func read(path: String) -> Dictionary:
	var it = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return it if it is Dictionary else {}


## Puts it over a ride.
func open(what: Dictionary, its_ride: Node3D) -> void:
	about = what
	ride = its_ride
	voyage = its_ride
	var layer := CanvasLayer.new()
	ride.add_child(layer)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(self)


## 0 in the black at both ends, 1 between.
func light(at: float) -> float:
	var fade: Array = about.get("fade", [])
	if fade.size() < 2:
		return 1.0
	var long: float = ride.map.length
	return smoothstep(0.0, maxf(fade[0], 0.01), at) * (1.0 - smoothstep(long - maxf(fade[1], 0.01), long - 0.2, at))


func _draw() -> void:
	if ride.now.is_empty():          # Nothing is shown yet.
		return
	s = size.y / 1080.0
	middle = size.x / s / 2
	on = 1.0
	if about.get("frame", "") != "":
		frame(about.frame == "line")
		if about.get("running", false):
			running()
	if about.get("names", false) and about.get("frame", "") != "line":
		world_name()
	if about.get("speed", false) and about.get("frame", "") == "":
		how_fast()
	spoken()
	var lit := light(t)
	if lit < 1.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 1.0 - lit))


## How long a text is, with room for running digits.
func long_of(text: String, high: float) -> float:
	var px := roundi(high * s)
	var room := font.get_string_size("0", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 1.02
	var long := 0.0
	for l in text:
		long += room if l >= "0" and l <= "9" else font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	return long / s


func bar(from: Vector2, to: Vector2) -> void:
	draw_line(from * s, to * s, faded(BRIGHT, 0.55), maxf(1.6 * s, 1.0), true)


## The frame. Its line opens where something stands in it. What lies outside is a little darker.
func frame(with_name: bool) -> void:
	var wide := middle * 2
	var low := 1080.0 - EDGE
	for r: Rect2 in [Rect2(0, 0, wide, EDGE), Rect2(0, low, wide, EDGE), Rect2(0, EDGE, EDGE, low - EDGE), Rect2(wide - EDGE, EDGE, EDGE, low - EDGE)]:
		draw_rect(Rect2(r.position * s, r.size * s), Color(0, 0, 0, 0.7))
	bar(Vector2(EDGE, EDGE), Vector2(EDGE, low))
	bar(Vector2(wide - EDGE, EDGE), Vector2(wide - EDGE, low))
	bar(Vector2(EDGE, EDGE), Vector2(wide - EDGE, EDGE))
	const IN := 60.0                       # From the corner to the text,
	const ROOM := 18.0                     # and between the text and the line.
	var text := low + HIGH * 0.36
	var left := EDGE
	var right := wide - EDGE
	var it := named(t) if with_name else {}
	if not it.is_empty():
		var w: Dictionary = it.stop
		var far: float = maxf((ride.now.behind if ride.now.there else ride.now.before) - w.km, 0.0)
		var a: float = it.strong
		var name_: String = w.name if w.name not in ["Sun", "Moon"] else "The " + w.name
		var x := EDGE + IN + ROOM
		words(Vector2(x, text), name_, HIGH * 1.12, faded(AIM, a))
		x += long_of(name_, HIGH * 1.12) + 26
		var more := grouped_km(far) + " away"
		digits(Vector2(x, text), more, HIGH, faded(BRIGHT, a))
		x += long_of(more, HIGH) + 26
		var size_ := grouped(roundf(w.km * 2)) + " km wide"
		digits(Vector2(x, text), size_, HIGH, faded(BRIGHT, a * 0.75))
		x += long_of(size_, HIGH) + ROOM
		bar(Vector2(EDGE, low), Vector2(EDGE + IN, low))
		left = lerpf(EDGE + IN, x, a)          # The line closes as the name goes.
	if about.get("speed", false):
		var quick: float = ride.now.quick
		var lights: float = quick / ride.Solar.Journey.LIGHT
		var over := smoothstep(0.97, 1.03, lights)
		var x := wide - EDGE - IN - ROOM
		var kms := grouped(rounded(quick)) + " km/s"
		digits(Vector2(x, text), kms, HIGH, faded(BRIGHT, 1.0), 1.0)
		x -= long_of(kms, HIGH) + ROOM
		if over > 0.0:
			var times := ("%.1f" % lights if lights < 10 else "%.0f" % lights) + " times the speed of light"
			digits(Vector2(x - 8, text), times, HIGH, faded(BRIGHT, 0.75 * over), 1.0)
			x -= (long_of(times, HIGH) + 8 + ROOM) * over
		bar(Vector2(wide - EDGE - IN, low), Vector2(wide - EDGE, low))
		right = x
	bar(Vector2(left, low), Vector2(right, low))


## A place in the strip on the right side: so far along the frame from the middle of its upper line, so far outside it.
func along(way: float, out: float) -> Vector2:
	var corner := Vector2(middle * 2 - EDGE, EDGE)
	var top := corner.x - middle
	if way < top:
		return Vector2(middle + way, EDGE - out)
	if way < top + CORNER:
		var a := (way - top) / CORNER * PI / 2
		return corner + Vector2(sin(a), -cos(a)) * out
	return corner + Vector2(out, way - top - CORNER)


func both_sides(from: Vector2, to: Vector2, c: Color, thick: float) -> void:
	draw_line(from * s, to * s, c, thick * s, true)
	draw_line(Vector2(middle * 2 - from.x, from.y) * s, Vector2(middle * 2 - to.x, to.y) * s, c, thick * s, true)


## What has sounded in the last seconds, on its way round the frame. Where nothing sounds, nothing starts.
func running() -> void:
	var end := middle - EDGE + CORNER + 1080.0 - EDGE * 2
	var long := end / RUN
	for list: Array in [ride.map.notes, ride.map.drums]:
		var n := SongMap.first(list, t + 0.0001) - 1
		while n >= 0 and t - list[n].time < long:
			var it: Dictionary = list[n]
			n -= 1
			if it.time > ride.silent.x and it.time < ride.silent.y:
				continue
			var age: float = t - it.time
			var way := age * RUN
			var a := (0.34 + 0.6 * exp(-age / 0.3)) * smoothstep(0.0, 0.03, age) * (1.0 - smoothstep(end * 0.55, end, way))
			if list == ride.map.drums:
				var out := 17.0 if it.kind == "kick" else 11.0 if it.kind == "snare" else 5.0
				both_sides(along(way, 3), along(way, 3 + out), faded(BRIGHT, a * clampf(0.45 + it.strength * 0.7, 0.0, 1.0)), 3.0 if it.kind == "kick" else 2.0)
			else:
				var bass: bool = it.tone < ride.BASS
				var out := remap(it.tone, 24, 55, 23, 29) if bass else remap(it.tone, 63, 88, 32, 39)
				both_sides(along(maxf(way - 16.0, 0.0), out), along(way, out), faded(FIRE if bass else BRIGHT, a), 2.4)


## The world that is written about at a moment, and how strongly: from when we come to it until we leave it, one at a time.
func named(at: float) -> Dictionary:
	var stops: Array = ride.solar.journey.stops
	for i in stops.size():
		var w: Dictionary = stops[i]
		if w.name == "" or at > w.to:
			continue
		var opens: float = maxf(w.from - 9.0, (stops[i - 1].to if i else 0.0) + 0.3)
		return {} if at < opens else {stop = w, strong = smoothstep(opens, opens + 0.8, at) * (1.0 - smoothstep(w.to - 1.0, w.to, at))}
	return {}


static func rounded(n: float) -> float:       # Three figures: more would only flicker.
	var step_ := pow(10.0, floorf(log(maxf(n, 1.0)) / log(10.0)) - 2.0)
	return roundf(n / step_) * step_ if step_ > 1.0 else n


static func grouped_km(n: float) -> String:
	return grouped(rounded(n)) + " km" if n < 1e6 else "%.1f million km" % (n / 1e6) if n < 1e8 else "%.0f million km" % (n / 1e6) if n < 1e9 else "%.2f billion km" % (n / 1e9)


func world_name() -> void:
	var it := named(t)
	if it.is_empty():
		return
	var w: Dictionary = it.stop
	var far: float = maxf((ride.now.behind if ride.now.there else ride.now.before) - w.km, 0.0)
	var way := Vector3.ZERO
	var r := 0.0
	var tall := 540.0 / tan(deg_to_rad(ride.camera.fov) / 2)
	if w.name == "Sun":
		way = ride.sun_way
		r = asin(clampf(w.km / (far + w.km), 0.0, 1.0))
	else:
		for o in ride.worlds:
			if o.it.leg == w.leg:
				way = (o.at - ride.camera.position).normalized()
				r = asin(clampf(o.looks, 0.0, 1.0))
	var p := seen(way)
	if p == Vector2.INF:
		return
	var a: float = it.strong
	# It goes as its world leaves the picture.
	a *= smoothstep(-r * tall - 40, -r * tall * 0.5 + 40, minf(minf(p.x, middle * 2 - p.x), minf(p.y, 1080 - p.y)))
	var wide: float = tan(minf(r, 1.2)) * tall / maxf(-ride.camera.basis.z.dot(way), 0.4)      # Further from the middle of the picture everything is larger.
	# On the side towards the middle: we go round to the left of some and to the right of others.
	var left: bool = ride.flight.legs[w.leg].sense < 0
	var align := 1.0 if left else 0.0
	var beside := Vector2(p.x + (wide * 1.05 + 28) * (-1.0 if left else 1.0), p.y - 8)
	beside.x = clampf(beside.x, MARGIN + 330 * align, middle * 2 - MARGIN - 330 * (1.0 - align))
	beside.y = clampf(beside.y, 210, 720)
	words(beside, w.name if w.name not in ["Sun", "Moon"] else "The " + w.name, 38, faded(AIM, a), align)
	digits(beside + Vector2(0, 36), grouped_km(far) + " away", 25, faded(BRIGHT, a), align)
	digits(beside + Vector2(0, 66), grouped(roundf(w.km * 2)) + " km wide", 25, faded(BRIGHT, a * 0.8), align)


func how_fast() -> void:
	var quick: float = ride.now.quick
	var lights: float = quick / ride.Solar.Journey.LIGHT
	var at := Vector2(middle * 2 - MARGIN, 84)
	digits(at, grouped(rounded(quick)) + " km/s", 30, faded(BRIGHT, 0.85), 1.0)
	var over := smoothstep(0.97, 1.03, lights)
	if over > 0:
		digits(at + Vector2(0, 32), ("%.1f" % lights if lights < 10 else "%.0f" % lights) + " times the speed of light", 22, faded(BRIGHT, 0.6 * over), 1.0)


## A line comes as it is spoken and goes when the voice rests.
func spoken() -> void:
	var lines: Array = about.get("words", [])
	for i in lines.size():
		var next: float = lines[i + 1].from if i + 1 < lines.size() else INF
		var from: float = lines[i].from - 0.12
		var to: float = minf(maxf(lines[i].to + 0.5, from + LEAST), next - 0.12)
		if t < from or t > to:
			continue
		words(Vector2(middle, 952.0 if about.get("frame", "") == "" else 940.0), lines[i].text, 42, faded(BRIGHT, smoothstep(from, from + 0.18, t) * (1.0 - smoothstep(to - 0.18, to, t))), 0.5)
