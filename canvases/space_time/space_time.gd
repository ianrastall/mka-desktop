extends Node3D
## The Space-time canvas: the point of view of someone huge, skating on the sheet of space-time
## through the solar system, from the outer edge in towards the Sun.
##
## prepare() is given a song's map once. show_at() then draws any moment of the song. The picture
## depends on the map and the time alone, never on the frame before.

const Ride := preload("res://space_time/ride.gd")
const Land := preload("res://space_time/land.gd")
const Board := preload("res://space_time/board.gd")
const Solar := preload("res://space_time/solar.gd")

const CELL := 1.6
const EYES := 2.5            # Height of the eyes above the sheet.
const EARLY := 1.15          # The light of a big moment starts this long before it.
const LIGHTS := 40
const BARS := 32
const ZONES := 5
const PLUCKS := 12
const ORBITS := 6
const COMET_HASTE := 3.0     # Comets move this much faster than they should beside the planets, or it would not be seen.
const AHEAD := 272.0         # Which way we look, in degrees along the plane of the planets: where the Sun stands on 24 December, before the middle of the Milky Way.
const DAY := 24.0            # Seconds in which the Earth turns once.
const KINDS := ["crater", "jupiter", "saturn", "uranus", "neptune", "earth", "mars", "venus", "mercury", "pluto", "cracks", "io", "haze", "moon"]
const REAL := ["jupiter", "saturn", "earth", "mars", "moon"]      # Those with a picture in surfaces.
const RINGED := ["Jupiter", "Saturn", "Uranus", "Neptune"]

var map: SongMap
var ride: Ride
var solar: Solar
var land := Land.new()
var without := -1            # A note to leave out, to measure what it adds to the picture.
var spent := 0.0             # Milliseconds of script for the last moment shown.

var camera := Camera3D.new()
var board := Board.new()
var sheet := MeshInstance3D.new()
var sheet_look := ShaderMaterial.new()
var sky_look := ShaderMaterial.new()
var globe_look := ShaderMaterial.new()
var comet_look := ShaderMaterial.new()
var stars := MeshInstance3D.new()
var stars_look := ShaderMaterial.new()
var worlds: Array[Dictionary] = []      # body, moon (or empty), node, look, axis, ring
var columns := MultiMesh.new()
var string_look: Array[ShaderMaterial] = []
var strings: Array[Dictionary] = []     # from, to, y, node
var zones: Array[Dictionary] = []       # from (z), color, brightness, start
var note_place := PackedVector3Array()  # cell x, cell z, half width
var note_color := PackedVector3Array()
var fill_step := PackedInt32Array()


func prepare(song: SongMap) -> void:
	map = song
	ride = Ride.new(map)
	solar = Solar.new(ride)
	land.sun = solar.sun
	land.start = ride.place(0).distance_to(solar.sun)
	color_sections()
	shape_land()
	place_notes()
	build()


# ---------------------------------------------------------------- once for each song

func color_sections() -> void:
	# Each kind of section has a color of its own, so a part that returns is recognised.
	var kinds := []
	for s in map.sections:
		if not kinds.has(s.alike):
			kinds.append(s.alike)
	for i in map.sections.size():
		var s := map.sections[i]
		var hue: float = lerpf(0.61, 0.50, s.level / 0.5) if s.level < 0.5 else lerpf(0.52, 0.80, (s.level - 0.5) / 0.5)
		hue += (kinds.find(s.alike) % 3) * 0.035
		if s.level > 0.98:
			hue = 0.88
		var c := Color.from_hsv(fposmod(hue, 1.0), 0.93, 1.0)
		zones.append({from = floorf(ride.place(s.start).y / CELL) * CELL if i else -INF, start = s.start, color = Vector3(c.r, c.g, c.b), brightness = lerpf(0.5, 1.12, s.level)})


func right_of(heading: float) -> Vector2:
	return Vector2(-cos(heading), sin(heading))


func shape_land() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = int(map.length * 1000)
	for b in ride.bowls:
		land.bowls.append(Vector4(b.x, b.z, b.depth, b.radius))
	var clear := func(p: Vector2, r: float) -> bool:
		return land.bowls.all(func(b): return Vector2(b.x, b.y).distance_to(p) > b.w * 3.0 + r * 2) and solar.bodies.all(func(b): return b.place.distance_to(p) > b.width * 2.0 + b.size * maxf(1.0, b.rings) + r * 2)
	var last := ride.way[-1]
	var side := 1.0
	var d := 20.0
	while d < last:           # Small bodies beside the way, close enough to lean into.
		var t := ride.time_at(d)
		var crowd := Solar.crowd(solar.au_at(t))
		var p := ride.place(t)
		var railed := ride.rails.any(func(r): return t > r.from - 2 and t < r.to + 2)
		side = -side if dice.randf() < 0.6 else side
		var r := dice.randf_range(4.0, 6.0)
		var at := p + Vector2(side * dice.randf_range(7.0, 12.0) * (1.6 if railed else 1.0), 0)
		if clear.call(at, r) and not ride.in_bowl(t):
			land.add(Vector4(at.x, at.y, dice.randf_range(4, 7), r), t, solar.orbiting(at, t))
		d += dice.randf_range(28, 48) * lerpf(1.0, 0.85, crowd)
	d = 0.0
	while d < last:           # Others further out.
		var t := ride.time_at(d)
		var p: Vector2 = ride.place(t) + Vector2(dice.randf_range(30, 125) * (1 if dice.randf() < 0.5 else -1), 0)
		var r := dice.randf_range(4, 8)
		if clear.call(p, r) and not ride.in_bowl(t):
			land.add(Vector4(p.x, p.y, dice.randf_range(4, 8), r), t, solar.orbiting(p, t))
		d += dice.randf_range(28, 46)


func place_notes() -> void:
	var run := 0
	var looked := 0.0
	for i in map.drums.size():
		var fill: bool = map.drums[i].kind == "fill"
		var goes_on: bool = fill and i > 0 and map.drums[i - 1].kind == "fill" and map.drums[i].time - map.drums[i - 1].time < 0.6
		run = run + 1 if goes_on else 0
		fill_step.append(run)
	for i in map.notes.size():
		var n := map.notes[i]
		var h := fposmod(sin(i * 127.1) * 43758.5, 1.0)
		var here := ride.distance(n.time)
		var level: float = ride.held(n.time, func(s): return s.level)
		var far := here + maxf(16, ride.pace(level)) * (1.0 + 0.9 * h)
		var t := ride.time_at(far)
		var wide := 13.0 if ride.in_bowl(t) else 40.0
		var p: Vector2 = ride.place(t) + right_of(ride.heading_at(t)) * (n.pitch - 0.5) * wide
		if i == 0 or absf(p.y - looked) > 25:
			looked = p.y
			land.near = PackedVector4Array((solar.wells_near(p, n.time) + land.wells_near(p, n.time)).filter(func(o): return Vector2(o.x - p.x, o.y - p.y).length() < 150))
		if not ride.in_bowl(t):        # Not down in a well, but on the nearest higher ground.
			var best := -INF
			var from := p
			for step: float in [0.0, 3.2, -3.2, 6.4, -6.4, 9.6, -9.6]:
				var spot: Vector2 = from + right_of(ride.heading_at(t)) * step
				var y := land.relief(spot)
				if y > best + 0.8:
					best = y
					p = spot
				if best > -1.8:
					break
		var size := 2 if n.instrument != "synth" and n.strength > 0.65 else 1
		if level > 0.6 and (n.instrument == "lead" or size == 1):
			size += 1                  # Further ahead at speed, so larger; a solo's notes largest of all.
		note_place.append(Vector3(floorf(p.x / CELL), floorf(p.y / CELL), size))
		var c: Color
		match n.instrument:
			"synth": c = Color(0.35, 0.55, 1.0).lerp(Color(0.3, 1.0, 0.85), n.pitch)
			"lead": c = Color(1.0, 0.45, 0.1).lerp(Color(1.0, 0.95, 0.65), n.pitch)
			_: c = Color(1.0, 0.32, 0.08).lerp(Color(1.0, 0.8, 0.25), n.pitch)
		note_color.append(Vector3(c.r, c.g, c.b))


func shader(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://space_time/%s.gdshader" % path)
	return m


func picture(name_: String) -> Texture2D:
	return load("res://space_time/surfaces/" + name_)


## Many small bodies at once. Each moves in a straight line, from where it is as we pass it: moves holds when that is, and its speed.
func many(mesh: Mesh, material: Material, places: Array[Transform3D], colors: Array[Color], moves: Array[Color]) -> void:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.use_custom_data = true
	m.mesh = mesh
	m.instance_count = places.size()
	for i in places.size():
		m.set_instance_transform(i, places[i])
		m.set_instance_color(i, colors[i])
		m.set_instance_custom_data(i, moves[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = m
	node.material_override = material
	add_child(node)


func build() -> void:
	sheet_look = shader("sheet")
	sky_look = shader("sky")
	globe_look = shader("globe")
	comet_look = shader("comet")
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * CELL * 330
	plane.subdivide_width = 329
	plane.subdivide_depth = 329
	sheet.mesh = plane
	sheet.custom_aabb = AABB(Vector3(-270, -300, -270), Vector3(540, 600, 540))
	sheet.material_override = sheet_look
	sheet.sorting_offset = -1000          # Drawn before the lights that hang over it.
	add_child(sheet)
	sheet_look.set_shader_parameter("cell", CELL)
	sheet_look.set_shader_parameter("sun", solar.sun)
	sheet_look.set_shader_parameter("start", land.start)

	stars_look = shader("stars")
	stars.mesh = load("res://space_time/sky/stars.res")
	stars.material_override = stars_look
	stars.basis = Basis(Vector3.UP, -deg_to_rad(AHEAD)).scaled(Vector3.ONE * 500)
	stars.custom_aabb = AABB(Vector3.ONE * -2, Vector3.ONE * 4)
	stars.sorting_offset = -2000          # Behind everything.
	add_child(stars)
	# The stars lie as tools/make_sky.gd says; the map of the Milky Way is laid out from the Earth's equator.
	var plane_of_orbit := Basis(Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0))
	var turn := Basis(Vector3.RIGHT, deg_to_rad(23.4392911)) * plane_of_orbit * Basis(Vector3.UP, deg_to_rad(AHEAD))
	sky_look.set_shader_parameter("to_equator", turn)
	sky_look.set_shader_parameter("milky_way", load("res://space_time/sky/milky_way.jpg"))

	var sky := Sky.new()
	sky.sky_material = sky_look
	var world := Environment.new()
	world.background_mode = Environment.BG_SKY
	world.sky = sky
	world.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	world.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	world.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	world.glow_enabled = true
	world.glow_intensity = 0.7
	world.glow_strength = 1.0
	world.glow_bloom = 0.06
	world.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	world.glow_hdr_threshold = 0.75
	var holder := WorldEnvironment.new()
	holder.environment = world
	add_child(holder)

	camera.near = 0.1
	camera.far = 600
	add_child(camera)
	camera.make_current()
	camera.add_child(board)

	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	place_rocks(dice)
	place_comets(dice)
	for body in solar.bodies:
		make_world(body, {})
		for m in body.moons:
			make_world(body, m)

	columns.transform_format = MultiMesh.TRANSFORM_3D
	columns.use_colors = true
	columns.mesh = BoxMesh.new()
	columns.instance_count = LIGHTS
	columns.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	var blocks := MultiMeshInstance3D.new()
	blocks.multimesh = columns
	blocks.material_override = shader("column")
	add_child(blocks)

	for r in ride.rails:
		var a := ride.place(r.from - 0.4)
		var b := ride.place(r.to + 0.5)
		land.near.clear()
		var top := -INF
		var z := a.y
		while z < b.y:
			var spot := Vector2(a.x, z)
			var then := ride.time_at(ride.distance(r.from) + z - a.y)
			land.ease_in(spot, solar.wells_near(spot, then) + land.wells_near(spot, then))
			top = maxf(top, land.relief(Vector2(a.x, z)))
			z += 3.0
		var holder_ := Node3D.new()
		holder_.position = Vector3(a.x, top + 1.6, (a.y + b.y) / 2)
		for thick in [0.07, 0.42]:
			var rod := CylinderMesh.new()
			rod.top_radius = thick
			rod.bottom_radius = thick
			rod.height = b.y - a.y
			rod.radial_segments = 12
			rod.rings = int((b.y - a.y) / 0.7)
			var node := MeshInstance3D.new()
			node.mesh = rod
			node.rotation.x = PI / 2
			node.custom_aabb = AABB(Vector3.ONE * -5000, Vector3.ONE * 10000)
			var look := shader("string")
			look.set_shader_parameter("sheath", 1.0 if thick > 0.2 else 0.0)
			look.set_shader_parameter("sun", solar.sun)
			look.set_shader_parameter("start", land.start)
			look.set_shader_parameter("ends", Vector2(a.y, b.y))
			string_look.append(look)
			node.material_override = look
			holder_.add_child(node)
		add_child(holder_)
		strings.append({from = r.from, to = r.to, y = top + 1.6, node = holder_})


## The small bodies: one in each small well, and many more adrift, most of them in the two belts.
func place_rocks(dice: RandomNumberGenerator) -> void:
	var places: Array[Transform3D] = []
	var colors: Array[Color] = []
	var moves: Array[Color] = []
	var put := func(at: Vector3, size: float, t: float) -> void:
		var v := solar.orbiting(Vector2(at.x, at.z), t)
		moves.append(Color(t, v.x, 0, v.y))
		var shape := Vector3(size * dice.randf_range(0.8, 1.4), size * dice.randf_range(0.6, 0.9), size * dice.randf_range(0.7, 1.1))
		var turn := Basis(Vector3(dice.randf_range(-1, 1), dice.randf_range(-1, 1), 0.3).normalized(), dice.randf_range(0, TAU))
		places.append(Transform3D(turn * Basis.from_scale(shape), at))
		colors.append(Color.from_hsv(dice.randf_range(0.04, 0.12) if dice.randf() < 0.7 else dice.randf_range(0.55, 0.62), dice.randf_range(0.25, 0.6), 1.0, dice.randf()))
	for i in land.wells.size():
		var w := land.wells[i]
		var size := dice.randf_range(0.16, 0.26) * w.w
		put.call(Vector3(w.x, land.bottom(w) + size, w.y), size, land.pass_time[i])
	var d := 10.0
	while d < ride.way[-1]:
		var t := ride.time_at(d)
		var crowd := Solar.crowd(solar.au_at(t))
		var p: Vector2 = ride.place(t) + right_of(ride.heading_at(t)) * dice.randf_range(6, 75) * (1 if dice.randf() < 0.5 else -1)
		var size := dice.randf_range(0.2, 0.7) * lerpf(1.0, 1.4, crowd)
		if ride.bowls.all(func(b): return absf(p.distance_to(Vector2(b.x, b.z)) - b.radius) > 6.0) and solar.bodies.all(func(b): return b.place.distance_to(p) > b.size * maxf(1.3, b.rings) + 2):
			put.call(Vector3(p.x, land.bottom(Vector4(p.x, p.y, 0, 0)) + dice.randf_range(1.0, 10.0), p.y), size, t)
		d += dice.randf_range(9, 18) * lerpf(1.0, 0.13, crowd)
	var rock := SphereMesh.new()
	rock.radius = 1
	rock.height = 2
	rock.radial_segments = 9
	rock.rings = 5
	many(rock, globe_look, places, colors, moves)


## Comets, with their tails away from the Sun. They have none further out than Jupiter.
func place_comets(dice: RandomNumberGenerator) -> void:
	var places: Array[Transform3D] = []
	var colors: Array[Color] = []
	var moves: Array[Color] = []
	var d := 30.0
	while d < ride.way[-1]:
		var t := ride.time_at(d)
		var au := solar.au_at(t)
		if au < 6 and not ride.in_bowl(t):
			var side := 1 if dice.randf() < 0.5 else -1
			var p: Vector2 = ride.place(t) + Vector2(dice.randf_range(22, 80) * side, 0)
			var away := (Vector3(p.x, 0, p.y) - Vector3(solar.sun.x, 0, solar.sun.y)).normalized() + Vector3(0.10 * side, dice.randf_range(0.05, 0.22), 0)
			var long := dice.randf_range(24, 46) * clampf(2.0 / sqrt(au), 0.8, 2.2)
			var at := Vector3(p.x, land.fall(p) + dice.randf_range(9, 32), p.y)
			away = away.normalized()
			# They fall in on long paths, faster than anything that goes round at the same distance.
			var across := solar.orbiting(p, t).normalized() * (1 if dice.randf() < 0.5 else -1)
			var inwards := (solar.sun - p).normalized() * (1 if dice.randf() < 0.6 else -1)
			var v := (inwards * 0.8 + across * 0.6) * 42.1 / sqrt(au) * Solar.DRIFT * COMET_HASTE
			for turn: float in [0.0, PI / 2]:
				var x := away.cross(Vector3.UP).normalized().rotated(away, turn)
				places.append(Transform3D(Basis(x * long * 0.16, away.cross(x), away * long), at))
				colors.append(Color(0.45, 0.72, 1.0))
				moves.append(Color(t, v.x, dice.randf_range(-0.1, 0.1) * v.length(), v.y))
		d += dice.randf_range(70, 130)
	if places:
		many(tail(), comet_look, places, colors, moves)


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


## A flat ring round a planet, in radii of the planet.
static func ring_mesh(inner: float, outer: float) -> ArrayMesh:
	const N := 160
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in N + 1:
		var a := i * TAU / N
		for r: float in [inner, outer / cos(PI / N)]:
			tool.add_vertex(Vector3(cos(a), 0, sin(a)) * r)
	for i in N:
		for k in [0, 1, 2, 1, 3, 2]:
			tool.add_index(i * 2 + k)
	return tool.commit()


func make_world(body: Dictionary, moon: Dictionary) -> void:
	var it := moon if moon else body
	var look := shader("surface" if it.kind in REAL else "planet")
	look.set_shader_parameter("kind", maxi(0, KINDS.find(it.kind)))
	if it.kind in REAL:
		look.set_shader_parameter("surface", picture(it.kind + ".jpg"))
		if it.kind == "earth":
			look.set_shader_parameter("clouds", picture("clouds.jpg"))
		elif it.kind == "saturn":
			look.set_shader_parameter("rings", picture("saturn_rings.png"))
	else:
		look.set_shader_parameter("color", it.color)
		look.set_shader_parameter("second", it.get("second", it.color))
	var ball := SphereMesh.new()
	ball.radius = 1
	ball.height = 2
	ball.radial_segments = 96 if it.size > 2 else 40
	ball.rings = 48 if it.size > 2 else 20
	var node := MeshInstance3D.new()
	node.mesh = ball
	node.material_override = look
	add_child(node)
	# Every axis leans the same way, partly towards us, so that rings are seen from above.
	var axis := Basis(Vector3(-0.77, 0, 0.64).normalized(), body.tilt)
	var world := {body = body, moon = moon, node = node, look = look, axis = axis, ring = null, belts = null}
	if not moon and body.rings:
		var ring := MeshInstance3D.new()
		ring.mesh = ring_mesh(1.15, body.rings * 1.03)
		if body.name == "Saturn":
			world.ring = shader("saturn_rings")
			world.ring.set_shader_parameter("strip", picture("saturn_rings.png"))
		else:
			world.ring = shader("ring")
			world.ring.set_shader_parameter("planet", RINGED.find(body.name) + 1)
			world.ring.set_shader_parameter("color", body.color)
		ring.material_override = world.ring
		node.add_child(ring)
	if not moon and body.name == "Earth":        # The Van Allen belts, round the magnetic poles.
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


static func pad(list: Array, size: int) -> PackedVector4Array:
	var out := PackedVector4Array(list.slice(0, size))
	out.resize(size)
	return out


# ---------------------------------------------------------------- every frame

func ground(t: float) -> float:
	## The height the board rides at: the sheet, smoothed a little, or the string.
	var p := ride.place(t)
	var h := ride.heading_at(t)
	var dir := Vector2(sin(h), cos(h))
	var even := 0.0
	for k in [-5.0, -2.5, 0.0, 2.5, 5.0]:
		even += land.height(p + dir * k) / 5
	var here := land.height(p)
	var y := even + 0.35 * log(1 + exp((here - 0.15 - even) / 0.35))
	for s in strings:
		y = lerpf(y, s.y + land.fall(p), smoothstep(s.from - 0.9, s.from - 0.05, t) * (1 - smoothstep(s.to + 0.05, s.to + 1.0, t)))
	return y


func show_at(t: float) -> void:
	var began := Time.get_ticks_usec()
	var level := ride.held(t, func(s): return s.level)
	var dim := smoothstep(-0.5, 3.0, t) * (1 - smoothstep(map.length - 4, map.length - 0.3, t))
	var bright := lerpf(0.42, 1.08, level) * dim
	var voice := map.singing(t)
	var p := ride.place(t)
	var h := ride.heading_at(t)
	var dir := Vector2(sin(h), cos(h))
	var side := right_of(h)
	land.ease_in(p, solar.wells_near(p, t) + land.wells_near(p, t))

	# The ride.
	var air := 0.0
	var high := 0.0
	var spin := 0.0
	var pitch := 0.0
	var roll := 0.0
	var flip := 0.0
	var slide := 0.0
	var bend := 0.0
	var landed := {}
	for k in ride.tricks:
		if t > k.from - 1 and t < k.to + 6:
			var u := clampf((t - k.from) / (k.to - k.from), 0, 1)
			air = maxf(air, smoothstep(-0.35, 0.35, t - k.from) * (1 - smoothstep(-0.35, 0.35, t - k.to)))
			high += k.height * pow(4 * u * (1 - u), 1.5)
			var e := smoothstep(0.05, 0.95, u) if u < 1 else 0.0
			match k.kind:
				"flip":                      # Head over heels, forward, with the board flipping under us.
					pitch -= e * TAU
					flip += e * TAU * 2
				"spin": spin += e * TAU
				"back": pitch += e * TAU
				"tuck":
					roll += e * TAU
				"great":
					spin += e * TAU * 2
					flip += smoothstep(0.15, 0.55, u) * TAU * 2 if u < 1 else 0.0
			if t >= k.to:
				landed = k
				var s: float = (t - k.to) * 7
				bend = maxf(bend, s * exp(1 - s) * minf(1, k.height / 14))
	for s in strings:
		slide += smoothstep(s.from - 0.8, s.from - 0.1, t) * (1 - smoothstep(s.to + 0.1, s.to + 0.9, t))
	var bowl := 0.0
	for b in ride.bowls:
		bowl = maxf(bowl, smoothstep(b.from - 0.5, b.from + 2, t) * (1 - smoothstep(b.to - 1.5, b.to + 1, t)))
	var steep := 0.0
	var lean := 0.0
	for k in [3.0, 6.0]:
		steep += (land.height(p + dir * k * 1.5) - land.height(p - dir * k)) / (k * 2.5) / 2
		lean += (land.height(p + side * k * 0.6) - land.height(p - side * k * 0.6)) / (k * 1.2) / 2
	var downhill := (land.fall(p + dir * 6.0) - land.fall(p - dir * 6.0)) / 12.0     # Seen in the air too.
	steep = downhill * 0.5 + (steep - downhill) * (1 - air) * (1 - slide)     # Half of it, so that the way is seen to go down.
	lean *= (1 - air) * (1 - slide)
	var forward := Vector3(dir.x, 0, dir.y)
	var right := Vector3(side.x, 0, side.y)
	var up := (Vector3.UP - right * lean * lerpf(0.75, 1.0, bowl)).normalized()
	var eye := Vector3(p.x, ground(t) + high, p.y) + up * (EYES - bend * 0.9)
	var down := lerpf(0.17, 0.10, level) + minf(high * 0.024, 0.55) + slide * 0.08
	var aside := bowl * 0.8               # Turned towards the planet while circling it.
	var look := (forward * cos(aside) - right * sin(aside) + Vector3.UP * (steep - down)).normalized()
	var stand := Basis.looking_at(look, up)
	stand = Basis(up, spin) * stand
	stand = stand * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll)
	camera.transform = Transform3D(stand, eye)
	camera.fov = lerpf(58, 72, level)

	# The board under it.
	var off := smoothstep(0.0, 6.0, high)
	var ahead := Basis(Vector3.UP, -aside)
	board.position = ahead * Vector3(0, -1.72 + bend * 0.5 - off * 0.35, -2.25 - off * 0.5)
	board.basis = ahead * Basis(Vector3.RIGHT, 0.12 + off * 0.35) * Basis(Vector3.UP, slide * PI / 2) * Basis(Vector3.BACK, flip)
	board.material.set_shader_parameter("level", bright)

	# The sheet and its lights.
	sheet.position = Vector3(snappedf(p.x, CELL), land.fall(p), snappedf(p.y, CELL))
	sheet_look.set_shader_parameter("wells", pad(Array(land.near), Land.MOST))
	sheet_look.set_shader_parameter("well_count", land.near.size())
	sheet_look.set_shader_parameter("bowls", pad(land.bowls, 2))
	sheet_look.set_shader_parameter("bowl_count", mini(2, land.bowls.size()))
	sheet_look.set_shader_parameter("level", bright)
	show_zones(t)
	show_notes(t, bright, dim)
	show_drums(t, bright, level)
	show_big(t, landed)

	var tint := Vector3.ZERO
	for i in 3:
		tint[i] = ride.held(t, func(s): return zones[map.sections.find(s)].color[i])
	sky_look.set_shader_parameter("tint", tint)
	sky_look.set_shader_parameter("level", bright)
	for m in [globe_look, comet_look]:
		m.set_shader_parameter("level", bright)
		m.set_shader_parameter("turning", t * 0.05)
		m.set_shader_parameter("now", t)
	globe_look.set_shader_parameter("voice", voice)
	show_worlds(t, p, bright, voice)
	show_sun(t, p, dim)
	spent = (Time.get_ticks_usec() - began) / 1000.0


func show_worlds(t: float, p: Vector2, bright: float, voice: float) -> void:
	var orbits := []
	for w in worlds:
		var body: Dictionary = w.body
		var at := solar.place_at(body, t)
		var far := at.distance_to(p)
		w.node.visible = far < 380
		if not w.moon and absf(at.distance_to(solar.sun) - p.distance_to(solar.sun)) < 300:
			orbits.append([far, body])
		if far >= 380:
			continue
		var it: Dictionary = w.moon if w.moon else body
		var here := solar.moon_place(body, w.moon, t) if w.moon else at
		var y := land.height(here, PackedVector4Array(solar.wells_of(body, t)))
		y += it.size * 1.02
		if not body.bowl:             # A small one hangs over its well, high enough to be seen from the way.
			y = maxf(y, lerpf(y, land.fall(here) - 0.2 * it.size, 0.6))
		w.node.transform = Transform3D(w.axis.scaled(Vector3.ONE * it.size), Vector3(here.x, y, here.y))
		var turned: float = t / DAY * TAU / (absf(w.moon.turn) / DAY if w.moon else body.spin)
		var to_sun := Vector3(solar.sun.x - here.x, 0, solar.sun.y - here.y).normalized() + Vector3(0.35, 0.45, 0)
		for m: ShaderMaterial in [w.look, w.ring, w.belts]:
			if m:
				m.set_shader_parameter("to_sun", to_sun)
				m.set_shader_parameter("turned", fposmod(turned, TAU))
				m.set_shader_parameter("level", bright)
				m.set_shader_parameter("voice", voice)
		if w.belts:
			w.belts.set_shader_parameter("now", t)
	orbits.sort_custom(func(a, b): return a[0] < b[0])
	var ways := PackedVector4Array()
	for o in orbits.slice(0, ORBITS):
		var c: Color = o[1].color
		var from_sun: float = o[1].place.distance_to(solar.sun)
		var k := 1.0 - smoothstep(200, 290, absf(from_sun - p.distance_to(solar.sun)))
		ways.append(Vector4(c.r * k, c.g * k, c.b * k, from_sun))
	sheet_look.set_shader_parameter("orbit_count", ways.size())
	ways.resize(ORBITS)
	sheet_look.set_shader_parameter("orbits", ways)


## The Sun ahead: a star at the outer edge, and nearly nine degrees across at the end.
func show_sun(t: float, p: Vector2, dim: float) -> void:
	var to := (solar.sun - p).normalized()
	var slope := (land.fall(p) - land.fall(p + to * 40.0)) / 40.0     # It stands as high above the sheet all the way.
	sky_look.set_shader_parameter("sun", Vector3(to.x, 0.20 - slope, to.y))
	sky_look.set_shader_parameter("up", Vector3(to.x * slope, 1, to.y * slope).normalized())
	sky_look.set_shader_parameter("sun_size", deg_to_rad(maxf(0.22, 1.9 * pow(solar.au_at(t), -0.62))))
	sky_look.set_shader_parameter("sun_level", dim)
	stars.position = camera.position
	stars_look.set_shader_parameter("sun", Vector3(to.x, 0.20 - slope, to.y))
	stars_look.set_shader_parameter("sun_size", deg_to_rad(maxf(0.22, 1.9 * pow(solar.au_at(t), -0.62))))
	stars_look.set_shader_parameter("level", dim)
	sky_look.set_shader_parameter("time", t)


func show_zones(t: float) -> void:
	var now := 0
	while now + 1 < zones.size() and zones[now + 1].start <= t:
		now += 1
	var from := PackedFloat32Array()
	var colors := PackedVector4Array()
	for i in ZONES:
		var z := zones[clampi(now - 1 + i, 0, zones.size() - 1)]
		from.append(z.from if is_finite(z.from) else -1e6)
		colors.append(Vector4(z.color.x, z.color.y, z.color.z, z.brightness))
	sheet_look.set_shader_parameter("zone_from", from)
	sheet_look.set_shader_parameter("zone_colors", colors)
	for b in ride.bowls:          # The well being ridden, or the next one.
		if t > b.to + 8 and b != ride.bowls[-1]:
			continue
		var z := zones[b.section]
		sheet_look.set_shader_parameter("bowl_color", Vector4(z.color.x, z.color.y, z.color.z, maxf(0.75, z.brightness)))
		break


func show_notes(t: float, bright: float, dim: float) -> void:
	var places := PackedVector4Array()
	var colors := PackedVector3Array()
	var plucks := PackedVector4Array()
	var eye_at := ride.place(t)
	var railed := strings.any(func(s): return t > s.from - 0.1 and t < s.to + 1)
	var i := SongMap.first(map.notes, t + 0.0001) - 1
	while i >= 0 and t - map.notes[i].time < 2.4 and places.size() < LIGHTS:
		var n := map.notes[i]
		var age: float = t - n.time
		var k: float = minf(1, age / 0.03) * exp(-age / (0.32 + minf(n.length, 1.5) * 0.35)) * n.strength * lerpf(bright, dim, 0.6)
		var at := note_place[i]
		var place := Vector2(at.x + 0.5, at.y + 0.5) * CELL
		var room := at.z * 2.2           # Gone before it reaches us, so that it never fills the picture.
		k *= smoothstep(room + 2.0, room + 10.0, place.distance_to(eye_at))
		if k > 0.02 and i != without:
			var wide := (at.z * 2 - 1) * CELL * 0.98
			var tall: float = [5.0, 5.0, 8.0, 11.0][int(at.z)] * k
			columns.set_instance_transform(places.size(), Transform3D(Basis.from_scale(Vector3(wide, tall, wide)), Vector3(place.x, land.height(place) + tall / 2, place.y)))
			columns.set_instance_color(places.size(), Color(note_color[i].x, note_color[i].y, note_color[i].z, minf(1, k * 1.5)))
			places.append(Vector4(at.x, at.y, at.z, k * 1.9))
			colors.append(note_color[i])
			if railed and n.instrument != "synth" and plucks.size() < PLUCKS:
				plucks.append(Vector4(ride.place(n.time).y + 38 - age * 20, k * 1.6, age, n.pitch))
		i -= 1
	columns.visible_instance_count = places.size()
	sheet_look.set_shader_parameter("light_count", places.size())
	places.resize(LIGHTS)
	colors.resize(LIGHTS)
	sheet_look.set_shader_parameter("lights", places)
	sheet_look.set_shader_parameter("light_colors", colors)
	for m in string_look:
		m.set_shader_parameter("pluck_count", plucks.size())
		m.set_shader_parameter("level", bright)
	plucks.resize(PLUCKS)
	for m in string_look:
		m.set_shader_parameter("plucks", plucks)


func show_drums(t: float, bright: float, level: float) -> void:
	var places := PackedVector4Array()
	var colors := PackedVector4Array()
	var i := SongMap.first(map.drums, t - 0.5)
	var here := ride.distance(t)
	while i < map.drums.size() and places.size() < BARS:
		var d := map.drums[i]
		var ahead := ride.distance(d.time) - here
		if ahead > 170:
			break
		var h := ride.heading_at(d.time)
		var p := ride.place(d.time)
		var k: float = bright * lerpf(0.5, 1.0, d.strength) * (1 - smoothstep(110, 170, ahead))
		var c := Vector4(0.25, 0.62, 1.0, 21)
		match d.kind:
			"snare": c = Vector4(1.0, 0.30, 0.62, 21)
			"crash": c = Vector4(1.0, 0.95, 0.85, 62)
			"fill":
				p -= right_of(h) * (15.0 - fill_step[i] * 2.0)
				var hue := Color.from_hsv(fposmod(0.55 + fill_step[i] * 0.045, 1.0), 0.75, 1.0)
				c = Vector4(hue.r, hue.g, hue.b, 3.4)
		places.append(Vector4(p.x, p.y, sin(h), cos(h)))
		colors.append(Vector4(c.x * k, c.y * k, c.z * k, c.w))
		i += 1
	sheet_look.set_shader_parameter("bar_count", places.size())
	places.resize(BARS)
	colors.resize(BARS)
	sheet_look.set_shader_parameter("bars", places)
	sheet_look.set_shader_parameter("bar_colors", colors)


func show_big(t: float, landed: Dictionary) -> void:
	var wave := Vector4.ZERO
	for b in map.big:
		var early: float = b.time - t
		if early < EARLY and early > -0.5:
			var p := ride.place(b.time)
			wave = Vector4(p.x, p.y, maxf(0, early) / EARLY * 190, b.strength * (1.0 if early > 0 else 1 + early / 0.5))
	sheet_look.set_shader_parameter("wave", wave)
	var ripple := Vector4(0, 0, 100, 0)
	if landed:
		var p := ride.place(landed.to)
		ripple = Vector4(p.x, p.y, t - landed.to, minf(1.4, landed.height / 14))
	sheet_look.set_shader_parameter("ripple", ripple)
