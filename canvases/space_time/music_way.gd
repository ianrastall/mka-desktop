extends MeshInstance3D
## The music, painted on the ground along the way we shall go. What sounds now lights up LEAD beats ahead of us and lies still there,
## so that we ride over it, and over the line of each beat on a beat. mix/make_orb_ride.py writes what this reads.
##
## The strip is laid out from ROWS places on our way (row 0 of the picture `path`: place, and which way is right; row 1: how the ground lies
## there, and which beat of the music was painted on it). music_way.gdshader does the rest.

const Theremin := preload("res://theremin/theremin.gd")
const LEAD := 6.0                # Beats.
const BEYOND := 1.5              # Seconds of our way that are drawn beyond where the music is painted.
const ROWS := 160
const BEHIND := 8
const KEPT := 14                 # Beats in the textures.

var ride: Node3D                 # space_time.gd
var look := ShaderMaterial.new()
var about := {}
var beats: PackedFloat64Array    # Which beat we are at, `rate` times a second.
var files := {}
var windows := {}
var path: ImageTexture


func open(folder: String, its_ride: Node3D) -> void:
	ride = its_ride
	about = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("way.json")))
	beats = PackedFloat64Array(about.beats)
	look.shader = load("res://space_time/music_way.gdshader")
	for it: Array in [["sheet", int(about.fine) * 8, int(about.per_beat), int(about.fine), Image.FORMAT_RGBAH], ["near", int(about.lanes) * 16, 4, int(about.lanes), Image.FORMAT_RGBAF], ["high", int(about.lanes) * 16, 4, int(about.lanes), Image.FORMAT_RGBAF]]:
		files[it[0]] = {bytes = FileAccess.get_file_as_bytes(folder.path_join(it[0] + ".bin")), long_ = it[1], each = it[2], across = it[3], kind = it[4]}
		windows[it[0]] = ImageTexture.create_from_image(part(it[0], 0))
		look.set_shader_parameter(it[0] + "_lines", windows[it[0]])
	path = ImageTexture.create_from_image(Image.create_empty(ROWS, 2, false, Image.FORMAT_RGBAF))
	look.set_shader_parameter("path", path)
	look.set_shader_parameter("kept", float(KEPT))
	look.set_shader_parameter("lanes", float(about.lanes))
	look.set_shader_parameter("start", ride.solar.start)
	look.set_shader_parameter("glow_color", Vector3(about.glow[0], about.glow[1], about.glow[2]))
	look.render_priority = 2          # Over the rings of Saturn too.
	mesh = strip()
	material_override = look
	custom_aabb = AABB(Vector3.ONE * -4e5, Vector3.ONE * 8e5)
	sorting_offset = 1000
	ride.add_child(self)


func part(name_: String, first: int) -> Image:
	var f: Dictionary = files[name_]
	return Theremin.cut(f.bytes, first * f.each, KEPT * f.each, f.across, f.kind, f.long_)


## x goes from 0 at us to 1 at the end, z from -1 at the left to 1 at the right.
static func strip() -> ArrayMesh:
	const ALONG := 720
	const ACROSS := 128
	var places := PackedVector3Array()
	var order := PackedInt32Array()
	for k in ALONG + 1:
		for i in ACROSS + 1:
			places.append(Vector3(pow(k / float(ALONG), 1.25), 0, i * 2.0 / ACROSS - 1.0))
	for k in ALONG:
		for i in ACROSS:
			var a := k * (ACROSS + 1) + i
			order.append_array([a, a + ACROSS + 1, a + 1, a + 1, a + ACROSS + 1, a + ACROSS + 2])
	return load("res://space_time/space_time.gd").mesh_of(places, order)


## A color at a moment, from a list with looks_rate of them a second.
func color(list: Array, t: float) -> Vector3:
	var x: float = clampf(t * about.looks_rate, 0.0, list.size() - 1.001)
	var a: Array = list[int(x)]
	var b: Array = list[int(x) + 1]
	return Vector3(a[0], a[1], a[2]).lerp(Vector3(b[0], b[1], b[2]), x - int(x))


func beat_at(t: float) -> float:
	var x: float = clampf(t * about.rate, 0.0, beats.size() - 1.001)
	return lerpf(beats[int(x)], beats[int(x) + 1], x - int(x)) + minf(t, 0.0) * 2.0


func show_at(t: float, us: Vector2, level: float, wells: PackedVector4Array, many: int) -> void:
	var flight: RefCounted = ride.flight
	var solar: RefCounted = ride.solar
	var now := beat_at(t)
	var first := floori(now / 4.0) * 4 - BEHIND
	var span := LEAD * (beat_at(t + 1.0) - now) ** -1.0 + BEYOND
	var x := flight.at_x(t) as float
	var z := flight.at_z(t) as float
	var here: float = solar.fall(x, z)
	var rows := PackedFloat32Array()
	var lies := PackedFloat32Array()
	for k in ROWS:
		var at := t + span * k / (ROWS - 1.0)
		var ax: float = flight.at_x(at)
		var az: float = flight.at_z(at)
		var way := Vector2(flight.at_x(at + 0.15) - flight.at_x(at - 0.15), flight.at_z(at + 0.15) - flight.at_z(at - 0.15)).normalized()
		rows.append_array([ax - x, az - z, -way.y, way.x])
		var rings: float = ride.over_rings(at)
		lies.append_array([flight.height(at) + solar.fall(ax, az) - here if rings > 0.0 else 0.0, rings, beat_at(at) - LEAD - first, 0.0])
	rows.append_array(lies)
	path.update(Image.create_from_data(ROWS, 2, false, Image.FORMAT_RGBAF, rows.to_byte_array()))
	for name_: String in files:
		windows[name_].update(part(name_, first))
	position = Vector3(us.x, 0, us.y)
	look.set_shader_parameter("us", us)
	look.set_shader_parameter("wells", wells)
	look.set_shader_parameter("well_count", many)
	look.set_shader_parameter("from_sun", Vector2(x - solar.sun_x, z - solar.sun_z))
	look.set_shader_parameter("sun_far", solar.from_sun(x, z))
	look.set_shader_parameter("now", now - first)
	look.set_shader_parameter("beat_long", 1.0 / maxf(beat_at(t + 0.5) - beat_at(t - 0.5), 0.1))
	look.set_shader_parameter("level", level * (1.0 + 1.2 * ride.over_rings(t)))      # The rings are bright themselves.
	var kinds := PackedVector3Array()
	for list: Array in about.lights:
		kinds.append(color(list, t))
	look.set_shader_parameter("kinds", kinds)
	look.set_shader_parameter("line_color", color(about.line, t))
