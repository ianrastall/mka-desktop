extends Node3D
## The Space-time canvas: a ship on a joyride through the solar system, from its outer edge in towards the Sun, seen from its nose.
## It dives into the well of each world, is thrown out by it and turns over in the air.
##
## prepare() is given a song's map once. show_at() then draws any moment of the song. The picture
## depends on the map and the time alone, never on the frame before.

const Flight := preload("res://space_time/flight.gd")
const Land := preload("res://space_time/land.gd")
const Solar := preload("res://space_time/solar.gd")

const SCALE := Flight.SCALE   # How much larger than it is worked out everything is.
const EYES := 170.0           # Height of the eyes above the sheet.
const GRID := 7680.0         # The picture is counted from a corner this far apart, so that a long way loses no fineness.
const WELLS := 64            # As many as sheet.gdshader takes.
const VIEW := 24000.0 * SCALE        # How far the sheet is seen.
const FAR := 90000.0 * SCALE         # How far a world is seen.
const ROWS := 15             # Rows of lit squares a second,
const KEPT := 64             # how many are in sight,
const PAST := 26             # and how many of those have been heard. lights.gdshaderinc has the same numbers.
const AHEAD := 272.0         # Which way we look, in degrees along the plane of the planets: where the Sun stands on 24 December, before the middle of the Milky Way.
const DAY := 70.0            # Seconds in which the Earth turns once.
const RINGED := ["Jupiter", "Saturn", "Uranus", "Neptune"]

var map: SongMap
var flight: Flight
var solar: Solar
var zero_x := 0.0            # That corner. Places on the sheet are counted from here while a moment is drawn.
var zero_z := 0.0
var silent := Vector2.ZERO   # A stretch of sound to leave out, to measure what it adds to the picture.
var spent := 0.0             # Milliseconds of script for the last moment shown.

var camera := Camera3D.new()
var sheet := MeshInstance3D.new()
var sheet_look := ShaderMaterial.new()
var sky_look := ShaderMaterial.new()
var rock_look := ShaderMaterial.new()
var dust_look := ShaderMaterial.new()
var stars := MeshInstance3D.new()
var stars_look := ShaderMaterial.new()
var worlds: Array[Dictionary] = []      # it (from solar.gd), node, look, air, ring, belts
var patches: Array[MultiMeshInstance3D] = []
var comet := MultiMesh.new()
var comet_look := ShaderMaterial.new()
var comets: Array[Dictionary] = []      # time, side: when one flies beside us
var rows := PackedByteArray()           # The sound in rows of 17: the lanes, and a big moment in the last one.
var sound_picture: ImageTexture
var loudness := PackedFloat32Array()
var colors: Array[Color] = []           # Of each section
var unit := 0.0                         # How many astronomical units one of ours is, on the whole.
var fastest := 1.0


func prepare(song: SongMap) -> void:
	map = song
	flight = Flight.new(map)
	solar = Solar.new(flight)
	color_sections()
	lay_out_sound()
	choose_comets()
	build()
	take_measure()


# ---------------------------------------------------------------- once for each song

func color_sections() -> void:
	# Each kind of section has a color of its own, so a part that returns is recognised.
	var kinds := []
	for s in map.sections:
		if not kinds.has(s.alike):
			kinds.append(s.alike)
	for s in map.sections:
		var hue: float = lerpf(0.61, 0.50, s.level / 0.5) if s.level < 0.5 else lerpf(0.50, 0.92, (s.level - 0.5) / 0.5)
		hue += (kinds.find(s.alike) % 4) * 0.05
		colors.append(Color.from_hsv(fposmod(hue, 1.0), 0.88, 1.0))


func lay_out_sound() -> void:
	const L := SongMap.LANES
	var each := SongMap.RATE / ROWS
	var given := map.sound.size() / L
	var many := int(map.length * ROWS) + ROWS
	rows.resize(many * (L + 1))
	loudness.resize(many)
	for i in many:
		var sum := 0.0
		for lane in L:
			var most := 0
			for k in range(i * each, mini((i + 1) * each, given)):
				most = maxi(most, map.sound[k * L + lane])
			rows[i * (L + 1) + lane] = most
			sum += most
		loudness[i] = sum / L / 255
	for b in map.big:
		var i := int(b.time * ROWS)
		for k in 2:
			if i + k < many:
				rows[(i + k) * (L + 1) + L] = int(255 * clampf(b.strength, 0.5, 1.0))
	sound_picture = ImageTexture.create_from_image(Image.create_empty(L + 1, KEPT, false, Image.FORMAT_R8))


## A comet falls towards the Sun faster than we do. One overtakes us in some of the flights, where something new begins.
func choose_comets() -> void:
	var last := -60.0
	for i in range(1, flight.flights.size() - 1):
		var f := flight.flights[i]
		if f.to - f.from > 4.0 and f.full > 0.5 and f.from - last > 55 and f.from < flight.sun_time:
			comets.append({time = f.from + 1.5, side = -signf(flight.legs[i - 1].sense), flight = i})
			last = f.from


func shader(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://space_time/%s.gdshader" % path)
	return m


func picture(name_: String) -> Texture2D:
	return load("res://space_time/surfaces/" + name_)


func build() -> void:
	sheet_look = shader("sheet")
	sky_look = shader("sky")
	rock_look = shader("rock")
	dust_look = shader("dust")
	comet_look = shader("comet")
	sheet.mesh = disc()
	sheet.custom_aabb = AABB(Vector3.ONE * -4e5, Vector3.ONE * 8e5)
	sheet.material_override = sheet_look
	sheet.sorting_offset = -1000
	add_child(sheet)
	sheet_look.set_shader_parameter("start", solar.start)

	stars_look = shader("stars")
	stars.mesh = load("res://space_time/sky/stars.res")
	stars.material_override = stars_look
	stars.basis = Basis(Vector3.UP, -deg_to_rad(AHEAD)).scaled(Vector3.ONE * 150000 * SCALE)
	stars.custom_aabb = AABB(Vector3.ONE * -2, Vector3.ONE * 4)
	stars.sorting_offset = -2000          # Behind everything.
	add_child(stars)
	# The stars lie as tools/make_sky.gd says; the map of the Milky Way is laid out from the Earth's equator.
	var plane_of_orbit := Basis(Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0))
	var turn := Basis(Vector3.RIGHT, deg_to_rad(23.4392911)) * plane_of_orbit * Basis(Vector3.UP, deg_to_rad(AHEAD))
	sky_look.set_shader_parameter("to_equator", turn)
	sky_look.set_shader_parameter("milky_way", load("res://space_time/sky/milky_way.jpg"))
	sky_look.set_shader_parameter("sun_map", picture("sun.jpg"))

	var sky := Sky.new()
	sky.sky_material = sky_look
	var world := Environment.new()
	world.background_mode = Environment.BG_SKY
	world.sky = sky
	world.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	world.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	world.tonemap_mode = Environment.TONE_MAPPER_ACES
	world.tonemap_white = 5.0
	world.glow_enabled = true
	world.glow_intensity = 0.6
	world.glow_strength = 1.0
	world.glow_bloom = 0.02
	world.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	world.glow_hdr_threshold = 0.85
	var holder := WorldEnvironment.new()
	holder.environment = world
	add_child(holder)

	camera.near = 3.0
	camera.far = 200000 * SCALE
	add_child(camera)
	camera.make_current()

	for it in solar.worlds:
		make_world(it)
	var met := {}                   # The visits before, by name.
	for w in worlds:
		w.after = -1e6
		w.until = 1e6
		if w.it.name and met.has(w.it.name):
			var first: Dictionary = met[w.it.name]
			if w.it.from - first.it.to < 150:
				first.until = (first.it.to + w.it.from) / 2
				w.after = first.until
		if w.it.name:
			met[w.it.name] = w
	make_rocks()
	make_dust()
	comet.transform_format = MultiMesh.TRANSFORM_3D
	comet.use_colors = true
	comet.use_custom_data = true
	comet.mesh = tail()
	comet.instance_count = 3
	comet.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	var node := MultiMeshInstance3D.new()
	node.multimesh = comet
	node.material_override = comet_look
	add_child(node)


## The sheet: a disc round us, finer the nearer it is.
static func disc() -> ArrayMesh:
	const ROUND := 360
	const OUT := 230
	var places := PackedVector3Array()
	var order := PackedInt32Array()
	places.append(Vector3.ZERO)
	for k in OUT:
		var r := 8.0 * pow(18000.0, k / (OUT - 1.0))
		for i in ROUND:
			var a := (i + 0.5 * (k % 2)) * TAU / ROUND
			places.append(Vector3(sin(a) * r, 0, cos(a) * r))
	for i in ROUND:
		order.append_array([0, 1 + i, 1 + (i + 1) % ROUND])
	for k in OUT - 1:
		for i in ROUND:
			var a := 1 + k * ROUND + i
			var b := 1 + k * ROUND + (i + 1) % ROUND
			var c := a + ROUND
			var d := b + ROUND
			order.append_array([a, c, b, b, c, d] if k % 2 == 0 else [a, c, d, a, d, b])
	return mesh_of(places, order)


static func mesh_of(places: PackedVector3Array, order: PackedInt32Array, normals := PackedVector3Array()) -> ArrayMesh:
	var parts := []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = places
	parts[Mesh.ARRAY_INDEX] = order
	if normals:
		parts[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	return mesh


## A flat strip from its head at z = 0 to the end of its tail at z = 1.
static func tail() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		for x in 2:
			tool.set_uv(Vector2(x, i / 8.0))
			tool.add_vertex(Vector3(x * 2 - 1, 0, i / 8.0))
	for i in 8:
		for k in [0, 1, 2, 1, 3, 2]:
			tool.add_index(i * 2 + k)
	return tool.commit()


## A flat ring round a planet, in radii of the planet, fine enough that its edge is round from close by.
static func ring_mesh(inner: float, outer: float) -> ArrayMesh:
	const N := 720
	const ACROSS := 4
	var places := PackedVector3Array()
	var order := PackedInt32Array()
	for i in N:
		for k in ACROSS + 1:
			places.append(Vector3(cos(i * TAU / N), 0, sin(i * TAU / N)) * lerpf(inner, outer, k / float(ACROSS)))
	for i in N:
		for k in ACROSS:
			var a := i * (ACROSS + 1) + k
			var b := ((i + 1) % N) * (ACROSS + 1) + k
			order.append_array([a, a + 1, b, a + 1, b + 1, b])
	return mesh_of(places, order)


## A ball of rock with craters in it.
static func rock_mesh(seed_: int) -> ArrayMesh:
	const ROUND := 26
	const UP := 14
	var rough := FastNoiseLite.new()
	rough.seed = seed_
	rough.frequency = 0.9
	rough.fractal_octaves = 3
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_
	var craters: Array[Vector4] = []
	for i in 9:
		var c := Vector3(dice.randfn(), dice.randfn(), dice.randfn()).normalized()
		craters.append(Vector4(c.x, c.y, c.z, dice.randf_range(0.25, 0.7)))
	var places := PackedVector3Array()
	var order := PackedInt32Array()
	for k in UP + 1:
		for i in ROUND + 1:
			var lat := PI * k / UP
			var p := Vector3(sin(lat) * sin(i * TAU / ROUND), cos(lat), sin(lat) * cos(i * TAU / ROUND))
			var r := 1.0 + rough.get_noise_3dv(p) * 0.42
			for c in craters:
				var d := p.distance_to(Vector3(c.x, c.y, c.z)) / c.w
				r -= c.w * (0.20 * maxf(0, 1 - d * d) - 0.07 * exp(-pow((d - 1) * 4, 2)))
			places.append(p * r)
	for k in UP:
		for i in ROUND:
			var a := k * (ROUND + 1) + i
			order.append_array([a, a + 1, a + ROUND + 1, a + 1, a + ROUND + 2, a + ROUND + 1])
	var normals := PackedVector3Array()
	normals.resize(places.size())
	for i in range(0, order.size(), 3):
		var n := (places[order[i + 2]] - places[order[i]]).cross(places[order[i + 1]] - places[order[i]])
		for k in 3:
			normals[order[i + k]] += n
	for k in UP + 1:                   # The first and the last of each round are one place.
		var both := normals[k * (ROUND + 1)] + normals[k * (ROUND + 1) + ROUND]
		normals[k * (ROUND + 1)] = both
		normals[k * (ROUND + 1) + ROUND] = both
	for i in normals.size():
		normals[i] = normals[i].normalized() if normals[i].length() > 1e-9 else places[i].normalized()
		if normals[i].dot(places[i]) < 0:
			normals[i] = -normals[i]
	return mesh_of(places, order, normals)


func make_rocks() -> void:
	var kinds: Array[ArrayMesh] = []
	for i in 4:
		kinds.append(rock_mesh(i + 1))
	for n in solar.patches.size():
		var patch := solar.patches[n]
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_colors = true
		m.mesh = kinds[n % kinds.size()]
		m.instance_count = patch.places.size()
		for i in patch.places.size():
			m.set_instance_transform(i, patch.places[i])
			m.set_instance_color(i, patch.colors[i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = m
		node.material_override = rock_look
		node.visible = false
		patches.append(node)
		add_child(node)


func make_dust() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_custom_data = true
	var strip := QuadMesh.new()
	strip.orientation = PlaneMesh.FACE_Y
	strip.size = Vector2.ONE
	m.mesh = strip
	m.instance_count = 700
	for i in m.instance_count:
		m.set_instance_transform(i, Transform3D.IDENTITY)
		m.set_instance_custom_data(i, Color(dice.randf(), dice.randf(), dice.randf(), pow(dice.randf(), 2) + 0.15))
	m.custom_aabb = AABB(Vector3.ONE * -1e6, Vector3.ONE * 2e6)
	var node := MultiMeshInstance3D.new()
	node.multimesh = m
	node.material_override = dust_look
	add_child(node)


func make_world(it: Dictionary) -> void:
	var look := shader("world")
	look.set_shader_parameter("surface", picture(it.look[0] + ".jpg"))
	look.set_shader_parameter("tint", Vector3(it.look[1].r, it.look[1].g, it.look[1].b))
	look.set_shader_parameter("rough", it.look[2])
	look.set_shader_parameter("rugged", it.rugged)
	look.set_shader_parameter("seed", it.seed)
	var air: Color = it.look[3]
	var thick := Vector4(air.r, air.g, air.b, air.a)
	look.set_shader_parameter("air", thick)
	var ball := SphereMesh.new()
	ball.radius = 1
	ball.height = 2
	ball.radial_segments = 160 if it.name else 96
	ball.rings = 80 if it.name else 48
	var node := MeshInstance3D.new()
	node.mesh = ball
	node.material_override = look
	add_child(node)
	var world := {it = it, node = node, look = look, air = null, ring = null, belts = null}
	if it.name == "Earth":
		look.set_shader_parameter("earth", true)
		look.set_shader_parameter("clouds", picture("clouds.jpg"))
		look.set_shader_parameter("night", picture("earth_night.jpg"))
	if air.a > 0.05:
		var shell := MeshInstance3D.new()
		var wide: SphereMesh = ball.duplicate()
		wide.radius = 1.08
		wide.height = 2.16
		shell.mesh = wide
		world.air = shader("air")
		world.air.set_shader_parameter("air", thick)
		shell.material_override = world.air
		node.add_child(shell)
	if it.rings:
		var ring := MeshInstance3D.new()
		ring.mesh = ring_mesh(1.15, it.rings * 1.03)
		if it.name == "Saturn":
			look.set_shader_parameter("ringed", true)
			look.set_shader_parameter("rings", picture("saturn_rings.png"))
			world.ring = shader("saturn_rings")
			world.ring.set_shader_parameter("strip", picture("saturn_rings.png"))
			world.ring.set_shader_parameter("size", it.size)
		else:
			world.ring = shader("ring")
			world.ring.set_shader_parameter("planet", RINGED.find(it.name) + 1)
			world.ring.set_shader_parameter("color", Color(0.75, 0.72, 0.70))
		ring.material_override = world.ring
		node.add_child(ring)
	if it.name == "Earth":         # The Van Allen belts, round the magnetic poles.
		var belts := MeshInstance3D.new()
		belts.mesh = belt_mesh([2.0, 4.8])
		belts.basis = Basis(Vector3.RIGHT, deg_to_rad(9.4))
		world.belts = shader("belts")
		belts.material_override = world.belts
		node.add_child(belts)
	worlds.append(world)


## The shells that charged particles are held in by a magnet: r = L cos2 of the latitude, in radii of the planet.
static func belt_mesh(shells: Array) -> ArrayMesh:
	const ROUND := 72
	const UP := 48
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in shells.size():
		var far: float = shells[n]
		var most := acos(1.0 / sqrt(far))
		for i in ROUND + 1:
			for k in UP + 1:
				var lat := lerpf(-most, most, k / float(UP))
				var lon := i * TAU / ROUND
				var r := far * cos(lat) * cos(lat)
				tool.set_uv(Vector2(i / float(ROUND), lat / most))
				tool.set_color(Color(n, 0, 0))
				tool.add_vertex(Vector3(sin(lon) * cos(lat), sin(lat), cos(lon) * cos(lat)) * r)
		var first := n * (ROUND + 1) * (UP + 1)
		for i in ROUND:
			for k in UP:
				var a := first + i * (UP + 1) + k
				for v: int in [a, a + 1, a + UP + 1, a + 1, a + UP + 2, a + UP + 1]:
					tool.add_index(v)
	return tool.commit()


# ---------------------------------------------------------------- every frame

func show_at(t: float) -> void:
	var began := Time.get_ticks_usec()
	var x := flight.at_x(t)
	var z := flight.at_z(t)
	zero_x = roundf(x / GRID) * GRID
	zero_z = roundf(z / GRID) * GRID
	var us := Vector2(x - zero_x, z - zero_z)
	var slope := solar.fall(x, z)          # Heights are counted from the slope towards the Sun where we are.
	var shown := smoothstep(-0.5, 3.0, t) * (1 - smoothstep(map.length - 7.0, map.length - 0.3, t))
	var heard := 1.0 - flight.drama.still(t)      # Where there is nothing to hear, nothing lights up.
	var kick := beat(t, "kick", 0.16) * heard
	var snare := beat(t, "snare", 0.13) * heard
	var speed := flight.speed_at(t)
	var full := flight.drama.at(t)            # How full the song is: it dims and lights everything.

	# Where we look: the way we go, into the turn, and at the world we are falling to.
	var i := flight.leg_at(t)
	var way := flight.ahead_at(t + 0.3)        # A pilot looks to where the way leads.
	var up := flight.above_at(t)
	var flat_ := Vector2(way.x, way.z).normalized()
	var away := solar.from_sun(x + flat_.x * 300, z + flat_.y * 300)
	var downhill := (Land.fall(away, solar.start) - slope) / 300
	var look := Vector3(flat_.x, 0, flat_.y) + Vector3.UP * (way.y / maxf(0.2, Vector2(way.x, way.z).length()) * (0.75 if way.y > 0 else 1.0) + downhill)
	look = look.normalized()
	for k in [i - 1, i]:
		if k < 0:
			continue
		var w := flight.legs[k]
		var held := smoothstep(w.from - 3.0, w.from + 2.5, t) * (1 - smoothstep(w.to - 2.6, w.to + 0.8, t))
		if held <= 0:
			continue
		var it := world_of(w.home)
		var to := Vector3(w.x - x, ((it.y if it else -w.depth * 0.5) - flight.height(t)) * 0.45, w.z - z)
		to.y -= to.length() * 0.10             # The ground just ahead, where the squares light up, stays in the picture.
		var off := look.angle_to(to)
		look = look.slerp(to.normalized(), clampf((0.80 if w.sun else 0.36) / maxf(off, 0.05), 0, 0.55) * held).normalized()
	var stunt := flight.stunt_at(t)
	var stand := Basis.looking_at(look, up)
	var eye: Vector3 = Vector3(us.x, flight.height(t) + EYES, us.y) + stand * stunt.beside
	eye.y -= landed(t)
	camera.transform = Transform3D(stand * stunt.turn, eye)
	camera.fov = lerpf(60, 84, smoothstep(500, 2100, speed / SCALE)) + 1.1 * kick * shown * lerpf(0.3, 1.3, full)

	# The sheet.
	sheet.position = Vector3(us.x, 0, us.y)
	var wells := wells_near(x, z, i)
	sheet_look.set_shader_parameter("well_count", wells.size())
	wells.resize(WELLS)
	sheet_look.set_shader_parameter("wells", wells)
	sheet_look.set_shader_parameter("from_sun", Vector2(x - solar.sun_x, z - solar.sun_z))
	sheet_look.set_shader_parameter("sun_far", solar.from_sun(x, z))
	sheet_look.set_shader_parameter("smear", (flat_ * speed / 60 * 0.6).abs())
	sheet_look.set_shader_parameter("level", shown * lerpf(0.35, 1.15, full) * lerpf(0.15, 1.0, heard))
	sheet_look.set_shader_parameter("loud", clampf(maxf(kick, snare * 0.8), 0, 1))
	var n := flight.section_at(t)
	var now := colors[n]
	var old := colors[maxi(0, n - 1)]
	sheet_look.set_shader_parameter("line_now", Vector3(now.r, now.g, now.b))
	sheet_look.set_shader_parameter("line_before", Vector3(old.r, old.g, old.b))
	sheet_look.set_shader_parameter("spread", (t - flight.starts[n]) * 5000.0 * SCALE if n else 1e6)
	var wave := Vector4(0, 0, 0, 0)
	if i > 0 or t > flight.legs[0].from:
		var w := flight.legs[i] if t >= flight.legs[i].from else flight.legs[i - 1]
		wave = Vector4(flight.at_x(w.from) - zero_x, flight.at_z(w.from) - zero_z, t - w.from, 0.35 + 2.2 * maxf(0.0, flight.drama.change(w.from)))      # Where the song kicks in, a great one.
	sheet_look.set_shader_parameter("ripple", wave)

	show_sound(t, us, flat_, now, shown * lerpf(0.55, 1.25, full) * heard)
	var to_sun := show_sun(t, x, z, eye, slope, shown)
	show_worlds(t, x, z, slope, to_sun, shown)
	show_rocks(x, z, slope, to_sun, shown)
	show_comet(t, eye, shown)
	dust_look.set_shader_parameter("place", Vector3(fposmod(x, 900), fposmod(flight.height(t) + slope, 900), fposmod(z, 900)))
	dust_look.set_shader_parameter("moves", Vector3(way.x, way.y + downhill, way.z) * speed / 60)
	dust_look.set_shader_parameter("level", shown * lerpf(0.4, 1.3, full) * heard)
	spent = (Time.get_ticks_usec() - began) / 1000.0


## How strongly a drum sounds now.
func beat(t: float, kind: String, lasts: float) -> float:
	var most := 0.0
	var i := SongMap.first(map.drums, t + 0.0001) - 1
	while i >= 0 and t - map.drums[i].time < lasts * 4:
		var d := map.drums[i]
		if d.kind == kind or kind == "snare" and d.kind == "crash":
			most = maxf(most, d.strength * exp(-(t - d.time) / lasts))
		i -= 1
	return most


## How far a landing presses us down.
func landed(t: float) -> float:
	var i := flight.leg_at(t)
	var since: float = (t - flight.legs[i].from) * 5.0
	return 0.0 if since < 0 else 9.0 * since * exp(1 - since)


func world_of(leg: int) -> Dictionary:
	for w in worlds:
		if w.it.leg == leg:
			return w.it
	return {}


## The wells that can be seen from a place, counted from the corner.
func wells_near(x: float, z: float, i: int) -> PackedVector4Array:
	var out := PackedVector4Array()
	var ours: Array = flight.legs[i].close       # Those that we feel come first.
	for w: Dictionary in ours + range(flight.legs.size()).filter(func(k): return flight.legs[k].home == k and flight.legs[k] not in ours).map(func(k): return flight.legs[k]):
		var far := sqrt((w.x - x) * (w.x - x) + (w.z - z) * (w.z - z))
		if far < w.radius * Land.PULL + VIEW and out.size() < WELLS:
			out.append(Vector4(w.x - zero_x, w.z - zero_z, w.depth, w.radius))
	var others: Array[Vector4] = []
	for w in solar.loose:
		var far := sqrt((w.x - x) * (w.x - x) + (w.z - z) * (w.z - z))
		if far < 15000 * SCALE:
			others.append(Vector4(far, w.x - zero_x, w.z - zero_z, w.radius))
	others.sort_custom(func(a, b): return a.x < b.x)
	var room := WELLS - out.size()
	var edge := minf(15000 * SCALE, others[room].x) if others.size() > room else 15000.0 * SCALE
	for w in others.slice(0, room):       # The last of them rise and sink by degrees.
		out.append(Vector4(w.y, w.z, w.w * Land.STEEP * smoothstep(edge, edge * 0.8, w.x), w.w))
	return out


func show_sound(t: float, us: Vector2, way: Vector2, now: Color, shown: float) -> void:
	const W := SongMap.LANES + 1
	var slot := t * ROWS
	var first := int(floorf(slot)) - PAST
	var bytes := PackedByteArray()
	bytes.resize(W * KEPT)
	for k in KEPT:
		var row := first + k
		if row >= 0 and (row + 1) * W <= rows.size() and (row < silent.x * ROWS or row > silent.y * ROWS):
			for lane in W:
				bytes[k * W + lane] = rows[row * W + lane]
	sound_picture.update(Image.create_from_data(W, KEPT, false, Image.FORMAT_R8, bytes))
	# Our way bends as the next second of it does.
	var later := flight.ahead_at(t + 0.9)
	var bend := Vector2(way.x, way.y).angle_to(Vector2(later.x, later.z)) / (flight.speed_at(t) * 0.9)
	var i := flight.leg_at(t)
	var high := maxf(0, flight.height(t) - flight.relief(flight.at_x(t), flight.at_z(t), i))
	# On the sheet the squares lie still: each row is as long as the way we go while it sounds. We ride towards them.
	var pace := 0.0
	for k in 6:
		pace += flight.speed_at(t + k * 0.22) / 6
	pace = clampf(pace, 500 * SCALE, 2600 * SCALE)
	var larger := 1.0 + high / (500.0 * SCALE)       # Seen from high up they are larger, so that they stay as clear.
	for m: ShaderMaterial in [sheet_look] + worlds.filter(func(w): return w.it.name == "Saturn").map(func(w): return w.ring):
		m.set_shader_parameter("sound", sound_picture)
		m.set_shader_parameter("us", us)
		m.set_shader_parameter("way", way)
		m.set_shader_parameter("bend", -bend)
		m.set_shader_parameter("slot", slot)
		m.set_shader_parameter("lane", 210.0 * larger)
		m.set_shader_parameter("row", pace / ROWS * larger)
		m.set_shader_parameter("ahead", pace * 0.85 * larger)
		m.set_shader_parameter("reach", 4000.0 * SCALE * larger)
		m.set_shader_parameter("color_low", Vector3(1.0, 0.30, 0.04))
		m.set_shader_parameter("color_high", Vector3(now.r, now.g, now.b))
		m.set_shader_parameter("squares", shown)
		m.set_shader_parameter("over", high + EYES)


## The Sun ahead: a star at the outer edge, and half the sky at the end. Gives back where its light comes from.
func show_sun(t: float, x: float, z: float, eye: Vector3, slope: float, shown: float) -> Vector3:
	var far := solar.from_sun(x, z)
	var flat_ := Vector3(solar.sun_x - x, 0, solar.sun_z - z) / maxf(far, 1.0)
	var size := deg_to_rad(clampf(1.9 * pow(solar.au_at(t), -0.62), 0.22, 14.0))
	var to := flat_ + Vector3.UP * 0.30
	if flight.sun_time < INF:              # Close by it hangs over its well, and we swing round it.
		var w := flight.legs[flight.legs.find_custom(func(o): return o.sun)]
		var body: float = w.near * 0.6
		var then := smoothstep(110, 40, absf(t - flight.sun_time))      # Its well may lie near our way long before it is its time.
		size = maxf(size, asin(clampf(body / maxf(far, body * 1.3), 0, 1)) * then)
		var there := Vector3(solar.sun_x - x, solar.fall(solar.sun_x, solar.sun_z) - slope - w.depth * 0.45 - eye.y, solar.sun_z - z).normalized()
		to = to.normalized().lerp(there, smoothstep(140000 * SCALE, 25000 * SCALE, far) * then)
	to = to.normalized()
	sky_look.set_shader_parameter("sun", to)
	sky_look.set_shader_parameter("sun_size", size)
	sky_look.set_shader_parameter("sun_level", shown)
	sky_look.set_shader_parameter("level", shown)
	sky_look.set_shader_parameter("time", t)
	stars.position = camera.position
	stars_look.set_shader_parameter("sun", to)
	stars_look.set_shader_parameter("sun_size", size)
	stars_look.set_shader_parameter("level", shown)
	# We fly towards it nearly all the time and would see only the night side of every world: its light comes in from the side.
	return (to * 0.55 + Vector3(flat_.z, 0, -flat_.x) * 0.62 + Vector3.UP * 0.45).normalized()


func show_worlds(t: float, x: float, z: float, slope: float, to_sun: Vector3, shown: float) -> void:
	var lamps: Array[Vector4] = []
	var tints: Array[Vector3] = []
	for w in worlds:
		var it: Dictionary = w.it
		var far := sqrt((it.x - x) * (it.x - x) + (it.z - z) * (it.z - z))
		# A planet that we visit again is at one place at a time.
		w.node.visible = far < FAR and t > maxf(it.from - 90, w.after) and t < minf(it.to + 60, w.until)
		if not w.node.visible:
			continue
		var y: float = it.y + solar.fall(it.x, it.z) - slope
		var there := smoothstep(w.after, w.after + 5, t) * smoothstep(w.until, w.until - 5, t)
		w.node.transform = Transform3D(it.axis * Basis.from_scale(it.shape * it.size * maxf(there, 0.001)), Vector3(it.x - zero_x, y, it.z - zero_z))
		var level := shown * smoothstep(FAR, FAR * 0.7, far)
		# As a photographer of worlds would, we have its light come partly from our side. Of the Earth we see more of the night.
		var ours := Vector3(x - it.x, 0, z - it.z) / maxf(far, 1.0)
		var light := (to_sun + ours * (0.35 if it.name == "Earth" else 0.75)).normalized()
		for m: ShaderMaterial in [w.look, w.air, w.ring, w.belts]:
			if m:
				m.set_shader_parameter("to_sun", light)
				m.set_shader_parameter("turned", fposmod(t / DAY * TAU / it.spin, TAU))
				m.set_shader_parameter("level", level)
		if w.ring and it.name == "Saturn":
			var leg: Dictionary = flight.legs[it.leg]
			w.ring.set_shader_parameter("through", 1.0 - smoothstep(leg.from - 6, leg.from - 4, t) * (1 - smoothstep(leg.to + 1, leg.to + 3, t)) if leg.rings else 1.0)
		if w.belts:
			w.belts.set_shader_parameter("now", t)
		if far < 14000 * SCALE and lamps.size() < 3:
			lamps.append(Vector4(it.x - zero_x, it.z - zero_z, it.size, y))
			var c: Color = it.look[1]
			tints.append(Vector3(c.r, c.g, c.b) * shown * smoothstep(14000 * SCALE, 9000 * SCALE, far) * (Vector3(0.35, 0.5, 0.8) if it.name in ["Earth", "Neptune", "Uranus"] else Vector3(0.8, 0.62, 0.45)))
	lamps.resize(3)
	tints.resize(3)
	sheet_look.set_shader_parameter("shine", PackedVector4Array(lamps))
	sheet_look.set_shader_parameter("shine_color", PackedVector3Array(tints))
	sheet_look.set_shader_parameter("to_sun", to_sun)


func show_rocks(x: float, z: float, slope: float, to_sun: Vector3, shown: float) -> void:
	for n in patches.size():
		var p := solar.patches[n]
		var node := patches[n]
		node.visible = absf(p.x - x) < 23000 * SCALE and absf(p.z - z) < 23000 * SCALE
		if node.visible:
			node.position = Vector3(p.x - zero_x, solar.fall(p.x, p.z) - slope, p.z - zero_z)
	rock_look.set_shader_parameter("to_sun", to_sun)
	rock_look.set_shader_parameter("level", shown)


func show_comet(t: float, eye: Vector3, shown: float) -> void:
	comet.visible_instance_count = 0
	for c in comets:
		var since: float = t - c.time
		if since < -2.5 or since > 7:
			continue
		var f := flight.flights[c.flight]
		var way := Vector3(sin(f.heading), 0, cos(f.heading))
		var side: Vector3 = Vector3(-way.z, 0, way.x) * c.side
		var from := Vector3(flight.at_x(t) - zero_x, flight.height(t) + 90, flight.at_z(t) - zero_z)
		var at: Vector3 = from + way * (since * 620 + 90 * since * since) + side * (330 + 40 * since * since)
		var out := Vector3(at.x + zero_x - solar.sun_x, 0, at.z + zero_z - solar.sun_z).normalized()
		var strength := smoothstep(-2.5, -1.2, since) * (1 - smoothstep(5, 7, since)) * shown
		# The gas is blown straight away from the Sun; the dust lags behind on its own way.
		for k in 2:
			var axis: Vector3 = (out + Vector3.UP * 0.10 + (side * 0.22 - way * 0.1 if k else Vector3.ZERO)).normalized()
			var x: Vector3 = axis.cross(eye - at).normalized()
			var long := 4200.0 if k == 0 else 2600.0
			comet.set_instance_transform(k, Transform3D(Basis(x * long * (0.05 if k == 0 else 0.13), axis.cross(x), axis * long), at))
			comet.set_instance_color(k, Color(0.35, 0.60, 1.0, strength * 0.8) if k == 0 else Color(1.0, 0.86, 0.62, strength * 0.55))
			comet.set_instance_custom_data(k, Color(0, 0, 0, 0))
		var facing := camera.basis
		comet.set_instance_transform(2, Transform3D(Basis(facing.x * 120, facing.z * 120, facing.y * 240), at - facing.y * 120))
		comet.set_instance_color(2, Color(0.65, 1.0, 0.85, strength))
		comet.set_instance_custom_data(2, Color(1, 0, 0, 0))
		comet.visible_instance_count = 3
	comet_look.set_shader_parameter("level", 1.0)
	comet_look.set_shader_parameter("turning", t * 0.05)


# ---------------------------------------------------------------- for the display

## How far we go from world to world, against how long our way is: that makes our speed a real one.
func take_measure() -> void:
	var far := 0.0
	var way := 0.0
	var before := solar.au_at(0)
	for t in range(1, int(map.length)):
		var au := solar.au_at(t)
		far += absf(au - before)
		before = au
		way += flight.speed_at(t)
		fastest = maxf(fastest, flight.speed_at(t))
	unit = far / maxf(way, 1.0)


## What the display in front shows. Call it after show_at for the same moment.
func readings(t: float) -> Dictionary:
	const LIGHT := 499.005       # Seconds that light takes for one astronomical unit.
	const METERS := 1.495979e11
	var n := flight.section_at(t)
	var speed := flight.speed_at(t)
	var x := flight.at_x(t)
	var z := flight.at_z(t)
	var i := flight.leg_at(t)
	var bend := (flight.ahead_at(t + 0.1) - flight.ahead_at(t - 0.1)).length() / 0.2
	var up := camera.basis.inverse() * Vector3.UP
	var begins: float = flight.drama.begins
	var out := {
		accent = colors[maxi(0, n - 1)].lerp(colors[n], smoothstep(0.0, 0.6, t - flight.starts[n])),
		shown = smoothstep(begins, begins + 1.5, t) * (1 - smoothstep(map.length - 7.0, map.length - 1.5, t)) * lerpf(1.0, 0.4, flight.drama.still(t)),
		light = speed * unit * LIGHT, share = speed / fastest, au = solar.au_at(t),
		high = maxf(0.0, flight.height(t) - flight.relief(x, z, i)) * unit * METERS / 1e9,
		load = speed * bend * unit * METERS / 9.80665, roll = atan2(up.x, up.y), heading = Vector2(-1, -1), target = {},
	}
	var size := Vector2(camera.get_viewport().get_visible_rect().size)
	var ahead := camera.position + flight.ahead_at(t) * 5000 + Vector3.UP * (solar.fall(x + flight.ahead_at(t).x * 5000, z + flight.ahead_at(t).z * 5000) - solar.fall(x, z))
	if not camera.is_position_behind(ahead):
		out.heading = camera.unproject_position(ahead) / size
	# The next world with a name.
	for k in range(i if t < flight.legs[i].from else i + 1, mini(i + 4, flight.legs.size())):
		var leg := flight.legs[k]
		var found := worlds.filter(func(w): return w.it.leg == leg.home and w.it.name)
		if found.is_empty():
			continue
		var node: Node3D = found[0].node
		if node.visible and not camera.is_position_behind(node.position):
			var far := camera.position.distance_to(node.position)
			var since: float = t - (flight.legs[k - 1].from if k else 0.0)
			out.target = {name = found[0].it.name, at = camera.unproject_position(node.position) / size, far = far * unit, time = maxf(0.0, leg.from - t),
				size = found[0].it.size / maxf(far, 1.0) / tan(deg_to_rad(camera.fov) / 2) * 0.58, shown = smoothstep(0.0, 0.8, since) * smoothstep(-0.1, 0.8, leg.from - t)}
		break
	return out
