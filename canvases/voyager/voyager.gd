extends Node3D
## The flight of Voyager 2 from the Earth to Neptune, in a minute, behind a display that says where it is.
##
## Every place, distance, speed and date is what NASA gives for the flight (tools/read_voyager.py, tools/make_voyage.py).
## Only the pace, where we look and how wide the view is are ours. Like the other canvases it shows any moment by itself.

const Solar := preload("res://space_time/solar.gd")
const Ride := preload("res://space_time/space_time.gd")
const Hud := preload("res://voyager/hud.gd")
const AU := 1.495978707e8
const SUN := 695700.0
const OUT := 40000.0             # Nothing is drawn further away than this. It is drawn smaller instead.
const RINGED := {"Jupiter": 1, "Saturn": 2, "Uranus": 3, "Neptune": 4}
const DIM := {"Neptune": 0.33, "Uranus": 0.75, "Saturn": 0.85}      # Or their day sides would be plain white.

var length := 0.0
var about := {}                  # voyage.json
var rows: PackedFloat32Array
var wide := 0                    # Columns in a row.
var column := {}
var camera := Camera3D.new()
var stars := MeshInstance3D.new()
var stars_look := ShaderMaterial.new()
var sky_look := ShaderMaterial.new()
var worlds: Array[Dictionary] = []      # name, planet, km, node, looks (materials), spin, axis, near (km away), way
var hud := Hud.new()
var spent := 0.0
var unit := 1000.0               # Kilometers to one of the picture.


func prepare(_song: SongMap = null) -> void:
	about = JSON.parse_string(FileAccess.get_file_as_string("res://voyager/voyage.json"))
	rows = FileAccess.get_file_as_bytes("res://voyager/voyage.bin").to_float32_array()
	length = about.length
	wide = about.columns.size()
	for i in wide:
		column[about.columns[i]] = i
	build()


## A value at a moment.
func value(t: float, name_: String) -> float:
	var at: float = clampf(t, 0.0, length) * about.rate
	var last := rows.size() / wide - 1
	var k := mini(int(at), last - 1)
	var c: int = column[name_]
	return lerpf(rows[k * wide + c], rows[(k + 1) * wide + c], at - k)


func place(t: float, name_: String) -> Vector3:
	# A moon has no place while we are far from its planet. Halfway between none and the first it would stand right before us.
	var at: float = clampf(t, 0.0, length) * about.rate
	var k := mini(int(at), rows.size() / wide - 2)
	var c: int = column[name_ + "0"]
	for row in [k, k + 1]:
		if rows[row * wide + c] == 0.0 and rows[row * wide + c + 1] == 0.0 and rows[row * wide + c + 2] == 0.0:
			return Vector3.ZERO
	return Vector3(value(t, name_ + "0"), value(t, name_ + "1"), value(t, name_ + "2"))


## Days since the launch. The whole days and the rest lie apart in the file, for the sake of the digits.
func days(t: float) -> float:
	var at: float = clampf(t, 0.0, length) * about.rate
	var k := mini(int(at), rows.size() / wide - 2)
	var a: float = float(rows[k * wide]) + float(rows[k * wide + 1])
	var b: float = float(rows[(k + 1) * wide]) + float(rows[(k + 1) * wide + 1])
	return lerpf(a, b, at - k) + 0.5 + float(about.first) - float(about.launch)


func shader(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://space_time/%s.gdshader" % path)
	return m


func picture(name_: String) -> Texture2D:
	return load("res://space_time/surfaces/" + name_)


func build() -> void:
	sky_look = shader("sky")
	sky_look.set_shader_parameter("milky_way", load("res://space_time/sky/milky_way.jpg"))
	sky_look.set_shader_parameter("sun_map", picture("sun.jpg"))
	sky_look.set_shader_parameter("to_equator", Basis(Vector3.RIGHT, deg_to_rad(23.4392911)) * Basis(Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)))
	stars_look = shader("stars")
	stars.mesh = load("res://space_time/sky/stars.res")
	stars.material_override = stars_look
	stars.custom_aabb = AABB(Vector3.ONE * -2, Vector3.ONE * 4)
	stars.sorting_offset = -2000
	stars.scale = Vector3.ONE * OUT * 1.5
	add_child(stars)
	var sky := Sky.new()
	sky.sky_material = sky_look
	var world := Environment.new()
	world.background_mode = Environment.BG_SKY
	world.sky = sky
	world.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	world.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	world.tonemap_mode = Environment.TONE_MAPPER_ACES
	world.tonemap_white = 5.0
	var holder := WorldEnvironment.new()
	holder.environment = world
	add_child(holder)
	camera.near = 0.5
	camera.far = OUT * 3
	add_child(camera)
	camera.make_current()
	for name_: String in about.planets:
		make_world(name_, name_)
	for name_: String in about.moons:
		make_world(name_, about.moons[name_])
	var layer := CanvasLayer.new()
	add_child(layer)
	hud.voyage = self
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(hud)


func make_world(name_: String, planet: String) -> void:
	var km := 0.0
	var spin := 1.0
	if name_ == planet:
		var i := Solar.BODIES.find_custom(func(b): return b[0] == name_)
		km = Solar.BODIES[i][2]
		spin = Solar.BODIES[i][4]
	else:
		var moons: Array = Solar.MOONS[planet]
		km = moons[moons.find_custom(func(m): return m[0] == name_)][3]
	var its: Array = Solar.LOOKS.get(name_, [name_.to_lower(), Color(1.1, 1.1, 1.1), 0.8, Color(0, 0, 0, 0)])
	var look := shader("world")
	look.set_shader_parameter("surface", picture(its[0] + ".jpg"))
	look.set_shader_parameter("tint", Vector3(its[1].r, its[1].g, its[1].b) * DIM.get(name_, 1.0))
	look.set_shader_parameter("rough", its[2])
	look.set_shader_parameter("plain", Solar.PLAIN.get(name_, Vector4.ZERO))
	var air: Color = its[3]
	var thick := Vector4(air.r, air.g, air.b, air.a)
	look.set_shader_parameter("air", thick)
	var ball := SphereMesh.new()
	ball.radius = 1
	ball.height = 2
	ball.radial_segments = 256 if name_ == planet else 96
	ball.rings = 128 if name_ == planet else 48
	var node := MeshInstance3D.new()
	node.mesh = ball
	node.material_override = look
	add_child(node)
	var looks: Array[ShaderMaterial] = [look]
	if name_ == "Earth":
		look.set_shader_parameter("earth", true)
		look.set_shader_parameter("clouds", picture("clouds.jpg"))
		look.set_shader_parameter("night", picture("earth_night.jpg"))
	if air.a > 0.05:
		var shell := MeshInstance3D.new()
		var larger: SphereMesh = ball.duplicate()
		larger.radius = 1.08
		larger.height = 2.16
		shell.mesh = larger
		looks.append(shader("air"))
		looks[-1].set_shader_parameter("air", thick)
		shell.material_override = looks[-1]
		node.add_child(shell)
	if RINGED.has(name_):
		var ring := MeshInstance3D.new()
		ring.mesh = Ride.ring_mesh(1.15, Solar.RINGS[name_] * 1.03)
		if name_ == "Saturn":
			look.set_shader_parameter("ringed", true)
			look.set_shader_parameter("rings", picture("saturn_rings.png"))
			looks.append(shader("saturn_rings"))
			looks[-1].set_shader_parameter("strip", picture("saturn_rings.png"))
			looks[-1].set_shader_parameter("through", 0.0)
			looks[-1].set_shader_parameter("struck", 0.0)
		else:
			looks.append(shader("ring"))
			looks[-1].set_shader_parameter("planet", RINGED[name_])
			looks[-1].set_shader_parameter("color", Color(0.46, 0.44, 0.43))
		ring.material_override = looks[-1]
		node.add_child(ring)
	var pole := Solar.pole_of(Solar.POLES.get(name_, Solar.POLES[planet]))
	worlds.append({name = name_, planet = planet, km = km, node = node, looks = looks, spin = spin, axis = Solar.upright(pole), near = 0.0, way = Vector3.ZERO})


# ---------------------------------------------------------------- every frame

func show_at(t: float) -> void:
	var began := Time.get_ticks_usec()
	var look := place(t, "look")
	camera.basis = Basis.looking_at(look, place(t, "up"))
	camera.fov = value(t, "view")
	var shown := smoothstep(0.0, 1.2, t) * (1.0 - smoothstep(length - 1.1, length - 0.1, t))
	show_sky(t, shown)
	hud.show_at(t, shown)
	spent = (Time.get_ticks_usec() - began) / 1000.0


## The Sun, the stars, the planets and their moons as they are at a moment.
func show_sky(t: float, shown: float) -> void:
	var to_sun := -place(t, "at").normalized()
	var size := maxf(asin(SUN / AU / value(t, "sun")), 0.0008)
	for m: ShaderMaterial in [sky_look, stars_look]:
		m.set_shader_parameter("sun", to_sun)
		m.set_shader_parameter("sun_size", size)
		m.set_shader_parameter("level", shown)
	sky_look.set_shader_parameter("sun_level", shown)
	for w in worlds:
		var there := place(t, w.name)
		w.near = there.length()
		w.node.visible = false
		if w.near < 1.0:                   # A moon that we are not near enough to.
			continue
		w.way = there / w.near
		var away: float = minf(w.near / unit, OUT)
		var large: float = w.km / w.near * away
		if w.km / w.near < 0.0002:
			continue
		w.node.visible = true
		var axis: Basis = w.axis
		w.node.transform = Transform3D(axis * Basis.from_scale(Vector3.ONE * large), w.way * away)
		var turned := 0.0
		if w.name == w.planet:         # It turns as fast as it truly did while we go by, and slower further off, where days go by in a moment.
			turned = TAU / w.spin * passing(w.name) * tanh(value(t, "near-" + w.name) * 0.7) / 0.7
		else:                          # A moon keeps the middle of its map towards its planet.
			var to: Vector3 = axis.inverse() * (place(t, w.planet) - there)
			turned = atan2(to.x, to.z)
		for m: ShaderMaterial in w.looks:
			m.set_shader_parameter("to_sun", to_sun)
			m.set_shader_parameter("turned", fposmod(turned, TAU))
			m.set_shader_parameter("level", shown * (1.5 if m.shader.resource_path.ends_with("saturn_rings.gdshader") else 1.0))      # Theirs are dimmed for the ride.
			m.set_shader_parameter("size", large)


## Days it takes to go by a planet.
func passing(name_: String) -> float:
	return about.takes[about.planets.find(name_)]
