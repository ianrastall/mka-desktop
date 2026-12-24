extends Node3D
## The Space-time canvas: the point of view of someone huge, skating on the sheet of space-time
## through the solar system, from the outer edge in towards the Sun.
##
## prepare() is given a song's map once. show_at() then draws any moment of the song. The picture
## depends on the map and the time alone, never on the frame before.

const Ride := preload("res://space_time/ride.gd")
const Land := preload("res://space_time/land.gd")
const Solar := preload("res://space_time/solar.gd")
const Tricks := preload("res://space_time/tricks.gd")

const CELL := 1.6
const EYES := 1.3            # Height of the eyes above the sheet.
const EARLY := 1.15          # The light of a big moment starts this long before it.
const LIGHTS := 40
const BARS := 32
const ZONES := 5
const PLUCKS := 12
const SEEN := 210.0          # How far a planet shows.
const STONES := 7            # Rocks to step on that are drawn at once.
const GRID := 64.0           # The picture is counted from a corner this far apart, so that a long way loses no fineness.
const ORBITS := 6
const HITS := 8              # Drum hits and notes that light panels at once.
const TONES := 6
const HIT_KINDS := {"kick": 0, "snare": 1, "fill": 2, "crash": 3}
const FLIGHT := 11.0         # How high we fly on the way out.
const LEAVES := Vector2(0.6, 3.6) # When we leave the sheet after the Sun, before the speed makes each dimple in it a kick.
const PASSES := Vector2(6, 4) # How far beside us and above the sheet a comet overtakes us.
const AHEAD := 272.0         # Which way we look, in degrees along the plane of the planets: where the Sun stands on 24 December, before the middle of the Milky Way.
const NOTE_SPEED := 14.0     # How fast the comet of a note crosses.
const STONE := 4.2           # How high the tops of those rocks lie over the sheet.
const DAY := 70.0            # Seconds in which the Earth turns once.
const KINDS := ["crater", "jupiter", "saturn", "uranus", "neptune", "earth", "mars", "venus", "mercury", "pluto", "cracks", "io", "haze", "moon"]
const REAL := ["jupiter", "saturn", "earth", "mars", "moon"]      # Those with a picture in surfaces.
const RINGED := ["Jupiter", "Saturn", "Uranus", "Neptune"]

var map: SongMap
var ride: Ride
var solar: Solar
var land := Land.new()
var without := -1            # A note to leave out, to measure what it adds to the picture.
var zero := Vector2.ZERO     # That corner. Places on the sheet are counted from here while a moment is drawn.
var stones: Array[MeshInstance3D] = []
var rocks: Array[Node3D] = []
var spent := 0.0             # Milliseconds of script for the last moment shown.

var camera := Camera3D.new()
var sheet := MeshInstance3D.new()
var sheet_look := ShaderMaterial.new()
var sky_look := ShaderMaterial.new()
var globe_look := ShaderMaterial.new()
var comet_look := ShaderMaterial.new()
var stars := MeshInstance3D.new()
var stars_look := ShaderMaterial.new()
var worlds: Array[Dictionary] = []      # body, moon (or empty), node, look, axis, ring
var comets := MultiMesh.new()
var string_look: Array[ShaderMaterial] = []
var strings: Array[Dictionary] = []     # from, to, y, node
var zones: Array[Dictionary] = []       # from (z), color, brightness, start
var note_place := PackedVector3Array()  # x, z, size
var note_high := PackedFloat32Array()   # How high it flies if we are in the air then, or NAN: over the sheet.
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
	lift_rings()
	build()
	aim_tricks()
	place_notes()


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
		zones.append({from = ride.place(s.start).y if i else -INF, start = s.start, color = Vector3(c.r, c.g, c.b), brightness = lerpf(0.5, 1.12, s.level)})


func right_of(heading: float) -> Vector2:
	return Vector2(-cos(heading), sin(heading))


func shape_land() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = int(map.length * 1000)
	for b in ride.bowls:
		land.bowls.append(Vector4(b.x, b.z, b.depth, b.radius))
	var free := func(p: Vector2, r: float) -> bool:      # Of the Sun, and of the planets on the way out.
		return p.distance_to(solar.sun) > 420 and solar.bodies.all(func(b): return not b.has("out_place") or b.out_place.distance_to(p) > (b.bowl.radius * 3.0 if b.bowl else b.width * 2.0) + r * 2)
	var clear := func(p: Vector2, r: float) -> bool:
		return (ride.map.route.is_empty() or free.call(p, r)) and land.bowls.all(func(b): return Vector2(b.x, b.y).distance_to(p) > b.w * 3.0 + r * 2) and solar.bodies.all(func(b): return b.place.distance_to(p) > b.width * 2.0 + b.size * maxf(1.0, b.rings) + r * 2)
	var last := ride.way[-1]
	for w in ride.loops:      # The wells we go round. Where no planet lies, a small body does.
		if not w.has("body"):
			land.add(Vector4(w.x, w.z, w.depth, w.radius), (w.from + w.to) / 2, Vector2.ZERO)
	var d := 0.0
	while d < last:           # Others further out.
		var t := ride.time_at(d)
		var p: Vector2 = ride.place(t) + right_of(ride.heading_at(t)) * dice.randf_range(55, 190) * (1 if dice.randf() < 0.5 else -1)
		var r := dice.randf_range(7, 18)
		var apart := true
		var goes: Vector2 = solar.orbiting(p, t)
		for way in [-1.0, 1.0]:    # It goes on round the Sun meanwhile, and must not come into our way at any time it can be seen.
			var since := 0.0
			while apart and since < 240 and since * goes.length() < Land.REACH + Land.DRIFTS * 1.5:
				var left: float = ride.place(t + way * since).distance_to(p + goes * way * since) - 20 - r * 2
				apart = left > 0
				since += maxf(0.4, left / 60)
		if apart and clear.call(p, r) and not ride.in_bowl(t):
			land.add(Vector4(p.x, p.y, r * dice.randf_range(1.0, 1.5), r), t, goes)
		d += dice.randf_range(55, 90) * sparse(t)


## Fewer small things where we fly by them.
func sparse(t: float) -> float:
	return clampf(ride.speed_at(t) / 16.0, 1.0, 6.0)


## The great wells near a place at a moment, counted from the corner.
func set_bowls(p: Vector2, t: float) -> void:
	land.bowls.clear()
	for b in ride.bowls:
		var w := solar.bowl_at(b, t)
		if Vector2(w.x, w.y).distance_to(p) < w.w * Land.PULL + 330:
			land.bowls.append(Vector4(w.x - zero.x, w.y - zero.y, w.z, w.w))


func place_notes() -> void:
	var run := 0
	var trick := 0
	for i in map.drums.size():
		var fill: bool = map.drums[i].kind == "fill"
		var goes_on: bool = fill and i > 0 and map.drums[i - 1].kind == "fill" and map.drums[i].time - map.drums[i - 1].time < 0.6
		run = run + 1 if goes_on else 0
		fill_step.append(run)
	for i in map.notes.size():
		var n := map.notes[i]
		var h := fposmod(sin(i * 127.1) * 43758.5, 1.0)
		var level: float = ride.held(n.time, func(s): return s.level)
		var pace := maxf(22, ride.pace(level))
		if ride.map.route:
			pace = clampf(ride.speed_at(n.time), 22, 90 if n.time > ride.sun_time else 36)
		var far := pace * (1.0 + 0.9 * h)
		var bends := absf(ride.heading_at(n.time + 0.25) - ride.heading_at(n.time - 0.05)) / 0.3
		far = minf(far, maxf(18, 1.5 * ride.speed_at(n.time) / maxf(bends, 0.05)))      # Round a well, on this side of its wall.
		var ahead := ride.heading_at(n.time + 0.4)       # Where we look then.
		var p: Vector2 = ride.place(n.time + 0.2) + Vector2(sin(ahead), cos(ahead)) * far + right_of(ahead) * (n.pitch - 0.5) * clampf(far * 0.95, 16, 46)
		var high := NAN
		var seen: float = n.time + 0.15
		while trick < ride.tricks.size() and ride.tricks[trick].to <= seen:
			trick += 1
		if trick < ride.tricks.size() and ride.tricks[trick].from < seen and ride.tricks[trick].height > 0:
			# In a trick it flies through what we face just then, be it sheet or sky.
			var k := ride.tricks[trick]
			var u: float = (seen - k.from) / (k.to - k.from)
			var head := ride.heading_at(seen)
			var view: Basis = Basis.looking_at(Vector3(sin(head), -0.3, cos(head))) * Tricks.view(k.kind, u)
			var to := view * Vector3((n.pitch - 0.5) * 1.1, (h - 0.5) * 0.4, -1) * minf(far, 45)
			p = ride.place(seen) + Vector2(to.x, to.z)
			high = lerpf(k.y0, k.y1, u) + k.height * arc(k.kind, u) + EYES + to.y
		note_high.append(high)
		var size := 2 if n.instrument != "synth" and n.strength > 0.65 else 1
		if level > 0.6 and (n.instrument == "lead" or size == 1):
			size += 1                  # Further ahead at speed, so larger; a solo's notes largest of all.
		note_place.append(Vector3(p.x, p.y, size))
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
	if ride.map.route:
		node.custom_aabb = AABB(Vector3.ONE * -1e6, Vector3.ONE * 2e6)
	rocks.append(node)
	node.material_override = material
	add_child(node)


## Saturn hangs so high that its rings clear the sheet all round.
func lift_rings() -> void:
	for b in ride.bowls:
		if not b.get("rings", false):
			continue
		var body: Dictionary = solar.bodies[solar.bodies.find_custom(func(o): return o.name == b.body)]
		set_bowls(body.place, body.time)
		land.near = PackedVector4Array(solar.wells_near(body.place, body.time))
		var stands: float = land.height(body.place, PackedVector4Array(solar.wells_of(body, body.time))) + body.size * 1.02
		body.lift = 0.0
		for i in 72:
			for r in [Solar.RAIL.x, Solar.RAIL.y]:
				var on := Solar.on_rings(body, Vector2.from_angle(i * TAU / 72), r)
				body.lift = maxf(body.lift, land.height(body.place + Vector2(on.x, on.z)) + 3.0 - stands - on.y)
		b.stands = stands + body.lift
		b.host = body


## How high we are at a moment of a jump, from 0 to 1. Thrown clear by a planet, we rise soon and then hang.
static func arc(kind: String, u: float) -> float:
	return 1 - pow(2 * u - 1, 4) if kind == "float" else 4 * u * (1 - u)


## Every jump is a true arc from where it starts to where it lands. The landing is on the music.
func aim_tricks() -> void:
	zero = Vector2.ZERO
	for k in ride.tricks:
		settle(k.from)
		k.y0 = ground(k.from)
		settle(k.to)
		k.y1 = ground(k.to)
		if k.height > 0:          # Higher when a ridge lies between.
			var worst := 0.0
			var steps := maxi(16, int((k.to - k.from) * 3))
			for i in range(1, steps):
				var u := i / float(steps)
				if u < 0.08 and k.kind != "float" or u > 0.92:
					continue
				settle(lerpf(k.from, k.to, u))
				var gap: float = land.height(spot(lerpf(k.from, k.to, u))) + 0.4 - lerpf(k.y0, k.y1, u)
				worst = maxf(worst, gap / arc(k.kind, u))
			k.height = maxf(k.height, worst)


## Makes the sheet as it is at a moment, round the place where we are.
func settle(t: float) -> void:
	var p := ride.place(t)
	land.sun = solar.sun - zero
	set_bowls(p, t)
	var wells := solar.wells_near(p, t, zero) + land.wells_near(p, t, zero)
	var c := overtaking(t)
	if c:                      # Its mass goes with it.
		wells.push_front(Vector4(c.place.x, c.place.y, 3.0 * c.near, 5.0))
	land.ease_in(p - zero, wells)


## The comet that overtakes us at a moment, if there is one. It goes the way we go, faster, so that its
## pull takes us along: what space flight calls a gravity assist.
func overtaking(t: float) -> Dictionary:
	for b in ride.boosts:
		var since: float = t - b.time
		if since > -1.0 and since < 3.4:
			var h := ride.heading_at(b.time)
			var fast: float = ride.speed_at(b.time - 0.2) * (1 + Ride.BOOST) + 7
			var p: Vector2 = ride.place_from(b.time, zero) + Vector2(sin(h), cos(h)) * fast * since + right_of(h) * b.side * PASSES.x
			return {place = p, near = smoothstep(-1.0, -0.6, since) * (1 - smoothstep(2.4, 3.4, since)), way = Vector2(sin(h), cos(h))}
	return {}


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
	sheet.custom_aabb = AABB(Vector3(-270, -400, -270), Vector3(540, 800, 540))
	sheet.material_override = sheet_look
	sheet.sorting_offset = -1000          # Drawn before the lights that hang over it.
	add_child(sheet)
	sheet_look.set_shader_parameter("cell", CELL)
	sheet_look.set_shader_parameter("sun", solar.sun)
	sheet_look.set_shader_parameter("start", land.start)

	stars_look = shader("stars")
	stars.mesh = load("res://space_time/sky/stars.res")
	stars.material_override = stars_look
	stars.basis = Basis(Vector3.UP, -deg_to_rad(AHEAD)).scaled(Vector3.ONE * 1600)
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
	camera.far = 1700
	add_child(camera)
	camera.make_current()

	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	place_rocks(dice)
	make_stones()
	for body in solar.bodies:
		make_world(body, {})
		for m in body.moons:
			make_world(body, m)

	comets.transform_format = MultiMesh.TRANSFORM_3D
	comets.use_colors = true
	comets.use_custom_data = true
	comets.mesh = tail()
	comets.instance_count = LIGHTS * 2
	comets.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	var flock := MultiMeshInstance3D.new()
	flock.multimesh = comets
	flock.material_override = comet_look
	add_child(flock)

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
		if crowd > 0.05 and ride.bowls.all(func(b): return absf(p.distance_to(Vector2(b.x, b.z)) - b.radius) > 6.0) and solar.bodies.all(func(b): return b.place.distance_to(p) > b.size * maxf(1.3, b.rings) + 2):
			put.call(Vector3(p.x, land.bottom(Vector4(p.x, p.y, 0, 0)) + dice.randf_range(1.0, 10.0), p.y), size, t)
		d += dice.randf_range(9, 18) * lerpf(1.0, 0.13, crowd)
	var rock := SphereMesh.new()
	rock.radius = 1
	rock.height = 2
	rock.radial_segments = 9
	rock.rings = 5
	many(rock, globe_look, places, colors, moves)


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


## The rocks we step on, in the asteroid belt. A few are enough: each takes the place of the next one.
func make_stones() -> void:
	if ride.stones.is_empty():
		return
	for i in STONES:
		var ball := SphereMesh.new()
		ball.radius = 1
		ball.height = 2
		ball.radial_segments = 56
		ball.rings = 28
		var look := shader("planet")
		look.set_shader_parameter("kind", 0)
		var gray := Color.from_hsv(0.08 + 0.03 * (i % 3), 0.35, 1.0)
		look.set_shader_parameter("color", gray)
		look.set_shader_parameter("second", gray)
		var node := MeshInstance3D.new()
		node.mesh = ball
		node.material_override = look
		stones.append(node)
		add_child(node)


func show_stones(t: float, bright: float) -> void:
	for node in stones:
		node.visible = false
	for i in ride.stones.size():
		var when: float = ride.stones[i].time
		if when < t - 1.0 or when > t + 9.0:
			continue
		var node := stones[i % STONES]
		if node.visible:
			continue
		var there := ride.place(when)
		var p := there + solar.orbiting(there, when) * (t - when) - zero
		var h := fposmod(sin(i * 127.1) * 43758.5, 1.0)
		node.visible = true
		node.position = Vector3(p.x, land.fall(p) + STONE - 2.6, p.y)
		node.basis = Basis(Vector3.UP, h * TAU) * Basis.from_scale(Vector3(5.6 + h, 2.6, 5.0 + 2 * h))
		node.material_override.set_shader_parameter("to_sun", Vector3(0.35, 0.45, 1))
		node.material_override.set_shader_parameter("turned", h * 40.0)
		node.material_override.set_shader_parameter("level", bright)
		node.material_override.set_shader_parameter("voice", exp(-(t - when) * 1.5) * smoothstep(-0.05, 0.05, t - when))      # It lights up as we touch it.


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
	var axis := Solar.axis_of(body)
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

## Where we are, seen from above: on the way, or on the rings of a planet.
func spot(t: float) -> Vector2:
	var p := ride.place_from(t, zero)
	for b in ride.bowls:
		var w := on_rail(b, t)
		if w > 0:
			var middle := Vector2(b.x, b.z) - zero
			var on := ring_at(b, t)
			p = p.lerp(middle + Vector2(on.x, on.z), w)
	return p


## How much we are on the rings, from 0 to 1.
func on_rail(b: Dictionary, t: float) -> float:
	if not b.has("host") or t < b.from - Ride.ONTO or t > b.to + Ride.ONTO:
		return 0.0
	return smoothstep(b.from - Ride.ONTO, b.from + 0.4, t) * (1 - smoothstep(b.to - 0.2, b.to + Ride.ONTO, t))


func ring_at(b: Dictionary, t: float) -> Vector3:
	var out := (ride.place(t) - Vector2(b.x, b.z)).normalized()
	return Solar.on_rings(b.host, out, lerpf(Solar.RAIL.x, Solar.RAIL.y, smoothstep(b.gap - Ride.OVER, b.gap, t)))


## The height we ride at: the sheet, smoothed a little, or the string, a ring, or a rock.
func ground(t: float) -> float:
	var p := spot(t)
	var h := ride.heading_at(t)
	var dir := Vector2(sin(h), cos(h))
	for s in ride.stones:
		if absf(s.time - t) < 0.12:
			return land.fall(p) + STONE
	for b in ride.bowls:
		if b.has("host") and t >= b.from - 0.01 and t <= b.to + 0.01:
			return b.stands + ring_at(b, t).y
	var even := 0.0
	for k in [-5.0, -2.5, 0.0, 2.5, 5.0]:
		even += land.height(p + dir * k) / 5
	var here := land.height(p)
	var y := even + 0.35 * log(1 + exp((here - 0.15 - even) / 0.35))
	for s in strings:
		y = lerpf(y, s.y + land.fall(p), smoothstep(s.from - 0.9, s.from - 0.05, t) * (1 - smoothstep(s.to + 0.05, s.to + 1.0, t)))
	return y


## Our height, and how much of it is air.
func way_up(t: float) -> Vector2:
	for k in ride.tricks:
		if k.from > t:
			break
		if t < k.to and k.height > 0:
			var u: float = (t - k.from) / (k.to - k.from)
			var up: float = k.height * arc(k.kind, u)
			return Vector2(lerpf(k.y0, k.y1, u) + up, up)
	var y := ground(t)
	if t > ride.sun_time:         # Too fast for the sheet: it curves away from under us, and we fly.
		var away := smoothstep(ride.sun_time + LEAVES.x, ride.sun_time + LEAVES.y, t)
		return Vector2(lerpf(y, land.fall(spot(t)) + FLIGHT, away), FLIGHT * away)
	return Vector2(y, 0)


## The same, with the push of a jump and of a landing spread over the time that legs take.
func height_at(t: float) -> Vector2:
	var legs := 0.0                # Longer after a higher jump.
	for k in ride.tricks:
		if k.from > t + 0.9:
			break
		if k.height > 0:           # They come in by degrees, before the jump is within their reach.
			var most := clampf(0.2 + k.height * 0.008, 0.25, 0.45)
			legs = maxf(legs, most * (1 - smoothstep(0.8, 1.8, minf(absf(t - k.from), absf(t - k.to)) / most)))
	if legs == 0:
		return way_up(t)
	var sum := Vector2.ZERO
	for i in range(-3, 4):
		sum += way_up(t + i * legs / 4) * (4 - absi(i)) / 16.0
	return sum


func show_at(t: float) -> void:
	var began := Time.get_ticks_usec()
	var level := ride.held(t, func(s): return s.level)
	var dim := smoothstep(-0.5, 3.0, t) * (1 - smoothstep(map.length - (9.0 if ride.sun_time < INF else 4.0), map.length - 0.3, t))
	var bright := lerpf(0.42, 1.08, level) * dim
	var voice := map.singing(t)
	var far := ride.place(t)
	zero = (far / GRID).round() * GRID if map.route else Vector2.ZERO
	settle(t)
	for node in rocks:
		node.position = Vector3(-zero.x, 0, -zero.y)
	var p := spot(t)
	var h := ride.heading_at(t)
	var rail := 0.0
	var ring: Dictionary = {}
	for b in ride.bowls:
		if on_rail(b, t) > rail:
			rail = on_rail(b, t)
			ring = b
	if ring:
		var on := ring_at(ring, t + 0.03) - ring_at(ring, t - 0.03)
		h = lerp_angle(h, atan2(on.x, on.z), rail)
	var dir := Vector2(sin(h), cos(h))
	var side := right_of(h)

	# The ride.
	var air := 0.0
	var moves := Basis.IDENTITY
	var slide := rail
	var bend := 0.0
	var floating := 0.0
	var landed := {}
	for k in ride.tricks:
		if k.from > t + 1:
			break
		if t < k.to + 6:
			var u := clampf((t - k.from) / (k.to - k.from), 0, 1)
			if k.height > 0:
				air = maxf(air, smoothstep(-0.7, 0.7, t - k.from) * (1 - smoothstep(-0.7, 0.7, t - k.to)))
				bend = maxf(bend, 0.6 * smoothstep(-1.0, -0.2, t - k.from) * (1 - smoothstep(-0.2, 0.15, t - k.from)))     # Down, to jump.
			if u > 0 and u < 1:
				moves *= Tricks.view(k.kind, u)
				if k.kind == "float":
					floating = smoothstep(0.0, 0.12, u) * (1 - smoothstep(0.88, 1.0, u))
			if t >= k.to and k.height > 0:
				landed = k
				moves *= Tricks.after(k.kind, t - k.to)
				var s: float = (t - k.to) * 4
				bend = maxf(bend, s * s * exp(2 - 2 * s) * minf(1, k.height / 14))
	for s in strings:
		slide += smoothstep(s.from - 0.8, s.from - 0.1, t) * (1 - smoothstep(s.to + 0.1, s.to + 0.9, t))
	var bowl := 0.0
	var turned := 0.0                 # Which way we look aside, and how far.
	for b in ride.bowls:
		var k := smoothstep(b.from - 0.5, b.from + 2, t) * (1 - smoothstep(b.to - 1.5, b.to + 1, t))
		bowl = maxf(bowl, k)
		turned += k * signf(b.turns) * (0.62 if b.get("rings", false) else 0.25)
	turned += clampf(ride.heading_at(t + 1.0) - ride.heading_at(t), -0.9, 0.9) * (1 - rail)      # Into the turn, before we are there.
	var round_sun := smoothstep(ride.sun_time - 4.5, ride.sun_time - 1.2, t) * (1 - smoothstep(ride.sun_time + 1.2, ride.sun_time + 3.5, t))
	if round_sun > 0:                 # Down before the lowest point, and up through it: the push that throws us out.
		turned -= round_sun * 0.75
		bend = maxf(bend, smoothstep(-2.2, -0.35, t - ride.sun_time) * (1 - smoothstep(-0.25, 0.3, t - ride.sun_time)))
	var away := smoothstep(ride.sun_time + LEAVES.x, ride.sun_time + LEAVES.y, t) if t > ride.sun_time else 0.0
	air = maxf(air, away)
	var steep := 0.0
	var lean := 0.0
	for k in [3.0, 6.0]:
		steep += (land.height(p + dir * k * 1.5) - land.height(p - dir * k)) / (k * 2.5) / 2
		lean += (land.height(p + side * k * 0.6) - land.height(p - side * k * 0.6)) / (k * 1.2) / 2
	var downhill := (land.fall(p + dir * 6.0) - land.fall(p - dir * 6.0)) / 12.0     # Seen in the air too.
	steep = downhill * 0.5 + (steep - downhill) * (1 - air) * (1 - slide)     # Half of it, so that the way is seen to go down.
	lean *= (1 - air) * (1 - slide)
	if ring:                          # Along the rings, leaning in as the curve asks for.
		var n := Solar.axis_of(ring.host) * Vector3.UP
		steep = lerpf(steep, -(n.x * dir.x + n.z * dir.y) / n.y, rail * (1 - air))
		lean = lerpf(lean, -(n.x * side.x + n.z * side.y) / n.y + 0.34 * signf(ring.turns), rail * (1 - 0.6 * air))
	var forward := Vector3(dir.x, 0, dir.y)
	var right := Vector3(side.x, 0, side.y)
	var up := (Vector3.UP - right * lean).normalized()
	var stands := height_at(t)
	var high := stands.y
	var eye := Vector3(p.x, stands.x, p.y) + up * EYES * (1 - bend * 0.4)
	var down := lerpf(0.17, 0.10, level) + minf(high * 0.024, 0.55) * (1 - 0.72 * floating) * (1 - 0.8 * away) + slide * 0.08
	var look := (forward * cos(turned) - right * sin(turned) + Vector3.UP * (steep - down)).normalized()
	var stand := Basis.looking_at(look, up)
	stand = stand * moves
	camera.transform = Transform3D(stand, eye)
	camera.fov = lerpf(62, 74, level) + 9 * maxf(round_sun, away * 0.7)

	# The sheet and its lights.
	sheet.position = Vector3(snappedf(p.x, CELL), land.fall(p), snappedf(p.y, CELL))
	sheet_look.set_shader_parameter("sun", land.sun)
	var fast := maxf(0, ride.speed_at(t) - 26) / 60 * 0.5       # Half a frame of it is blurred, as in film.
	sheet_look.set_shader_parameter("smear", (dir * fast).abs())
	sheet_look.set_shader_parameter("wells", pad(Array(land.near), Land.MOST))
	sheet_look.set_shader_parameter("well_count", land.near.size())
	sheet_look.set_shader_parameter("bowls", pad(land.bowls, 3))
	sheet_look.set_shader_parameter("bowl_count", mini(3, land.bowls.size()))
	sheet_look.set_shader_parameter("level", bright)
	show_zones(t)
	show_notes(t, bright, dim)
	show_drums(t, bright, level)
	var cues := show_cues(t, voice)
	show_big(t, landed)

	sky_look.set_shader_parameter("level", bright)
	for m in [globe_look, comet_look]:
		m.set_shader_parameter("level", bright)
		m.set_shader_parameter("turning", t * 0.05)
	globe_look.set_shader_parameter("cues", cues)
	show_worlds(t, p, bright, cues)
	show_stones(t, bright)
	show_sun(t, p, dim)
	spent = (Time.get_ticks_usec() - began) / 1000.0


## What sounds now, for the panels of the sheet and for the small bodies. Each kind of cue has its own.
## Gives back how strongly there is a kick, a snare, a low note, a high note and a voice.
func show_cues(t: float, voice: float) -> PackedFloat32Array:
	var cues := PackedFloat32Array([0, 0, 0, 0, voice])
	var hits := PackedVector4Array()
	var i := SongMap.first(map.drums, t + 0.0001) - 1
	while i >= 0 and t - map.drums[i].time < 1.8 and hits.size() < HITS:
		var d := map.drums[i]
		var age: float = t - d.time
		var kind: int = HIT_KINDS.get(d.kind, 2)
		if age < [1.6, 0.9, 0.7, 1.8][kind]:
			hits.append(Vector4(kind, age, d.strength, i % 997))
		var beat: float = d.strength * minf(1, age / 0.04) * exp(-age * 5.0)
		if kind == 0:
			cues[0] = maxf(cues[0], beat)
		else:
			cues[1] = maxf(cues[1], beat * (0.6 if kind == 2 else 1.0))
		i -= 1
	sheet_look.set_shader_parameter("hit_count", hits.size())
	hits.resize(HITS)
	sheet_look.set_shader_parameter("hits", hits)
	var tones := PackedVector4Array()
	var colors := PackedVector3Array()
	i = SongMap.first(map.notes, t + 0.0001) - 1
	while i >= 0 and t - map.notes[i].time < 2.0:
		var n := map.notes[i]
		var age: float = t - n.time
		var sounds: float = n.strength * minf(1, age / 0.05) * exp(-age / (0.35 + minf(n.length, 1.5) * 0.4))
		var which := 2 if n.pitch < 0.5 else 3
		cues[which] = maxf(cues[which], sounds)
		if tones.size() < TONES:
			tones.append(Vector4(5.0 + (1.0 - n.pitch) * 32.0, sounds, i % 997, 0))
			colors.append(note_color[i])
		i -= 1
	sheet_look.set_shader_parameter("tone_count", tones.size())
	tones.resize(TONES)
	colors.resize(TONES)
	sheet_look.set_shader_parameter("tones", tones)
	sheet_look.set_shader_parameter("tone_colors", colors)
	sheet_look.set_shader_parameter("cues", Vector4(cues[0], cues[1], cues[2], cues[3]))
	sheet_look.set_shader_parameter("voice", voice)
	return cues


func show_worlds(t: float, p: Vector2, bright: float, cues: PackedFloat32Array) -> void:
	var nth := 0
	var orbits := []
	var seen := lerpf(SEEN, 620.0, smoothstep(ride.sun_time, ride.sun_time + 5, t)) if t > ride.sun_time else SEEN
	var limit := maxf(380.0, seen * 2.2)
	var returning := smoothstep(ride.sun_time + 2, ride.sun_time + 9, t) if t > ride.sun_time else 0.0
	var sun := land.sun
	for w in worlds:
		var body: Dictionary = w.body
		nth += 1
		var at := solar.place_at(body, t) - zero
		var far := at.distance_to(p)
		w.node.visible = far < limit
		if not w.moon and absf(at.distance_to(sun) - p.distance_to(sun)) < 300:
			orbits.append([far, body])
		if far >= limit:
			continue
		var voice: float = cues[(nth + 2) % 4] if w.moon else cues[4]      # The planets sing; every moon follows an instrument.
		var it: Dictionary = w.moon if w.moon else body
		var here := solar.moon_place(body, w.moon, t) - zero if w.moon else at
		var y := land.height(here, own_wells(body, t))
		y += it.size * 1.02 + (0.0 if w.moon else body.get("lift", 0.0))
		if not body.bowl and not it.has("bowl"):             # A small one hangs over its well, high enough to be seen from the way.
			y = maxf(y, lerpf(y, land.fall(here) - 0.2 * it.size, 0.6))
		var size: float = it.size
		if returning > 0 and body.has("out"):       # They stand out of their wells there, to be seen from afar.
			size *= lerpf(1.0, Solar.LARGER, returning)
			y = lerpf(y, maxf(y, land.fall(here) + size * 0.75), returning)
		w.node.transform = Transform3D(w.axis.scaled(Vector3.ONE * size), Vector3(here.x, y, here.y))
		var turned: float = t / DAY * TAU / (absf(w.moon.turn) / DAY if w.moon else body.spin)
		var to_sun := Vector3(sun.x - here.x, 0, sun.y - here.y).normalized() + Vector3(0.35, 0.45, 0)
		for m: ShaderMaterial in [w.look, w.ring, w.belts]:
			if m:
				m.set_shader_parameter("to_sun", to_sun)
				m.set_shader_parameter("turned", fposmod(turned, TAU))
				m.set_shader_parameter("level", bright)
				m.set_shader_parameter("voice", voice)
				m.set_shader_parameter("clear", seen)
		if w.ring and body.name == "Saturn":
			w.ring.set_shader_parameter("cues", Vector4(cues[0], cues[1], cues[2], cues[3]))
		if w.belts:
			w.belts.set_shader_parameter("now", t)
	orbits.sort_custom(func(a, b): return a[0] < b[0])
	var ways := PackedVector4Array()
	for o in orbits.slice(0, ORBITS):
		var c: Color = o[1].color
		var from_sun: float = o[1].place.distance_to(solar.sun)
		var k := 1.0 - smoothstep(200, 290, absf(from_sun - p.distance_to(sun)))
		ways.append(Vector4(c.r * k, c.g * k, c.b * k, from_sun))
	sheet_look.set_shader_parameter("orbit_count", ways.size())
	ways.resize(ORBITS)
	sheet_look.set_shader_parameter("orbits", ways)


## The wells a body and its moons make, counted from the corner.
func own_wells(body: Dictionary, t: float) -> PackedVector4Array:
	var out := PackedVector4Array()
	for o in solar.wells_of(body, t):
		out.append(Vector4(o.x - zero.x, o.y - zero.y, o.z, o.w))
	return out


## The Sun ahead: a star at the outer edge, and nearly nine degrees across at the end.
func show_sun(t: float, p: Vector2, dim: float) -> void:
	var to := (land.sun - p).normalized()
	var slope := (land.fall(p) - land.fall(p + to * 40.0)) / 40.0     # It stands as high above the sheet all the way.
	var stands := lerpf(0.34, 0.20 - slope, smoothstep(0.03, 0.22, solar.au_at(t)))      # Close by it hangs over its well, and we go round under it.
	var size := deg_to_rad(clampf(1.9 * pow(solar.au_at(t), -0.62), 0.22, 21.0))
	sky_look.set_shader_parameter("sun", Vector3(to.x, stands, to.y))
	sky_look.set_shader_parameter("sun_size", size)
	sky_look.set_shader_parameter("sun_level", dim)
	stars.position = camera.position
	stars_look.set_shader_parameter("sun", Vector3(to.x, stands, to.y))
	stars_look.set_shader_parameter("sun_size", size)
	stars_look.set_shader_parameter("level", dim)
	sky_look.set_shader_parameter("time", t)


func show_zones(t: float) -> void:
	var now := 0
	while now + 1 < zones.size() and zones[now + 1].start <= t:
		now += 1
	var from := PackedFloat32Array()
	var colors := PackedVector4Array()
	var out := t > ride.sun_time
	var turning := smoothstep(ride.sun_time, ride.sun_time + 0.8, t) if out else 0.0       # The new color spreads as we swing round.
	var first := zones.find_custom(func(z): return z.start >= ride.sun_time - 0.5)
	for i in ZONES:
		var z := zones[clampi(now - 1 + i, 0, zones.size() - 1)]
		var c := Vector4(z.color.x, z.color.y, z.color.z, z.brightness)
		var begins := -1e6 if not is_finite(z.from) else floorf((z.from - zero.y) / CELL) * CELL
		if out:
			begins = -1e6 if z.start <= ride.sun_time + Ride.WHIP else floorf((zero.y - z.from) / CELL) * CELL
			if turning < 1 and first > 0:
				var old := zones[first - 1]
				c = Vector4(old.color.x, old.color.y, old.color.z, old.brightness).lerp(c, turning)
		from.append(begins)
		colors.append(c)
	sheet_look.set_shader_parameter("zone_way", -1.0 if out else 1.0)
	sheet_look.set_shader_parameter("zone_from", from)
	sheet_look.set_shader_parameter("zone_colors", colors)
	for b in ride.bowls:          # The well being ridden, or the next one.
		if t > b.to + 8 and b != ride.bowls[-1]:
			continue
		var z := zones[b.section if t < b.to + 8 else now]
		sheet_look.set_shader_parameter("bowl_color", Vector4(z.color.x, z.color.y, z.color.z, maxf(0.75, z.brightness)))
		break


func show_notes(t: float, bright: float, dim: float) -> void:
	var places := PackedVector4Array()
	var colors := PackedVector3Array()
	var plucks := PackedVector4Array()
	var eye_at := ride.place(t) - zero
	var over := overtaking(t)
	if over:
		var ice := Color(0.55, 0.78, 1.0)
		var high := land.height(over.place) + PASSES.y
		put_comet(0, Vector3(over.place.x, high, over.place.y), over.way, 27.0, Color(ice, over.near * 1.1))
		places.append(Vector4(over.place.x, over.place.y, 15, over.near * bright))
		colors.append(Vector3(ice.r, ice.g, ice.b))
	var rail: Dictionary = {}
	for b in ride.bowls:
		if on_rail(b, t) > 0.5:
			rail = b
	var railed := strings.any(func(s): return t > s.from - 0.1 and t < s.to + 1)
	var i := SongMap.first(map.notes, t + 0.0001) - 1
	while i >= 0 and t - map.notes[i].time < 2.4 and places.size() < LIGHTS:
		var n := map.notes[i]
		var age: float = t - n.time
		var k: float = minf(1, age / 0.03) * exp(-age / (0.32 + minf(n.length, 1.5) * 0.35)) * n.strength * lerpf(bright, dim, 0.6)
		var size := note_place[i].z
		# It crosses over the sheet, higher for a higher note, and is gone before it reaches us.
		var h := ride.heading_at(n.time)
		var goes := (right_of(h) * (1.0 if fposmod(sin(i * 41.3) * 9173.1, 1.0) < 0.5 else -1.0) * 0.8 + Vector2(sin(h), cos(h)) * 0.6)
		var place := Vector2(note_place[i].x, note_place[i].y) - zero + goes * NOTE_SPEED * (age - 0.2)
		k *= smoothstep(6.0, 14.0, Vector2(place.distance_to(eye_at), 0.0 if is_nan(note_high[i]) else note_high[i] - camera.position.y).length())
		if k > 0.02 and i != without:
			var c := note_color[i]
			var over_sheet: float = land.height(place) + 2.5
			var high: float = over_sheet + n.pitch * clampf(place.distance_to(eye_at) * 0.3, 2.0, 13.0) if is_nan(note_high[i]) else maxf(over_sheet, note_high[i])
			put_comet(places.size(), Vector3(place.x, high, place.y), goes, (7.0 + 5.0 * size) * minf(1, 0.4 + age * 6), Color(c.x, c.y, c.z, minf(1, k * 2.4)))
			places.append(Vector4(place.x, place.y, 5.0 + 2.5 * size, k * 1.3))
			colors.append(note_color[i])
			if railed and n.instrument != "synth" and plucks.size() < PLUCKS:
				plucks.append(Vector4(ride.place(n.time).y - zero.y + 38 - age * 20, k * 1.6, age, n.pitch))
		if rail and plucks.size() < PLUCKS and age < 1.4:
			plucks.append(Vector4(lerpf(1.55, 2.25, n.pitch), minf(1, age / 0.03) * exp(-age * 2.6) * n.strength * 1.5 * dim, age, 0.0 if n.instrument == "synth" else 1.0))
		i -= 1
	comets.visible_instance_count = places.size() * 2
	sheet_look.set_shader_parameter("light_count", places.size())
	places.resize(LIGHTS)
	colors.resize(LIGHTS)
	sheet_look.set_shader_parameter("lights", places)
	sheet_look.set_shader_parameter("light_colors", colors)
	for m in string_look:
		m.set_shader_parameter("pluck_count", plucks.size())
		m.set_shader_parameter("level", bright)
	var plucks_now := plucks.size()
	plucks.resize(PLUCKS)
	for m in string_look:
		m.set_shader_parameter("plucks", plucks)
	if rail:
		for w in worlds:
			if w.ring and w.body == rail.host:
				w.ring.set_shader_parameter("pluck_count", plucks_now)
				w.ring.set_shader_parameter("plucks", plucks)


## Puts a comet in the picture: its head, the way it goes, how long its tail is, and its color and strength.
## The tail points away from the Sun, and lags behind a little as the dust of a real one does.
func put_comet(i: int, at: Vector3, goes: Vector2, long: float, color: Color) -> void:
	var out := (Vector2(at.x, at.z) - land.sun).normalized() - goes * 0.45
	var axis := Vector3(out.x, 0.16, out.y).normalized()
	var x := axis.cross(camera.position - at).normalized()
	comets.set_instance_transform(i * 2, Transform3D(Basis(x * long * 0.15, axis.cross(x), axis * long), at))
	comets.set_instance_color(i * 2, color)
	comets.set_instance_custom_data(i * 2, Color(0, 0, 0, 0))
	var facing := camera.basis
	var wide := 0.7 + long * 0.06
	comets.set_instance_transform(i * 2 + 1, Transform3D(Basis(facing.x * wide, facing.z * wide, facing.y * wide * 2), at - facing.y * wide))
	comets.set_instance_color(i * 2 + 1, color)
	comets.set_instance_custom_data(i * 2 + 1, Color(1, 0, 0, 0))


func show_drums(t: float, bright: float, level: float) -> void:
	var places := PackedVector4Array()
	var colors := PackedVector4Array()
	var i := SongMap.first(map.drums, t - 0.5)
	var here := ride.distance(t)
	while i < map.drums.size() and places.size() < BARS:
		var d := map.drums[i]
		var ahead := ride.distance(d.time) - here
		if ahead > 95:
			break
		var h := ride.heading_at(d.time)
		var p := ride.place(d.time) - zero
		var k: float = bright * lerpf(0.5, 1.0, d.strength) * (1 - smoothstep(55, 95, ahead))
		var c := Vector4(0.25, 0.62, 1.0, 21)
		match d.kind:
			"snare": c = Vector4(1.0, 0.30, 0.62, 21)
			"crash": c = Vector4(1.0, 0.95, 0.85, 62)
			"fill":
				p -= right_of(h) * (15.0 - fill_step[i] * 2.0)
				var hue := Color.from_hsv(fposmod(0.55 + fill_step[i] * 0.045, 1.0), 0.75, 1.0)
				c = Vector4(hue.r, hue.g, hue.b, 3.4)
		# Round a well they are rungs of a track, too short to cross in its middle.
		var bends := absf(ride.heading_at(d.time + 0.1) - ride.heading_at(d.time - 0.1)) / 0.2
		c.w = minf(c.w, maxf(5.0, 0.5 * ride.speed_at(d.time) / maxf(bends, 0.05)))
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
			var p := ride.place(b.time) - zero
			wave = Vector4(p.x, p.y, maxf(0, early) / EARLY * 190, b.strength * (1.0 if early > 0 else 1 + early / 0.5))
	sheet_look.set_shader_parameter("wave", wave)
	var ripple := Vector4(0, 0, 100, 0)
	if landed:
		var p := ride.place(landed.to) - zero
		ripple = Vector4(p.x, p.y, t - landed.to, minf(1.4, landed.height / 14))
	sheet_look.set_shader_parameter("ripple", ripple)
