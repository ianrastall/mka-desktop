extends "res://voyager/voyager.gd"
## Space-time played like a theremin, on the flight of Voyager 2.
##
## The sheet scrolls at the beat. The drums, the bass and the high notes light squares of their own. The bass presses the sheet down where
## its pitch is, and what glides or is held lifts it. mix/make_orb.py hears all that and writes the folder read here. Everything on the sheet
## is counted in beats, so that the tempo may change; how it all looks at a moment stands in the columns of flight.bin.

const AHEAD := 320.0             # Where a row comes to its moment,
const AHEAD_HIGH := 520.0        # the same for the high notes, which are further out,
const LONG := 64.0               # and how far one beat's line is from the next.
const BEHIND := 8                # Beats kept before the one we are in. The sheet needs five, and the high notes eight.
const KEPT := BEHIND + 5         # All that are kept: those, the bar we are in, and one more, as a square may strike just before its row.
const KINDS := ["bass", "kick", "snare", "hat", "high"]

var sheet := MeshInstance3D.new()
var sheet_look := ShaderMaterial.new()
var shapes: PackedByteArray      # What each file holds, a line after another,
var lights := {}
var windows := {}                # and the textures with the lines that are seen now.
var fine := 0
var lanes := 0
var per_beat := 0                # Lines of the shape in a beat.
var line_long := 0               # Bytes in one.


func open(folder: String) -> void:
	about = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("theremin.json")))
	rows = FileAccess.get_file_as_bytes(folder.path_join("flight.bin")).to_float32_array()
	length = about.length
	wide = about.columns.size()
	for i in wide:
		column[about.columns[i]] = i
	unit = 10.0                  # So that the planets are always behind the sheet.
	build()
	hud.visible = false
	fine = about.fine
	lanes = about.lanes
	per_beat = about.per_beat
	line_long = fine * 8
	shapes = FileAccess.get_file_as_bytes(folder.path_join("sheet.bin"))
	windows.shape = ImageTexture.create_from_image(cut(shapes, 0, per_beat * KEPT, fine, Image.FORMAT_RGBAH, line_long))
	for name_: String in ["near", "high"]:
		lights[name_] = FileAccess.get_file_as_bytes(folder.path_join(name_ + ".bin"))
		windows[name_] = ImageTexture.create_from_image(cut(lights[name_], 0, 4 * KEPT, lanes, Image.FORMAT_RGBAF, lanes * 16))
	sheet_look.shader = load("res://theremin/sheet.gdshader")
	sheet_look.set_shader_parameter("shape", windows.shape)
	sheet_look.set_shader_parameter("near_lights", windows.near)
	sheet_look.set_shader_parameter("high_lights", windows.high)
	for it: Array in [["kept", float(KEPT)], ["ahead", AHEAD], ["ahead_high", AHEAD_HIGH], ["long_", LONG], ["lanes", lanes]]:
		sheet_look.set_shader_parameter(it[0], it[1])
	sheet.mesh = strip()
	sheet.material_override = sheet_look
	sheet.sorting_offset = 100000
	sheet.custom_aabb = AABB(Vector3.ONE * -1e4, Vector3.ONE * 2e4)
	add_child(sheet)


## Lines of a file as a picture. What lies before its beginning or after its end is empty.
static func cut(from: PackedByteArray, first: int, count: int, across: int, kind: Image.Format, long_: int) -> Image:
	var a := maxi(first, 0)
	var b := mini(first + count, from.size() / long_)
	var got := PackedByteArray()
	if first < 0:
		got.resize(mini(-first, count) * long_)
	if b > a:
		got.append_array(from.slice(a * long_, b * long_))
	got.resize(count * long_)
	return Image.create_from_data(across, count, false, kind, got)


func color(t: float, name_: String) -> Vector3:
	return Vector3(value(t, name_ + "0"), value(t, name_ + "1"), value(t, name_ + "2"))


## Fine where the sheet takes a shape, wider further off. It begins with what is nearest.
static func strip() -> ArrayMesh:
	var along := PackedFloat32Array()
	for i in 200:
		along.append(4.0 + i * 2.2)
	while along[-1] < 7000.0:
		along.append(along[-1] * 1.06)
	var across := PackedFloat32Array()
	for i in range(-66, 67):
		across.append(i * 3.0)
	while across[-1] < 9000.0:
		across.append(across[-1] * 1.12)
		across.insert(0, -across[-1])
	var places := PackedVector3Array()
	var order := PackedInt32Array()
	var n := across.size()
	for z in along:
		for x in across:
			places.append(Vector3(x, 0, z))
	for k in along.size() - 1:
		for i in n - 1:
			var a := k * n + i
			order.append_array([a, a + n, a + 1, a + 1, a + n, a + n + 1])
	return Ride.mesh_of(places, order)


func show_at(t: float) -> void:
	var began := Time.get_ticks_usec()
	var shown := smoothstep(0.0, 4.0, t) * (1.0 - smoothstep(length - 5.0, length - 0.5, t))
	var heading := deg_to_rad(value(t, "heading"))
	sheet.basis = Basis.looking_at(Vector3(sin(heading), 0, cos(heading)))
	sheet.position = Vector3(0, -value(t, "height"), 0)
	camera.basis = sheet.basis * Basis(Vector3.RIGHT, -deg_to_rad(value(t, "down")))
	camera.fov = value(t, "view")
	show_sky(t, shown)
	var beat := value(t, "beat")
	var first := floori(beat / 4.0) * 4 - BEHIND      # Whole bars, so that the lines stay where they are when the window moves on.
	windows.shape.update(cut(shapes, first * per_beat, per_beat * KEPT, fine, Image.FORMAT_RGBAH, line_long))
	for name_: String in lights:
		windows[name_].update(cut(lights[name_], first * 4, 4 * KEPT, lanes, Image.FORMAT_RGBAF, lanes * 16))
	sheet_look.set_shader_parameter("now", beat - first)
	var level: float = shown * value(t, "sheet")
	sheet.visible = level > 0.001
	sheet_look.set_shader_parameter("level", level)
	for name_: String in ["beat_long", "sharp", "shine", "heard"]:
		sheet_look.set_shader_parameter(name_, value(t, name_))
	for name_: String in ["line_color", "bass_color", "glide_color"]:
		sheet_look.set_shader_parameter(name_, color(t, name_))
	var kinds := PackedVector3Array()
	for name_: String in KINDS:
		kinds.append(color(t, "light_" + name_))
	sheet_look.set_shader_parameter("kinds", kinds)
	spent = (Time.get_ticks_usec() - began) / 1000.0
