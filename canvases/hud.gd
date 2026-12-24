extends Control
## The display in front of a canvas: thin lines and small figures in the color the song has now, mostly see-through.
## It shows how fast we go, how far from the Sun and how high we are, what we fly to, the words as they are sung,
## and notices from whoever runs this. What it shows depends on the song and the time alone, as with a canvas.
##
## The canvas tells it what it needs with readings(t): see space_time.gd.

const FIGURES := ["Cascadia Mono", "Consolas", "DejaVu Sans Mono"]
const TYPED := 42.0          # Letters of a notice a second.
const LASTS := 5.2           # How long a notice stays.
const STAYS := 1.1           # How long a line stays after its last word.

## What it says of a world when we come to it, if the song brings no notices of its own.
const WORLDS := {
	"Mercury": "MERCURY. SURFACE 430 C. BRING A HAT.",
	"Venus": "VENUS. RAIN IS SULFURIC ACID. UMBRELLAS ARE PROHIBITED.",
	"Earth": "EARTH. YOUR BELONGINGS REMAIN WHERE YOU LEFT THEM.",
	"Mars": "MARS. POPULATION: ROBOTS. THEY SEEM FINE.",
	"Jupiter": "JUPITER. THERE IS NO FLOOR. PLEASE DO NOT ASK FOR THE FLOOR.",
	"Saturn": "SATURN. THE RINGS ARE NOT A RAILING.",
	"Uranus": "URANUS. REMARKS ARE NOT REQUIRED.",
	"Neptune": "NEPTUNE. WINDS 2,000 KM/H. HAIR DAMAGE IS NOT COVERED.",
	"Pluto": "PLUTO. STATUS UNDER REVIEW SINCE 2006.",
	"Sun": "SUN. DO NOT LOOK AT IT. IT IS DIRECTLY AHEAD.",
}

var canvas: Node3D
var map: SongMap
var figures := SystemFont.new()
var bold := SystemFont.new()
var notices: Array[Dictionary] = []      # time, text
var titles: Array[Dictionary] = []       # time, name
var songs := false                       # They are songs of a mix. A name that comes again is a part of one song.
var now := {}
var time := 0.0
var unit := 1.0                          # One thousandth of the height of the picture.
var accent := Color.WHITE


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	figures.font_names = FIGURES
	bold.font_names = FIGURES
	bold.font_weight = 600


func prepare(song: SongMap, shown: Node3D) -> void:
	map = song
	canvas = shown
	titles.clear()
	for s in map.sections:
		if s.name and (titles.is_empty() or titles[-1].name != s.name):
			titles.append({time = s.start, name = s.name})
	songs = titles.all(func(a): return titles.all(func(b): return a == b or a.name != b.name))
	notices = map.notices.duplicate()
	if notices.is_empty():
		make_notices()


## For a song without notices of its own: the worlds we meet, the stretches of nothing, and where it kicks in.
func make_notices() -> void:
	var flight: RefCounted = canvas.flight
	var wanted: Array[Dictionary] = []
	for s in flight.drama.silences:
		if s.x > 0:
			wanted.append({time = s.x + 0.4, text = "NOTHING IS HAPPENING. THIS IS CORRECT.", worth = 2.0})
	for s in flight.drama.stretches:
		if s.level > 0.8 and s.to - s.from > 6 and s.from > 1:
			wanted.append({time = s.from, text = "INTENSITY INCREASE. DURATION %d S. COOPERATE." % roundi(s.to - s.from), worth = 1.5 + s.level})
	for w in flight.legs:
		if WORLDS.has(w.body):
			wanted.append({time = maxf(0.5, w.from - 2.5), text = WORLDS[w.body], worth = 2.2})
	wanted.sort_custom(func(a, b): return a.worth > b.worth)
	var said := {}
	for n in wanted:
		if n.time < map.length - 6 and not said.has(n.text) and notices.all(func(o): return absf(o.time - n.time) > 14):
			said[n.text] = true
			notices.append(n)
	notices.sort_custom(func(a, b): return a.time < b.time)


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
	draw_string_outline(font, Vector2(x, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, maxi(2, int(pixels * 0.22)), Color(0, 0, 0, color.a * 0.7))
	draw_string(font, Vector2(x, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, color)


func rule(a: Vector2, b: Vector2, color: Color, wide := 1.4) -> void:
	draw_line(a, b, color, maxf(1.0, wide * unit), true)


func _draw() -> void:
	if now.is_empty() or now.shown <= 0.003:
		return
	unit = size.y / 1000.0
	accent = now.accent.lerp(Color.WHITE, 0.36)
	draw_frame()
	draw_figures()
	draw_horizon()
	draw_target()
	draw_words()
	draw_notice()


func draw_frame() -> void:
	var edge := 34 * unit
	var arm := 46 * unit
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var at := Vector2(lerpf(edge, size.x - edge, corner.x), lerpf(edge, size.y - edge, corner.y))
		rule(at, at + Vector2(arm * (1 - 2 * corner.x), 0), ink(0.35))
		rule(at, at + Vector2(0, arm * (1 - 2 * corner.y)), ink(0.35))


static func grouped(n: float) -> String:
	var text := str(int(absf(n)))
	for i in range(text.length() - 3, 0, -3):
		text = text.insert(i, ",")
	return text


static func clock(t: float) -> String:
	return "%02d:%02d" % [int(t) / 60, int(t) % 60]


func draw_figures() -> void:
	var left := 54 * unit
	var right := size.x - left
	var top := 74 * unit
	var step := 26 * unit
	var k := 0
	while k + 1 < titles.size() and titles[k + 1].time <= time:
		k += 1
	if titles:
		words(Vector2(left, top), "%s %02d OF %02d" % ["TRACK" if songs else "PART", k + 1, titles.size()], 17, ink(0.6))
		words(Vector2(left, top + step * 1.2), titles[k].name.to_upper(), 24, ink(0.8), HORIZONTAL_ALIGNMENT_LEFT, bold)
	words(Vector2(left, top + step * (2.2 if titles else 0.0)), "%s / %s" % [clock(time), clock(map.length)], 17, ink(0.6))

	words(Vector2(right, top + 12 * unit), "%s c" % grouped(now.light), 46, ink(0.85), HORIZONTAL_ALIGNMENT_RIGHT, bold)
	words(Vector2(right, top + step * 1.7), "VELOCITY. LIMIT 1 c.", 17, ink(0.6), HORIZONTAL_ALIGNMENT_RIGHT)
	var wide := 230 * unit                       # Against the fastest we go in this song.
	var y := top + step * 2.2
	rule(Vector2(right - wide, y), Vector2(right, y), ink(0.18), 3)
	rule(Vector2(right - wide * clampf(now.share, 0, 1), y), Vector2(right, y), ink(0.6), 3)

	var foot := size.y - 58 * unit
	words(Vector2(left, foot - step * 2), "SUN      %6.2f AU" % now.au, 17, ink(0.62))
	words(Vector2(left, foot - step), "ALTITUDE %6.1f M KM" % now.high, 17, ink(0.62))
	words(Vector2(left, foot), "LOAD     %6s M G" % grouped(now.load / 1e6), 17, ink(0.62))
	words(Vector2(right, foot - step * 2), "HULL TEMPERATURE  WAIVED", 17, ink(0.5), HORIZONTAL_ALIGNMENT_RIGHT)
	words(Vector2(right, foot - step), "SONIC BOOM  NO AIR", 17, ink(0.5), HORIZONTAL_ALIGNMENT_RIGHT)
	words(Vector2(right, foot), "PHYSICS  ADVISORY ONLY", 17, ink(0.5), HORIZONTAL_ALIGNMENT_RIGHT)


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
	var beside := at + Vector2(half + 10 * unit, -half + 12 * unit)
	if beside.x > size.x - 240 * unit:
		beside.x = at.x - half - 210 * unit
	beside.y = clampf(beside.y, 190 * unit, size.y - 170 * unit)
	words(beside, now.target.name.to_upper(), 22, ink(much * 1.3), HORIZONTAL_ALIGNMENT_LEFT, bold)
	words(beside + Vector2(0, 21 * unit), "%.2f AU  %.1f S" % [now.target.far, now.target.time], 16, ink(much * 1.15))


## The line that is sung now: each word lights up as it comes, and what is still to come stays faint.
func draw_words() -> void:
	var i := SongMap.first(map.lyrics, time + 0.18) - 1
	if i < 0:
		return
	var line := map.lyrics[i]
	var until: float = line.end + STAYS
	if i + 1 < map.lyrics.size():
		until = minf(until, map.lyrics[i + 1].time - 0.18)
	if time > until:
		return
	var much: float = smoothstep(line.time - 0.18, line.time, time) * (1 - smoothstep(until - 0.25, until, time) if until > line.end + 0.3 else 1.0)
	var pixels := int(36 * unit)
	var gap := bold.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	var wide := -gap
	for w in line.words:
		wide += bold.get_string_size(w.text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x + gap
	var x := (size.x - wide) / 2
	for w in line.words:
		var sung := smoothstep(w.time - 0.05, w.time + 0.05, time)
		words(Vector2(x, size.y * 0.885), w.text, 36, ink(lerpf(0.28, 0.92, sung) * much), HORIZONTAL_ALIGNMENT_LEFT, bold)
		x += bold.get_string_size(w.text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x + gap


func draw_notice() -> void:
	var i := SongMap.first(notices, time + 0.0001) - 1
	if i < 0 or time - notices[i].time > LASTS:
		return
	var since: float = time - notices[i].time
	var text: String = notices[i].text
	var much := smoothstep(0, 0.12, since) * (1 - smoothstep(LASTS - 0.5, LASTS, since))
	var pixels := maxi(8, int(24 * unit))
	var wide := figures.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	var left := (size.x - wide) / 2
	var y := size.y * 0.135
	words(Vector2(left, y - 33 * unit), "NOTICE", 15, ink(0.6 * much), HORIZONTAL_ALIGNMENT_LEFT, bold)
	rule(Vector2(left, y - 26 * unit), Vector2(left + wide, y - 26 * unit), ink(0.3 * much))
	words(Vector2(left, y), text.left(int(since * TYPED) + 1), 24, ink(0.92 * much))
