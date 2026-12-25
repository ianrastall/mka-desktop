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
const GUY_TALL := 0.24       # His height, in radii of the moon he stands on. A true one could not be seen.
const SEEN := 450.0          # Seconds before we are at a world, and after it, that it is looked for in the sky.
const EYES := 950.0           # Height of the eyes above the sheet.
const GRID := 7680.0         # The picture is counted from a corner this far apart, so that a long way loses no fineness.
const WELLS := 64            # As many as sheet.gdshader takes.
const VIEW := 24000.0 * SCALE        # How far the sheet is seen.
const FAR := 90000.0 * SCALE         # How far a small body is seen.
const OUT := 60000.0 * SCALE         # What is further away than this is drawn here, as large as it looks from there.
const LEADS := 1.6            # A row lights up as far ahead as we go in so many seconds.
const LOOKS := 0.88           # We look where we shall be in so many seconds: among the lights.
const LIT_WITHIN := 0.62     # The lights are never further from the middle of the picture than this, in radians.
const ROWS := 15             # Rows of lit squares a second,
const KEPT := 72             # how many are in sight,
const PAST := 40             # and how many of those have been heard. lights.gdshaderinc has the same numbers.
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
var heaven := Basis()                   # How the stars, and the poles of the worlds, lie in the picture.
var rock_look := ShaderMaterial.new()
var dust_look := ShaderMaterial.new()
var stars := MeshInstance3D.new()
var stars_look := ShaderMaterial.new()
var worlds: Array[Dictionary] = []      # it (from solar.gd), node, look, air, ring, belts
var patches: Array[MultiMeshInstance3D] = []
var comet := MultiMesh.new()
var comet_look := ShaderMaterial.new()
var comets: Array[Dictionary] = []      # time, side: when one flies beside us
var guy := MeshInstance3D.new()          # A friend's wish: a man who stands on a moon now and then, far off, smiles and waves.
var guy_look := ShaderMaterial.new()
var guy_stands: Array[Dictionary] = []  # world, spot (on its surface, before it turns), from, to
var with_guy := true
var rows := PackedByteArray()           # The sound in rows of 17: the lanes, and a big moment in the last one.
var sound_picture: ImageTexture
# Four columns, one for each man, and in them a light for every beat that he is on. From left to right (Ian, 2026-12-24).
const MEN := {"Ad-Rock": Vector3(0.0, 0.80, 0.78), "Mike D": Vector3(1.0, 0.03, 0.03), "MCA": Vector3(0.46, 0.08, 1.0), "Mix Master Mike": Vector3(0.05, 0.85, 0.06)}
const BEATS_AHEAD := 3        # A beat lights up a measure of travel ahead of us.
const BEATS_KEPT := 24        # Beats in sight, and how many of those have been heard. lights.gdshaderinc has the same numbers.
const BEATS_PAST := 8
var beats := PackedFloat64Array()       # When each beat begins, also where nothing beats for a while.
var on := PackedByteArray()             # Four for each beat: how much each man is on, 255 for the one who leads.
var from_side := PackedByteArray()      # And from which side his light comes in: 1 left, 2 right, 0 all at once.
var men_picture: ImageTexture
var loudness := PackedFloat32Array()
var colors: Array[Color] = []           # Of each section
var now := {}                           # Where we truly are at the moment shown: see journey.gd.


func prepare(song: SongMap) -> void:
	map = song
	flight = Flight.new(map)
	solar = Solar.new(flight)
	color_sections()
	lay_out_sound()
	lay_out_beats()
	choose_comets()
	build()
	choose_guy()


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


func lay_out_beats() -> void:
	men_picture = ImageTexture.create_from_image(Image.create_empty(2, BEATS_KEPT, false, Image.FORMAT_RGBA8))
	if map.turns.is_empty() or map.beats.size() < 16:
		return
	var usual := 0.6
	for k in map.beats.size():
		if k:                          # Where the beat rests, its length goes on.
			var gap := map.beats[k] - map.beats[k - 1]
			var parts := maxi(1, roundi(gap / usual)) if gap > usual * 1.7 else 1
			for p in range(1, parts):
				beats.append(map.beats[k - 1] + gap * p / parts)
			usual = lerpf(usual, clampf(gap / parts, 0.3, 1.2), 0.2)
		beats.append(map.beats[k])
	on.resize(beats.size() * 4)
	from_side.resize(on.size())
	if not map.men.is_empty():            # Heard beat by beat, also who answers and who joins in.
		for w in map.men:
			var k := beat_index(w[0])
			for man in 4:
				on[k * 4 + man] = maxi(on[k * 4 + man], roundi(255 * clampf(w[man + 1], 0, 1)))
		pass_on()
		return
	var names := MEN.keys()
	for w in map.turns:
		var man := names.find(w.name)
		var k := maxi(0, beats.bsearch(w.from) - 1)
		while man >= 0 and k + 1 < beats.size() and beats[k] < w.to:
			var shared: float = minf(w.to, beats[k + 1]) - maxf(w.from, beats[k])
			if shared > 0.3 * (beats[k + 1] - beats[k]):       # He is on this beat, and does not only run over into it.
				on[k * 4 + man] = 255
			k += 1
	pass_on()


## The beat that begins nearest to a moment.
func beat_index(t: float) -> int:
	var k := clampi(beats.bsearch(t), 1, beats.size() - 1)
	return k if beats[k] - t < t - beats[k - 1] else k - 1


## When one man takes over from another or joins him, his light comes in from the side of the one who was on.
func pass_on() -> void:
	for k in range(1, beats.size()):
		for man in 4:
			if on[k * 4 + man] == 0 or on[k * 4 - 4 + man] > 0:
				continue
			var nearest := 9
			for other in 4:
				if on[k * 4 - 4 + other] > 0 and absi(other - man) < nearest:
					nearest = absi(other - man)
					from_side[k * 4 + man] = 1 if other < man else 2


## Which beat it is, and how much of it has gone.
func beat_at(t: float) -> float:
	var k := clampi(beats.bsearch(t, false) - 1, 0, beats.size() - 2)
	return k + (t - beats[k]) / (beats[k + 1] - beats[k])


func beat_time(b: float) -> float:
	var k := clampi(int(floorf(b)), 0, beats.size() - 2)
	return lerpf(beats[k], beats[k + 1], b - k)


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
	# A quiet part is not to go dark: against the loudest within some seconds, what sounds is raised, by as much as double.
	var peaks := PackedFloat32Array()
	peaks.resize(many)
	for i in many:
		var most := 0
		for lane in L:
			most = maxi(most, rows[i * (L + 1) + lane])
		peaks[i] = most / 255.0
	var held := 0.0
	for i in many:
		held = maxf(peaks[i], held * 0.985)
		peaks[i] = held
	held = 0.0
	for i in range(many - 1, -1, -1):
		held = maxf(peaks[i], held * 0.985)
		var gain := clampf(0.95 / maxf(held, 0.05), 1.0, 2.2)
		for lane in L:
			rows[i * (L + 1) + lane] = mini(255, int(rows[i * (L + 1) + lane] * gain))
	for b in map.big:
		var i := int(b.time * ROWS)
		for k in 2:
			if i + k < many:
				rows[(i + k) * (L + 1) + L] = int(255 * clampf(b.strength, 0.5, 1.0))
	sound_picture = ImageTexture.create_from_image(Image.create_empty(L + 1, KEPT, false, Image.FORMAT_R8))


## On the ground of a moon we come past, or of Mercury, where the edge of it stands clear in the picture. Not on each of them.
func choose_guy() -> void:
	var last := -1000.0
	for w in worlds:
		var it: Dictionary = w.it
		if it.name == "" or w.air or it.name in ["Mars", "Deimos"] or it.from - last < 90.0 or solar.journey.stops.all(func(o): return o.name != it.name or o.size <= 0):
			continue
		var best := {}
		for k in 14:
			var t: float = it.from - 4.0 + (it.to - it.from + 6.0) * k / 13.0
			show_at(t)
			if not w.node.visible or flight.stunt_at(t).kind:
				continue
			var to_us: Vector3 = camera.position - w.node.position
			var radius: float = w.node.basis.x.length()
			var way := to_us.normalized()
			var up := (camera.basis.y - way * camera.basis.y.dot(way)).normalized()
			var edge := acos(clampf(radius / to_us.length(), 0.0, 1.0))
			for turn: float in [0.0, -0.35, 0.35, -0.7, 0.7, -1.05, 1.05]:
				var out := up.rotated(way, turn)
				var spot := (way * cos(edge - 0.05) + out * sin(edge - 0.05)).normalized()
				var at: Vector3 = w.node.position + spot * radius
				var seen := camera.transform.affine_inverse() * at
				var high := -seen.z * tan(deg_to_rad(camera.fov) / 2)
				if seen.z >= 0 or spot.dot(w.look.get_shader_parameter("to_sun")) < 0.25:
					continue
				var place := Vector2(seen.x / high / (16.0 / 9.0), seen.y / high)
				var tall := radius * GUY_TALL / high / 2          # Against the height of the picture.
				if absf(place.x) > 0.86 or place.y > 0.46 or place.y < -0.55 or tall < 0.008:
					continue
				var worth := 1.0 - absf(turn) * 0.8 - absf(place.x) * 0.3 - absf(tall - 0.016) * 12.0
				if best.is_empty() or worth > best.worth:
					best = {worth = worth, world = w, time = t, spot = Basis(Vector3.UP, turned(it, t)).inverse() * (w.node.basis.orthonormalized().inverse() * spot)}
		if best:
			guy_stands.append(best)
			last = it.from


func axis_of(it: Dictionary) -> Basis:
	return heaven * it.axis if it.get("with_stars", false) else it.axis


## How far a world has turned. A moon keeps the middle of its map towards its planet.
func turned(it: Dictionary, t: float) -> float:
	if it.has("planet"):
		for w in worlds:
			if w.it.name == it.planet:
				var to: Vector3 = axis_of(it).inverse() * Vector3(w.it.x - it.x, 0, w.it.z - it.z)
				return fposmod(atan2(to.x, to.z), TAU)
	return fposmod(t / DAY * TAU / it.spin, TAU)


## We overtake a comet now and then, near enough to the Sun to have a tail.
func choose_comets() -> void:
	var last := -60.0
	for i in range(1, flight.flights.size() - 1):
		var f := flight.flights[i]
		if f.to - f.from > 4.0 and f.full > 0.5 and f.from - last > 150 and f.from < flight.sun_time and solar.au_at(f.from) < 6.0:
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
	stars.custom_aabb = AABB(Vector3.ONE * -2, Vector3.ONE * 4)
	stars.sorting_offset = -2000          # Behind everything.
	add_child(stars)
	# The stars lie as tools/make_sky.gd says; the map of the Milky Way is laid out from the Earth's equator.
	# show_sun() turns both.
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
	for w in worlds:                # A planet that we visit again is at one place at a time.
		for o in worlds:
			if w.it.name and o != w and o.it.name == w.it.name:
				var between: float = (w.it.from + o.it.to) / 2 if o.it.from < w.it.from else (o.it.from + w.it.to) / 2
				if o.it.from < w.it.from:
					w.after = maxf(w.after, between)
				else:
					w.until = minf(w.until, between)
	make_rocks()
	make_dust()
	guy.mesh = QuadMesh.new()
	guy.mesh.size = Vector2(1.3, 1.3)
	guy.mesh.center_offset = Vector3(0, 0.63, 0)      # He stands on his feet.
	guy_look = shader("guy")
	guy.material_override = guy_look
	guy.visible = false
	add_child(guy)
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
	m.instance_count = 450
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
	look.set_shader_parameter("plain", Solar.PLAIN.get(it.name, Vector4.ZERO))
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
	var world := {it = it, node = node, look = look, air = null, ring = null, belts = null, at = Vector3.ZERO, looks = 0.0, after = it.from - SEEN, until = it.to + SEEN}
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
			world.ring.set_shader_parameter("color", Color(0.46, 0.44, 0.43))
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

## How high the ground under us lies that carries the lights: the sheet, or the rings of Saturn while we are over them.
func floor_at(t: float) -> float:
	return lerpf(flight.relief(flight.at_x(t), flight.at_z(t), flight.leg_at(t)), flight.height(t), over_rings(t))


## Where the lights are, seen from us. It is the middle of a second and a half, so that the view does not fall when we are thrown.
func lights_from(t: float, downhill: float) -> Vector3:
	var sum := Vector3.ZERO
	for k in 7:
		var at := maxf(t + (k - 3) * 0.25, 0.0)
		var soon := at + LOOKS
		var x := flight.at_x(soon)
		var z := flight.at_z(soon)
		var there := flight.leg_at(soon)      # The sheet is counted with other wells after a world. We go over to that by degrees.
		var under := floor_at(soon)
		if there + 1 < flight.legs.size():
			var left := smoothstep(flight.legs[there].to - 1.5, flight.legs[there].to, soon) * (1.0 - over_rings(soon))
			under = lerpf(under, flight.relief(x, z, there + 1), left)
		sum += Vector3(x - flight.at_x(at), minf(under, flight.height(soon)) - flight.height(at) - EYES + downhill * 300.0, z - flight.at_z(at)).normalized() * (4 - absi(k - 3))
	return sum.normalized()


## 1 while we are over the rings of Saturn.
func over_rings(t: float) -> float:
	var i := flight.leg_at(t)
	var most := 0.0
	for k in [i - 1, i]:
		if k >= 0 and flight.legs[k].rings:
			var w := flight.legs[k]
			most = maxf(most, smoothstep(w.from - 4.0, w.from, t) * (1 - smoothstep(w.to, w.to + 3.0, t)))
	return most


func show_at(t: float) -> void:
	var began := Time.get_ticks_usec()
	now = solar.journey.at(t)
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
	var high := last_high(t)                  # The last high sound: which one, and how much of it is left.
	var speed := flight.speed_at(t)
	var rush := smoothstep(0.0, 3.0, log(maxf(1.0, now.quick / Solar.Journey.LIGHT)) / log(10.0))     # 1 at a thousand times the speed of light.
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
	for k in [i - 1, i, i + 1]:            # The next may begin before the last is left.
		if k < 0 or k >= flight.legs.size():
			continue
		var w := flight.legs[k]
		var held := smoothstep(w.from - 3.0, w.from + 2.5, t) * (1 - smoothstep(w.to - 2.6, w.to + 0.8, t))
		if held <= 0:
			continue
		var it := world_of(k)
		if it.is_empty() and not w.sun:        # Nothing is there: we look along our way, where the lights are.
			continue
		var to := Vector3(w.x - x, ((it.y if it else -w.depth * 0.5) - flight.height(t)) * 0.75, w.z - z)
		to.y -= to.length() * 0.10             # The ground just ahead, where the squares light up, stays in the picture.
		var off := look.angle_to(to)
		look = look.slerp(to.normalized(), clampf((0.80 if w.sun else 0.72) / maxf(off, 0.05), 0, 0.70) * held).normalized()
	# Whatever else there is, the lights stay in the picture: we look no further away from them than this.
	var lit := lights_from(t, downhill)
	var turned_off := look.angle_to(lit)
	if turned_off > 0.05:
		var kept := -0.08 * log(exp(-turned_off / 0.08) + exp(-LIT_WITHIN / 0.08))      # It nears the limit softly.
		look = look.slerp(lit, clampf(1.0 - kept / turned_off, 0.0, 1.0)).normalized()
	var stunt := flight.stunt_at(t)
	var stand := Basis.looking_at(look, up)
	var eye: Vector3 = Vector3(us.x, flight.height(t) + EYES, us.y) + stand * stunt.beside
	eye.y -= landed(t)
	camera.transform = Transform3D(stand * stunt.turn, eye)
	camera.fov = lerpf(60, 84, smoothstep(500, 2100, speed / SCALE)) + 1.1 * kick * shown * lerpf(0.3, 1.3, full) + 9.0 * rush * shown * heard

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
	sheet_look.set_shader_parameter("kick", kick)
	sheet_look.set_shader_parameter("snare", snare)
	var n := flight.section_at(t)
	var color := colors[n]
	var old := colors[maxi(0, n - 1)]
	sheet_look.set_shader_parameter("line_now", Vector3(color.r, color.g, color.b))
	sheet_look.set_shader_parameter("line_before", Vector3(old.r, old.g, old.b))
	sheet_look.set_shader_parameter("spread", (t - flight.starts[n]) * 5000.0 * SCALE if n else 1e6)
	var wave := Vector4(0, 0, 0, 0)
	if i > 0 or t > flight.legs[0].from:
		var w := flight.legs[i] if t >= flight.legs[i].from else flight.legs[i - 1]
		wave = Vector4(flight.at_x(w.from) - zero_x, flight.at_z(w.from) - zero_z, t - w.from, 0.35 + 2.2 * maxf(0.0, flight.drama.change(w.from)))      # Where the song kicks in, a great one.
	sheet_look.set_shader_parameter("ripple", wave)

	show_sound(t, us, flat_, color, shown * lerpf(0.95, 1.30, full) * heard)
	var to_sun := show_sun(t, x, z, eye, slope, shown)
	sky_look.set_shader_parameter("full", full * heard)
	sky_look.set_shader_parameter("kick", kick)
	stars_look.set_shader_parameter("which", high.x)
	stars_look.set_shader_parameter("hit", high.y * heard * lerpf(0.5, 1.0, full))
	var thrown := Vector3(color.r, color.g, color.b).lerp(Vector3(1.0, 0.45, 0.12), 0.35)      # The color of the light that the sheet throws.
	show_worlds(t, x, z, slope, to_sun, shown, thrown, kick, snare, full * heard)
	show_rocks(x, z, slope, to_sun, shown)
	rock_look.set_shader_parameter("hit", thrown * maxf(snare, 0.7 * kick) * 0.9 * shown)
	show_comet(t, eye, shown)
	show_guy(t, shown)
	dust_look.set_shader_parameter("place", Vector3(fposmod(x, 900), fposmod(flight.height(t) + slope, 900), fposmod(z, 900)))
	dust_look.set_shader_parameter("moves", Vector3(way.x, way.y + downhill, way.z) * speed / 60)
	dust_look.set_shader_parameter("level", shown * lerpf(0.4, 1.3, full) * heard * (1.0 + 1.3 * snare + 0.8 * rush))
	dust_look.set_shader_parameter("tint", Vector3(0.75, 0.80, 0.90).lerp(Vector3(color.r, color.g, color.b), 0.7 * clampf(snare, 0, 1)))
	dust_look.set_shader_parameter("longer", 1.0 + 1.6 * rush)
	spent = (Time.get_ticks_usec() - began) / 1000.0


## The last snare, fill or crash: its number, and how much of it is left.
func last_high(t: float) -> Vector2:
	var i := SongMap.first(map.drums, t + 0.0001) - 1
	while i >= 0 and map.drums[i].kind == "kick":
		i -= 1
	return Vector2(i % 1000, map.drums[i].strength * exp(-(t - map.drums[i].time) / 0.16)) if i >= 0 else Vector2.ZERO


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
	for w: Dictionary in ours + flight.legs.filter(func(o): return o not in ours):
		var far := sqrt((w.x - x) * (w.x - x) + (w.z - z) * (w.z - z))
		if far < w.radius * Land.PULL + VIEW and out.size() < WELLS:
			out.append(Vector4(w.x - zero_x, w.z - zero_z, w.depth, w.radius))
	return out


func show_sound(t: float, us: Vector2, way: Vector2, color: Color, shown: float) -> void:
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
	var high := maxf(0, flight.height(t) - floor_at(t))
	# On the sheet the squares lie still: each row is as long as the way we go while it sounds. We ride towards them.
	var pace := 0.0
	for k in 6:
		pace += flight.speed_at(t + k * 0.22) / 6
	pace = clampf(pace, 500 * SCALE, 2600 * SCALE)
	var larger := 1.0 + high / (500.0 * SCALE)       # Seen from high up they are larger, so that they stay as clear.
	var looks: Array = [sheet_look] + worlds.filter(func(w): return w.it.name == "Saturn").map(func(w): return w.ring)
	for m: ShaderMaterial in looks:
		m.set_shader_parameter("sound", sound_picture)
		m.set_shader_parameter("by_man", not beats.is_empty())
		m.set_shader_parameter("us", us)
		m.set_shader_parameter("way", way)
		m.set_shader_parameter("bend", -bend)
		m.set_shader_parameter("slot", slot)
		m.set_shader_parameter("lane", 600.0 * larger)
		m.set_shader_parameter("row", pace / ROWS * larger)
		m.set_shader_parameter("ahead", pace * LEADS * larger)
		m.set_shader_parameter("reach", pace * LEADS * 1.7 * larger)
		m.set_shader_parameter("color_low", Vector3(1.0, 0.30, 0.04))
		m.set_shader_parameter("color_high", Vector3(color.r, color.g, color.b))
		m.set_shader_parameter("squares", shown * (1.0 - over_rings(t)) if m == sheet_look else shown)      # Not on both at once.
		m.set_shader_parameter("over", high + EYES)
	if beats.is_empty():
		return
	var b := beat_at(t)
	var lasts := (beat_time(b + 4) - beat_time(b - 4)) / 8        # A beat now: the middle of eight.
	var from := int(floorf(b)) - BEATS_PAST
	var lit := PackedByteArray()
	lit.resize(8 * BEATS_KEPT)
	for k in BEATS_KEPT:
		for man in 4:
			var at := (from + k) * 4 + man
			if at >= 0 and at < on.size():
				lit[k * 8 + man] = on[at]
				lit[k * 8 + 4 + man] = from_side[at] * 100
	men_picture.update(Image.create_from_data(2, BEATS_KEPT, false, Image.FORMAT_RGBA8, lit))
	for m: ShaderMaterial in looks:
		m.set_shader_parameter("men", men_picture)
		m.set_shader_parameter("men_colors", MEN.values())
		m.set_shader_parameter("beats_gone", b)
		m.set_shader_parameter("lane", 1700.0 * larger)
		var long := pace * lasts * larger * (1.0 if m == sheet_look else 0.45)      # The rings are flat, and further off a light on them is only a line.
		m.set_shader_parameter("row", long)
		m.set_shader_parameter("ahead", long * BEATS_AHEAD)
		m.set_shader_parameter("reach", long * BEATS_AHEAD * 2.0)


## The Sun ahead: a star at the outer edge, and the greater part of the sky at the end. Gives back where its light comes from.
func show_sun(t: float, x: float, z: float, eye: Vector3, slope: float, shown: float) -> Vector3:
	var far := solar.from_sun(x, z)
	var flat_ := Vector3(solar.sun_x - x, 0, solar.sun_z - z) / maxf(far, 1.0)
	var size := maxf(asin(clampf(Solar.Journey.SUN / Solar.Journey.AU / solar.journey.from_sun(now), 0.0, 1.0)), 0.0008)      # As large as it is from there.
	var to := flat_ + Vector3.UP * 0.30
	if flight.sun_time < INF:              # Close by it hangs over its well, and we swing round it.
		var w := flight.legs[flight.legs.find_custom(func(o): return o.sun)]
		var there := Vector3(solar.sun_x - x, solar.fall(solar.sun_x, solar.sun_z) - slope - w.depth * 0.45 - eye.y, solar.sun_z - z).normalized()
		to = to.normalized().lerp(there, smoothstep(140000 * SCALE, 25000 * SCALE, far) * smoothstep(110, 40, absf(t - flight.sun_time)))
	to = to.normalized()
	# Behind the Sun stand the stars that are truly there, seen from where we are.
	var here: Solar.Journey.Place = now.place
	var truly := here.way_to(Solar.Journey.Place.new())
	heaven = facing(to) * facing(Vector3(truly.y, truly.z, truly.x)).inverse()
	stars.basis = heaven.scaled(Vector3.ONE * 150000 * SCALE)
	var plane_of_orbit := Basis(Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0))
	sky_look.set_shader_parameter("to_equator", Basis(Vector3.RIGHT, deg_to_rad(23.4392911)) * plane_of_orbit * heaven.inverse())
	sky_look.set_shader_parameter("sun", to)
	sky_look.set_shader_parameter("sun_size", size)
	sky_look.set_shader_parameter("sun_level", shown)
	sky_look.set_shader_parameter("level", shown)
	sky_look.set_shader_parameter("time", t)
	stars.position = camera.position
	stars_look.set_shader_parameter("sun", to)
	stars_look.set_shader_parameter("sun_size", size)
	stars_look.set_shader_parameter("level", shown)
	return to


static func facing(z: Vector3) -> Basis:
	var x := Vector3.UP.cross(z).normalized()
	return Basis(x, z.cross(x), z)


func show_worlds(t: float, x: float, z: float, slope: float, to_sun: Vector3, shown: float, thrown: Vector3, kick: float, snare: float, full: float) -> void:
	var lamps: Array[Vector4] = []
	var tints: Array[Vector3] = []
	var journey := solar.journey
	var systems := [Solar.system_of(journey.stops[now.n].name), Solar.system_of(journey.stops[now.n + 1].name)]
	for w in worlds:
		var it: Dictionary = w.it
		var far := maxf(1.0, sqrt((it.x - x) * (it.x - x) + (it.z - z) * (it.z - z)))
		var size: float = it.size
		var away := minf(far, OUT)
		var level := shown
		w.node.visible = false
		if it.name:                      # As large as it looks from where we truly are. While we are there that is as large as it is here.
			if t < w.after or t > w.until or Solar.system_of(it.name) not in systems:
				continue
			w.looks = it.km / maxf(journey.far_from(now, it.name, it.place), it.km * 1.02)
			size = w.looks * away
		else:
			if far > OUT or absf(t - it.from) > 90:
				continue
			level *= smoothstep(OUT, OUT * 0.7, far)
		var close := clampf(size / away * far / it.size, 0.0, 1.0)
		var dx: float = (it.x - x) / far * away
		var dz: float = (it.z - z) / far * away
		var y: float = it.y + solar.fall(it.x, it.z) - slope
		var eye := camera.position.y
		y = eye + (y - eye) / far * away
		y = lerpf(eye + away * 0.07, y, smoothstep(0.0, 1.0, close)) if it.name else y      # Far off it stands over the sheet, as a star does.
		w.at = Vector3(x - zero_x + dx, y, z - zero_z + dz)
		if size / away < 0.0004:
			continue
		w.node.visible = true
		w.node.transform = Transform3D(axis_of(it) * Basis.from_scale(it.shape * size), w.at)
		for m: ShaderMaterial in [w.look, w.air, w.ring, w.belts]:
			if m:
				m.set_shader_parameter("to_sun", to_sun)
				m.set_shader_parameter("turned", turned(it, t))
				m.set_shader_parameter("level", level)
		# The sheet lights them from below. One that fills the picture answers less, or all of it would flash.
		var calm := lerpf(1.0, 0.28, smoothstep(0.12, 0.6, size / away))
		w.look.set_shader_parameter("music", thrown * (0.10 * full + 0.75 * kick * calm))
		if w.air:
			w.air.set_shader_parameter("level", level * (0.9 + 0.7 * kick * calm))
		if w.ring and it.name != "Saturn":
			w.ring.set_shader_parameter("level", level * (1.0 + 2.5 * snare))
		if w.belts:
			w.belts.set_shader_parameter("level", level * (0.55 + 1.3 * kick))
		if w.ring and it.name == "Saturn":
			var leg: Dictionary = flight.legs[it.leg]
			w.ring.set_shader_parameter("size", size)
			var over: int = 1 if leg.rings and t > leg.from - 5 and t < leg.to + 4 else 0
			if w.ring.render_priority != over:        # While we are over them they always lie over the sheet, or the two would change places from one frame to the next.
				w.ring.render_priority = over
			w.ring.set_shader_parameter("through", 1.0 - smoothstep(leg.from - 6, leg.from - 4, t) * (1 - smoothstep(leg.to + 1, leg.to + 3, t)) if leg.rings else 1.0)
		if w.belts:
			w.belts.set_shader_parameter("now", t)
		if far < 14000 * SCALE and lamps.size() < 3:
			lamps.append(Vector4(w.at.x, w.at.z, size, y))
			var c: Color = it.look[1]
			tints.append(Vector3(c.r, c.g, c.b) * shown * close * smoothstep(14000 * SCALE, 9000 * SCALE, far) * (Vector3(0.35, 0.5, 0.8) if it.name in ["Earth", "Neptune", "Uranus"] else Vector3(0.8, 0.62, 0.45)))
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


## He stands where he is and the moon turns with him. When he is behind its edge we do not see him.
func show_guy(t: float, shown: float) -> void:
	guy.visible = false
	for g in guy_stands:
		var w: Dictionary = g.world
		if not with_guy or not w.node.visible or t < w.it.from - 25.0 or t > w.it.to + 20.0:
			continue
		var radius: float = w.node.basis.x.length()
		var up: Vector3 = (w.node.basis.orthonormalized() * (Basis(Vector3.UP, turned(w.it, t)) * g.spot)).normalized()
		var at: Vector3 = w.node.position + up * radius
		var to_us := camera.position - at
		if to_us.dot(up) < -0.06 * radius or (to_us - up * to_us.dot(up)).length() < 1.0:
			continue
		var z := (to_us - up * to_us.dot(up)).normalized()
		var right := up.cross(z)
		var light: Vector3 = w.look.get_shader_parameter("to_sun")
		guy.transform = Transform3D(Basis(right, up, z).scaled_local(Vector3.ONE * radius * GUY_TALL), at)
		guy_look.set_shader_parameter("time", t)
		guy_look.set_shader_parameter("from_side", light.dot(right))
		guy_look.set_shader_parameter("level", shown * smoothstep(-0.05, 0.25, light.dot(up)))
		guy.visible = true
		return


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
		var at: Vector3 = from + way * 1150 * (5.4 - since) + side * (620 + 60 * maxf(0, 4 - since))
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
