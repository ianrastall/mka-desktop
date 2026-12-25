extends Control
## The display in front of a canvas, in the color the song has now: which song it is, how fast we truly go, how far from the Sun
## and from the next world we are, and, if asked for, the words as they are sung. What it shows depends on the song and the time alone.
##
## The canvas tells it what it needs with readings(t): see space_time.gd.

const Journey := preload("res://space_time/journey.gd")
const FIGURES := ["Cascadia Mono", "Consolas", "DejaVu Sans Mono"]
const LEAVES := 0.25         # How long a line takes to go when its last word is done.
const WORDS := 0.182         # How far down the picture the words stand.
const SMALL := 24.0          # Sizes of the letters, in thousandths of the height of the picture.
const LARGE := 34.0
const SUNG := 44.0
const NEAREST := 0.32        # The line at the foot goes from here to the furthest planet, in astronomical units.
const FURTHEST := 125.0

var canvas: Node3D
var map: SongMap
var figures := SystemFont.new()
var bold := SystemFont.new()
var titles: Array[Dictionary] = []       # time, name
var songs := false                       # They are songs of a mix. A name that comes again is a part of one song.
var now := {}
var time := 0.0
var with_words := false     # Ian, 2026-12-24: they make the ride too literal.
var unit := 1.0                          # One thousandth of the height of the picture.
var accent := Color.WHITE
var shade: ImageTexture                  # Dark, with soft edges: it lies behind the letters.


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	figures.font_names = FIGURES
	bold.font_names = FIGURES
	bold.font_weight = 600
	var soft := Image.create_empty(96, 48, false, Image.FORMAT_LA8)
	for y in 48:
		for x in 96:
			var u := minf(x + 0.5, 95.5 - x) / 96.0
			var v := minf(y + 0.5, 47.5 - y) / 48.0
			soft.set_pixel(x, y, Color(0, 0, 0, smoothstep(0, 0.16, u) * smoothstep(0, 0.30, v)))
	shade = ImageTexture.create_from_image(soft)


func prepare(song: SongMap, shown: Node3D) -> void:
	map = song
	canvas = shown
	titles.clear()
	for s in map.sections:
		if s.name and (titles.is_empty() or titles[-1].name != s.name):
			titles.append({time = s.start, name = s.name})
	songs = titles.all(func(a): return titles.all(func(b): return a == b or a.name != b.name))


func show_at(t: float) -> void:
	time = t
	now = canvas.readings(t)
	queue_redraw()


# ---------------------------------------------------------------- drawing

func ink(much: float) -> Color:
	return Color(accent, clampf(much * now.shown, 0, 1))


func words(at: Vector2, text: String, size_: float, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, font: Font = figures) -> void:
	var pixels := maxi(8, int(size_ * unit))
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	var x := at.x - (wide if align == HORIZONTAL_ALIGNMENT_RIGHT else wide / 2 if align == HORIZONTAL_ALIGNMENT_CENTER else 0.0)
	draw_string_outline(font, Vector2(x, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, maxi(2, int(pixels * 0.26)), Color(0, 0, 0, color.a * 0.85))
	draw_string(font, Vector2(x, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, color)


## Something dark behind letters, so that they can be read over anything.
func dim(place: Rect2, much: float) -> void:
	draw_texture_rect(shade, Rect2(place.position * unit, place.size * unit), false, Color(1, 1, 1, much * now.shown))


func rule(a: Vector2, b: Vector2, color: Color, wide := 1.4) -> void:
	draw_line(a, b, color, maxf(1.0, wide * unit), true)


func _draw() -> void:
	if now.is_empty() or now.shown <= 0.003:
		return
	unit = size.y / 1000.0
	accent = now.accent.lerp(Color.WHITE, 0.62)
	draw_horizon()
	draw_target()
	draw_figures()
	draw_scale()
	if with_words:
		draw_words()


static func grouped(n: float) -> String:
	var text := str(int(absf(n)))
	for i in range(text.length() - 3, 0, -3):
		text = text.insert(i, ",")
	return text


static func clock(t: float) -> String:
	return "%02d:%02d" % [int(t) / 60, int(t) % 60]


static func distance(km: float) -> String:
	return "%.2f au" % (km / Journey.AU) if km > 0.05 * Journey.AU else "%s km" % grouped(km)


## Against the speed of light, or in kilometers a second where that would be next to nothing.
static func speed(quick: float) -> String:
	var light := quick / Journey.LIGHT
	if light >= 100:
		return "%s c" % grouped(light)
	return "%.1f c" % light if light >= 10 else "%.2f c" % light if light >= 0.1 else "%s km/s" % grouped(quick)


static func the(name: String) -> String:
	return "the " + name if name in ["Sun", "Moon"] else name


func draw_figures() -> void:
	var wide := size.x / unit
	var left := 50 * unit
	var right := size.x - left
	var foot := size.y - 42 * unit
	var line := 38 * unit
	var k := 0
	while k + 1 < titles.size() and titles[k + 1].time <= time:
		k += 1
	var title: String = titles[k].name if titles else ""
	var from_ := "To " + the(now.next) + (" in " + clock(maxf(0.0, now.time)) if now.comes else "")
	var letter := figures.get_string_size("0", HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x / 100
	dim(Rect2(-60, -40, maxf(title.length() * LARGE, 14 * SMALL) * letter + 190, 180), 0.80)
	dim(Rect2(wide - speed(now.quick).length() * 54 * letter - 150, -40, speed(now.quick).length() * 54 * letter + 210, 190), 0.80)
	dim(Rect2(-60, 880, 380, 160), 0.80)
	dim(Rect2(wide - (from_.length() * SMALL * letter + 190), 880, from_.length() * SMALL * letter + 250, 160), 0.80)
	if titles:
		words(Vector2(left, 66 * unit), title, LARGE, ink(1.0), HORIZONTAL_ALIGNMENT_LEFT, bold)
	words(Vector2(left, (100 if titles else 66) * unit), ("%d of %d   " % [k + 1, titles.size()] if songs else "") + clock(time), SMALL, ink(0.92))

	words(Vector2(right, 78 * unit), speed(now.quick), 54, ink(1.0), HORIZONTAL_ALIGNMENT_RIGHT, bold)
	words(Vector2(right, 112 * unit), "Speed", SMALL, ink(0.92), HORIZONTAL_ALIGNMENT_RIGHT)

	words(Vector2(left, foot - line), "From the Sun", SMALL, ink(0.92))
	words(Vector2(left, foot), distance(now.au * Journey.AU), LARGE, ink(1.0), HORIZONTAL_ALIGNMENT_LEFT, bold)
	if now.here:
		words(Vector2(right, foot - line), "Above " + the(now.here), SMALL, ink(0.92), HORIZONTAL_ALIGNMENT_RIGHT)
		words(Vector2(right, foot), distance(now.high), LARGE, ink(1.0), HORIZONTAL_ALIGNMENT_RIGHT, bold)
	elif now.next:
		words(Vector2(right, foot - line), from_, SMALL, ink(0.92), HORIZONTAL_ALIGNMENT_RIGHT)
		words(Vector2(right, foot), distance(now.far), LARGE, ink(1.0), HORIZONTAL_ALIGNMENT_RIGHT, bold)


## Where we are between the Sun and the furthest planet. Each step to the right is so many times further out, or they would not all fit.
func draw_scale() -> void:
	var from := size.x * 0.205
	var to := size.x * 0.80
	var y := size.y - 66 * unit
	dim(Rect2(size.x / unit * 0.15, 885, size.x / unit * 0.70, 135), 0.82)
	var place := func(au: float) -> float: return lerpf(from, to, clampf(log(au / NEAREST) / log(FURTHEST / NEAREST), 0, 1))
	rule(Vector2(from, y), Vector2(to, y), ink(0.65), 1.8)
	words(Vector2(from - 14 * unit, y + 6 * unit), "Sun", 20, ink(0.9), HORIZONTAL_ALIGNMENT_RIGHT)
	for name: String in Journey.ORBITS:
		var x: float = place.call(Journey.ORBITS[name][0])
		var near: bool = name == now.system
		rule(Vector2(x, y - 6 * unit), Vector2(x, y + 6 * unit), ink(1.0 if near else 0.75), 1.8)
		words(Vector2(x, y + 28 * unit), name, 18, ink(1.0 if near else 0.88), HORIZONTAL_ALIGNMENT_CENTER, bold if near else figures)
	var edge: float = place.call(Journey.EDGE)
	rule(Vector2(edge, y - 6 * unit), Vector2(edge, y + 6 * unit), ink(0.75), 1.8)
	words(Vector2(edge, y + 28 * unit), "Heliopause", 18, ink(0.88), HORIZONTAL_ALIGNMENT_CENTER)
	var us: float = place.call(now.au)
	draw_colored_polygon(PackedVector2Array([Vector2(us, y - 5 * unit), Vector2(us - 9 * unit, y - 21 * unit), Vector2(us + 9 * unit, y - 21 * unit)]), ink(1.0))


## The true horizon, as in a cockpit: it turns against us as we roll. In the middle, the way we go.
func draw_horizon() -> void:
	var middle := size / 2
	var along := Vector2.RIGHT.rotated(now.roll)
	var down := along.orthogonal() * -1.0
	for n in [-1, 1]:
		rule(middle + along * n * 150 * unit, middle + along * n * 220 * unit, ink(0.30))
		rule(middle + along * n * 150 * unit, middle + along * n * 150 * unit + down * 9 * unit, ink(0.30))
	var at: Vector2 = now.heading * size
	if Rect2(Vector2.ZERO, size).has_point(at):
		draw_arc(at, 9 * unit, 0, TAU, 28, ink(0.5), maxf(1.0, 1.4 * unit), true)
		for side: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP]:
			rule(at + side * 9 * unit, at + side * 19 * unit, ink(0.5))


## The world we fly to, in brackets.
func draw_target() -> void:
	if now.target.is_empty():
		return
	var at: Vector2 = now.target.at * size
	var half := clampf(now.target.size * size.y, 16 * unit, 330 * unit)
	var room := Rect2(Vector2.ZERO, size).grow(-60 * unit)
	if not room.has_point(at):
		return
	var much: float = 0.6 * now.target.shown
	for x in [-1, 1]:
		for y in [-1, 1]:
			var corner := at + Vector2(x, y) * half
			rule(corner, corner - Vector2(x * half * 0.35, 0), ink(much))
			rule(corner, corner - Vector2(0, y * half * 0.35), ink(much))
	if absf(at.y / size.y - 0.5) < 0.27:      # Not where the other letters are.
		words(at + Vector2(0, half + 26 * unit), the(now.target.name), SMALL, ink(much * 1.5), HORIZONTAL_ALIGNMENT_CENTER, bold)


## The line that is sung now, at the top. Each word comes when it is sung, in the place it has in the line, and the line goes when it is done.
func draw_words() -> void:
	var i := SongMap.first(map.lyrics, time + 0.03) - 1
	if i < 0:
		return
	var line := map.lyrics[i]
	var until: float = line.end + LEAVES
	if i + 1 < map.lyrics.size():
		until = minf(until, map.lyrics[i + 1].time - 0.03)
	if time >= until:
		return
	var much := 1.0 - smoothstep(line.end, line.end + LEAVES, time)
	var pixels := int(SUNG * unit)
	var gap := bold.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	var places := PackedFloat32Array([0.0])
	for w in line.words:
		places.append(places[-1] + bold.get_string_size(w.text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x + gap)
	var from := (size.x - places[-1] + gap) / 2
	var far := 0.0                               # As far as it has been sung.
	for k in line.words.size():
		far += (places[k + 1] - places[k]) * smoothstep(line.words[k].time - 0.03, line.words[k].time + 0.05, time)
	dim(Rect2(from / unit - 100, WORDS * 1000 - 62, (far - gap) / unit + 200, 98), 0.80 * much)
	for k in line.words.size():
		var sung := smoothstep(line.words[k].time - 0.03, line.words[k].time + 0.05, time)
		if sung > 0:
			words(Vector2(from + places[k], size.y * WORDS), line.words[k].text, SUNG, ink(sung * much), HORIZONTAL_ALIGNMENT_LEFT, bold)
