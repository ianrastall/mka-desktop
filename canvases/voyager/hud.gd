extends Control
## What the display shows over the picture. All of it is read from the flight: see voyager.gd.
## Only the planet, how far it is, and the speed: Ian had everything else taken out.
## Laid out for 1920 x 1080 and drawn at the size of the window.

const BRIGHT := Color(0.90, 0.97, 1.0)
const AIM := Color(1.0, 0.74, 0.34)
const MARGIN := 70.0

var voyage: Node3D
var font := SystemFont.new()
var t := 0.0
var on := 1.0                # How strongly it shows.
var s := 1.0                 # Pixels to a point of the layout.
var middle := 960.0          # The layout may be wider than 1920.


func _init() -> void:
	font.font_names = ["Bahnschrift", "Segoe UI", "Arial"]
	font.multichannel_signed_distance_field = false
	mouse_filter = MOUSE_FILTER_IGNORE


func show_at(at: float, shown: float) -> void:
	t = at
	on = shown
	queue_redraw()


func _draw() -> void:
	s = size.y / 1080.0
	middle = size.x / s / 2
	if on <= 0.0:
		return
	target()
	speed()


# ---------------------------------------------------------------- drawing

func faded(c: Color, a: float) -> Color:
	return Color(c, c.a * a * on)


func words(at: Vector2, text: String, high: float, c: Color, align := 0.0) -> float:
	var px := roundi(high * s)
	var long := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string_outline(font, at * s - Vector2(long * align, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, roundi(7 * s), Color(0, 0, 0, 0.7 * c.a))
	draw_string(font, at * s - Vector2(long * align, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)
	return long / s


## Numbers that run: every digit has the same room, so that nothing jumps.
func digits(at: Vector2, text: String, high: float, c: Color, align := 0.0) -> float:
	var px := roundi(high * s)
	var room := font.get_string_size("0", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 1.02
	var long := 0.0
	for l in text:
		long += room if l >= "0" and l <= "9" else font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	for under in [true, false]:
		var x := at.x * s - long * align
		for l in text:
			var own := font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			var given := room if l >= "0" and l <= "9" else own
			var where := Vector2(x + (given - own) / 2, at.y * s)
			if under:
				draw_string_outline(font, where, l, HORIZONTAL_ALIGNMENT_LEFT, -1, px, roundi(7 * s), Color(0, 0, 0, 0.7 * c.a))
			else:
				draw_string(font, where, l, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)
			x += given
	return long / s


static func grouped(n: float) -> String:
	var plain := str(roundi(n))
	var out := ""
	for i in plain.length():
		if i and (plain.length() - i) % 3 == 0:
			out += ","
		out += plain[i]
	return out


static func far(km: float) -> String:
	if km >= 1e9:
		return "%.2f BILLION KM" % (km / 1e9)
	return "%.0f MILLION KM" % (km / 1e6) if km >= 1e8 else ("%.1f MILLION KM" % (km / 1e6) if km >= 1e7 else grouped(km) + " KM")


## Where a direction lies in the picture, or INF behind us.
func seen(way: Vector3) -> Vector2:
	var cam: Camera3D = voyage.camera
	var q: Vector3 = way * cam.basis      # As the camera has it.
	if q.z > -0.02:
		return Vector2.INF
	var tall := 540.0 / tan(deg_to_rad(cam.fov) / 2)
	return Vector2(middle + q.x / -q.z * tall, 540.0 - q.y / -q.z * tall)


# ---------------------------------------------------------------- the parts

## Which planet it is about: the last one until we turn round, then the next.
func aimed() -> int:
	for i in range(4, 0, -1):
		if voyage.value(t, "near-" + voyage.about.planets[i - 1]) > 4.4 and t > voyage.about.passes[i - 1]:
			return i
	return 0


func body(name_: String) -> Dictionary:
	for w in voyage.worlds:
		if w.name == name_:
			return w
	return {}


func target() -> void:
	var i := aimed()
	var name_: String = voyage.about.planets[i]
	var w := body(name_)
	var p := seen(w.way)
	if p == Vector2.INF:
		return
	var n: float = voyage.value(t, "near-" + name_)
	var tall := 540.0 / tan(deg_to_rad(voyage.camera.fov) / 2)
	var r: float = tan(asin(minf(w.km / w.near, 0.97))) * tall
	var out := maxf(r * 1.12 + 6, 14.0)
	# It goes out while we turn from one planet to the next.
	var a := 1.0
	if i > 0:
		a = smoothstep(4.6, 5.8, voyage.value(t, "near-" + voyage.about.planets[i - 1]))
	if i < 4:
		a *= 1.0 - smoothstep(3.0, 4.2, n)
	if r < 3:                                  # Too far off to be more than a point of light.
		draw_circle(p * s, 2.4 * s, faded(BRIGHT, a), true, -1, true)
	# Its name and how far it is. Beside it, or at the side of the picture once it fills it.
	var beside := Vector2(p.x + out + 26, p.y - 34)
	beside.x = clampf(beside.x, MARGIN, middle * 2 - 470)
	beside.y = clampf(beside.y, 330, 700)
	words(beside, name_.to_upper(), 40, faded(AIM, a))
	digits(beside + Vector2(0, 42), far(w.near), 30, faded(BRIGHT, a))


func speed() -> void:
	digits(Vector2(middle * 2 - MARGIN, 100), "%.1f KM/S" % voyage.value(t, "speed"), 52, faded(BRIGHT, 1.0), 1.0)
