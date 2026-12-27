extends Node3D
## The Tube City canvas: a tube 1,600 meters across that is lit in sections, one round chamber for each measure, inside a larger one.
## It is the look and the ride of the Rush video, drawn live from a song's map. ride.gd works out what happens, the shaders draw it.
##
## prepare() is given a song's map once. show_at() then draws any moment of the song. The picture depends on the map and the time
## alone, never on the frame before.

const Ride := preload("res://tube_city/ride.gd")
const Looks := preload("res://tube_city/looks.gd")

const PITCH := TAU / 100.0        # A lane, as an angle.
const BORE := 800.0
const SEEN := 24500.0             # How far down the tube is seen.
const ROW := 50.0                 # The mesh lies still in the tube, in steps of so many meters,
const STEP := 250.0               # and is moved on by so many at a time.
const RINGS := 12
const OPEN := 0.6                 # The share of a frame that it is exposed for, as in the video.

var map: SongMap
var ride: Ride
var spent := 0.0                  # Milliseconds of script for the last moment shown.
var now := {}                     # What ride.at() said for it.
var camera := Camera3D.new()
var world := Environment.new()
var tube := ShaderMaterial.new()
var hall := ShaderMaterial.new()
var truss := ShaderMaterial.new()
var bars: ColorRect
var heights: Image
var heights_picture: ImageTexture
var banded := false


## The ride takes about a second to work out. It touches nothing on the screen, so another thread may do it.
static func plan(song: SongMap) -> Dictionary:
	return {ride = Ride.new(song)}


func prepare(song: SongMap, planned := {}) -> void:
	map = song
	ride = (planned if planned else plan(song)).ride
	world.background_mode = Environment.BG_COLOR
	world.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	world.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	world.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var holder := WorldEnvironment.new()
	holder.environment = world
	add_child(holder)
	camera.near = 1.0
	camera.far = SEEN
	add_child(camera)
	camera.make_current()
	put(tube, "tube", grid(200, int((SEEN + 4 * STEP) / ROW), ROW))
	put(hall, "hall", grid(200, int((SEEN + 4 * STEP) / STEP), STEP))
	put(truss, "truss", ring_mesh())

	var table := ImageTexture.create_from_image(ride.table)
	var tones := PackedVector3Array()
	var walls := Vector4.ZERO
	var looks: Array = ride.city.looks
	for k in 4:
		var l: Dictionary = looks[mini(k, looks.size() - 1)]
		walls[k] = maxi(0, Looks.WALLS.find(l.get("wall", "")))
		for c: Array in l.tones:
			tones.append(Vector3(c[0], c[1], c[2]))
		tones.append(Vector3.ZERO)
	for m: ShaderMaterial in [tube, hall, truss]:
		m.set_shader_parameter("table", table)
		m.set_shader_parameter("tones", tones)
		m.set_shader_parameter("walls", walls)
	if map.bars.size() >= SongMap.BARS:
		show_bars()


func put(look: ShaderMaterial, name_: String, mesh: ArrayMesh) -> void:
	look.shader = load("res://tube_city/%s.gdshader" % name_)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = look
	node.custom_aabb = AABB(Vector3.ONE * -3e4, Vector3.ONE * 6e4)      # The shader puts it round us.
	add_child(node)


## Round the tube once and along it: lane, meters.
static func grid(across: int, rows: int, long: float) -> ArrayMesh:
	var places := PackedVector3Array()
	var order := PackedInt32Array()
	for r in rows + 1:
		for c in across + 1:
			places.append(Vector3(c * 100.0 / across - 0.5, r * long, 0))
	for r in rows:
		for c in across:
			var a := r * (across + 1) + c
			var b := a + across + 1
			order.append_array([a, a + 1, b, a + 1, b + 1, b])
	return mesh_of(places, order)


## Each ring has six sides. They are drawn in this order: truss.gdshader says which is which.
static func ring_mesh() -> ArrayMesh:
	var places := PackedVector3Array()
	var order := PackedInt32Array()
	for k in RINGS * 6:
		var first := places.size()
		for c in 201:
			places.append(Vector3(c * 0.5 - 0.5, 0, k))
			places.append(Vector3(c * 0.5 - 0.5, 1, k))
		for c in 200:
			var a := first + c * 2
			order.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	return mesh_of(places, order)


static func mesh_of(places: PackedVector3Array, order: PackedInt32Array) -> ArrayMesh:
	var parts := []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = places
	parts[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	return mesh


func show_bars() -> void:
	var over := CanvasLayer.new()
	add_child(over)
	bars = ColorRect.new()
	bars.anchor_top = 0.5
	bars.anchor_right = 1.0
	bars.anchor_bottom = 1.0
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var look := ShaderMaterial.new()
	look.shader = load("res://tube_city/bars.gdshader")
	heights = Image.create_empty(SongMap.BARS, 1, false, Image.FORMAT_R8)
	heights_picture = ImageTexture.create_from_image(heights)
	look.set_shader_parameter("heights", heights_picture)
	bars.material = look
	over.add_child(bars)


func _enter_tree() -> void:
	banded = get_viewport().use_debanding
	get_viewport().use_debanding = true          # The dark walls would show steps.


func _exit_tree() -> void:
	get_viewport().use_debanding = banded


# ---------------------------------------------------------------- every frame

static func radial(lane: float) -> Vector2:
	return Vector2(sin(lane * PITCH), -cos(lane * PITCH))


## One long bend after another. city.gdshaderinc has the same.
static func bend_at(come: float) -> Vector2:
	var k := floorf(come / 90000.0)
	var a := Vector2(cos(k * 1.7 + 0.6), 0.62 * sin(k * 1.7 + 0.6)).normalized()
	var g := smoothstep(0.0, 1.0, (come - 41000.0) / 26000.0)
	return a * 1700.0 * pow(sin(PI * (come / 90000.0 - k)), 4) * g


func show_at(t: float) -> void:
	var began := Time.get_ticks_usec()
	now = ride.at(t)
	var come: float = now.far + Ride.BEFORE
	var under := radial(now.lane)
	var eye: Vector2 = under * (BORE * (1.0 + now.grow) - 2.4 - now.height) + bend_at(come)

	# We look along the bend and into our turn round the tube, 11 degrees up, and lean into it a little.
	var slope := (bend_at(come + 10.0) - bend_at(come - 10.0)) / 20.0
	var side := Vector2(cos(now.lane * PITCH), sin(now.lane * PITCH))
	var flat := slope + side * float(now.turn)
	var ahead := Vector3(flat.x, flat.y, -1).normalized()
	var right := ahead.cross(Vector3(-under.x, -under.y, 0)).normalized()
	var up := right.cross(ahead)
	var stand := Basis(right, up, -ahead).rotated(ahead, 0.5 * now.turn)
	stand = stand * Basis(Vector3.RIGHT, 0.191986)
	camera.transform = Transform3D(stand, Vector3.ZERO)
	camera.fov = rad_to_deg(2.0 * atan(1.0 / (now.lens * 1.37638192)))

	var dim: float = now.fade * now.air * maxf(now.wall, 0.5 * now.outer)
	var blue := clampf(0.25 + 0.5 * now.outer, 0.0, 1.0)
	world.background_color = Color(0.15 * dim, lerpf(0.19, 0.26, blue) * dim, lerpf(0.25, 0.40, blue) * dim)

	var from: float = now.far + Ride.LEAD
	var count := come / 440.0
	var given := {
		cell = int(from / Ride.CELL), in_cell = fposmod(from, Ride.CELL), eye = eye, lane_here = now.lane,
		bend_whole = floorf(come / 90000.0), bend_part = fposmod(come / 90000.0, 1.0), come = come,
		slab_row = fposmod(floorf(come / 200.0), 4096.0), slab_part = fposmod(come, 200.0), tile_row = fposmod(come * 1.591549, 1024.0),
		count_whole = fposmod(floorf(count), 4096.0), count_part = fposmod(count, 1.0),
		smear = now.speed * Ride.FIRST / 60.0 * OPEN / 2.0,
		phase = fposmod(now.phase, 1024.0), home = now.look, amb_ = now.amb, lamp_ = now.lamp, ring_ = now.ring, strip_ = now.strip,
		air_ = now.air, alone = now.alone, border_ = now.border, rate = now.rate, power_before = now.before, power_wall = now.wall,
		power_road = now.road, power_outer = now.outer, front = now.front, opening_ = now.opening, runner = now.runner, glow_ = now.glow,
		hit = now.hit, flood = now.flood, flood_tone = now.flood_tone, shots = now.shots, sweeps = now.sweeps, notes = now.notes,
		grow = now.grow, crunch = now.crunch, heat = now.heat, mood = now.tint, fade = now.fade}
	for m: ShaderMaterial in [tube, hall, truss]:
		for key: String in given:
			m.set_shader_parameter(key, given[key])
	var first := -fposmod(come, STEP) - STEP
	tube.set_shader_parameter("first", first)
	hall.set_shader_parameter("first", first)
	tube.set_shader_parameter("ripple_at", fposmod(come, TAU))
	hall.set_shader_parameter("ripple_at", fposmod(come, 12.0))
	truss.set_shader_parameter("rings", rings_at(now.far))
	if bars:
		show_heights(t)
	spent = (Time.get_ticks_usec() - began) / 1000.0


## The trusses in sight, the furthest first.
func rings_at(far: float) -> PackedVector4Array:
	var out := PackedVector4Array()
	var i := ride.trusses_at.bsearch(far - 60.0)
	while i < ride.trusses_at.size() and ride.trusses_at[i] < far + 23500.0 and out.size() < RINGS:
		out.append(Vector4(ride.trusses_at[i] - far, ride.trusses[i].y, 1, 0))
		i += 1
	out.reverse()
	while out.size() < RINGS:
		out.append(Vector4.ZERO)
	return out


func show_heights(t: float) -> void:
	const MANY := SongMap.BARS
	var last := map.bars.size() / MANY - 1
	var at := clampf(t * SongMap.BAR_RATE, 0.0, last)
	var low := int(at) * MANY
	var high := mini(int(at) + 1, last) * MANY
	var row := PackedByteArray()
	row.resize(MANY)
	for k in MANY:
		row[k] = int(lerpf(map.bars[low + k], map.bars[high + k], at - int(at)))
	heights.set_data(MANY, 1, false, Image.FORMAT_R8, row)
	heights_picture.update(heights)
	(bars.material as ShaderMaterial).set_shader_parameter("shown", now.fade)
