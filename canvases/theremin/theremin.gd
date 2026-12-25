extends "res://voyager/voyager.gd"
## Space-time played like a theremin, on the way of Voyager 2.
##
## The sheet scrolls at the beat and nothing changes that. The drums, the bass and the high notes light squares of their own.
## The bass presses the sheet down where its pitch is, and what glides or is held lifts it. tools/make_theremin.py hears all that and makes the song folder.

const AHEAD := 320.0             # Where a row comes to its moment,
const LONG := 64.0               # and how far one beat's line is from the next.

var sheet := MeshInstance3D.new()
var sheet_look := ShaderMaterial.new()
var heard: PackedFloat32Array    # How loud it is, 60 times a second.


func open(folder: String) -> void:
	about = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("theremin.json")))
	rows = FileAccess.get_file_as_bytes(folder.path_join("path.bin")).to_float32_array()
	length = about.length
	wide = about.columns.size()
	for i in wide:
		column[about.columns[i]] = i
	unit = 10.0                  # So that Saturn is always behind the sheet.
	build()
	hud.visible = false
	sheet_look.shader = load("res://theremin/sheet.gdshader")
	var bytes := FileAccess.get_file_as_bytes(folder.path_join("sheet.bin"))
	sheet_look.set_shader_parameter("shape", texture(bytes, int(about.fine), int(about.frames)))
	for name_: String in ["near", "high"]:
		sheet_look.set_shader_parameter(name_ + "_lights", texture(FileAccess.get_file_as_bytes(folder.path_join(name_ + ".bin")), int(about.lanes), int(about.rows)))
	var all := bytes.to_float32_array()
	for i in int(about.frames):
		heard.append(all[i * int(about.fine) * 4 + 3])
	for it: Array in [["seconds", float(about.frames) / 60.0], ["beat", about.beat], ["ahead", AHEAD], ["long_", LONG], ["lanes", about.lanes]]:
		sheet_look.set_shader_parameter(it[0], it[1])
	sheet.mesh = strip()
	sheet.material_override = sheet_look
	sheet.sorting_offset = 100000
	sheet.custom_aabb = AABB(Vector3.ONE * -1e4, Vector3.ONE * 2e4)
	add_child(sheet)
	camera.fov = about.place.view
	for it: Array in [["deep", about.place.deep], ["tall", about.place.tall], ["sharp", about.place.sharp], ["shine", about.place.shine], ["line_color", color(about.place.line)], ["bass_color", color(about.place.bass)]]:
		sheet_look.set_shader_parameter(it[0], it[1])


static func color(c: Array) -> Vector3:
	return Vector3(c[0], c[1], c[2])


## How high we are over the sheet, and how many degrees we look down.
func eyes(t: float) -> Vector2:
	var stops: Array = about.place.eyes
	var now := Vector2(stops[0][1], stops[0][2])
	for i in range(1, stops.size()):
		now = now.lerp(Vector2(stops[i][1], stops[i][2]), smoothstep(stops[i - 1][0], stops[i][0], t))
	return now


static func texture(bytes: PackedByteArray, across: int, along: int) -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(across, along, false, Image.FORMAT_RGBAF, bytes))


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
	var shown := smoothstep(0.0, 1.5, t) * (1.0 - smoothstep(length - 1.6, length - 0.1, t))
	var from := eyes(t)
	var heading := deg_to_rad(lerpf(about.heading[0], about.heading[1], t / length))
	sheet.basis = Basis.looking_at(Vector3(sin(heading), 0, cos(heading)))
	sheet.position = Vector3(0, -from.x, 0)
	camera.basis = sheet.basis * Basis(Vector3.RIGHT, -deg_to_rad(from.y))
	show_sky(t, shown)
	sheet_look.set_shader_parameter("glide_color", color(about.place.first).lerp(color(about.place.last), smoothstep(0.1, 0.9, t / length)))
	sheet_look.set_shader_parameter("moment", t)
	sheet_look.set_shader_parameter("level", shown)
	sheet_look.set_shader_parameter("heard", heard[clampi(int(t * 60), 0, heard.size() - 1)])
	spent = (Time.get_ticks_usec() - began) / 1000.0
