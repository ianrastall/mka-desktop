extends Node3D
## The Space-time canvas: a ship on a joyride through the solar system, from its outer edge in towards the Sun, seen from its nose.
## It dives into the well of each world, is thrown out by it and turns over in the air.
##
## prepare() is given a song's map once. show_at() then draws any moment of the song. The picture
## depends on the map and the time alone, never on the frame before.

const Flight := preload("res://space_time/flight.gd")
const Land := preload("res://space_time/land.gd")
const Solar := preload("res://space_time/solar.gd")
const MusicWay := preload("res://space_time/music_way.gd")

const SCALE := Flight.SCALE   # How much larger than it is worked out everything is.
const SEEN := 450.0          # Seconds before we are at a world, and after it, that it is looked for in the sky.
const EYES := 950.0           # Height of the eyes above the sheet.
const GRID := 7680.0         # The picture is counted from a corner this far apart, so that a long way loses no fineness.
const WELLS := 64            # As many as sheet.gdshader takes.
const VIEW := 24000.0 * SCALE        # How far the sheet is seen.
const OUT := 60000.0 * SCALE         # What is further away than this is drawn here, as large as it looks from there.
const LEADS := 1.6            # A beat strikes in the lines as far ahead as we go in so many seconds.
const BASS := 52.0            # Notes under this one, the E below middle C, are the bass.
const PLACES := 256           # Into how many places the way to there is cut.
const LOOKS := 0.88           # We look where we shall be in so many seconds: among the lights.
const LIT_WITHIN := 0.62     # The lights are never further from the middle of the picture than this, in radians.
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
var stars := MeshInstance3D.new()
var stars_look := ShaderMaterial.new()
var worlds: Array[Dictionary] = []      # it (from solar.gd), node, look, air, ring
var beats_picture: ImageTexture
var beats_now: Image                    # What is in it at the moment shown.
var colors: Array[Color] = []           # Of each section
var music: MeshInstance3D               # The music painted on our way: music_way.gd. Only where a song brings it.
var labels: Control                      # What is written over the picture: labels.gd. Only where a song asks for it.
var sun_way := Vector3.FORWARD          # Where the Sun stands at the moment shown.
var now := {}                           # Where we truly are at the moment shown: see journey.gd.


## The flight takes seconds to work out for a long mix. It touches nothing on the screen, so another thread may do it: plan(), then prepare().
static func plan(song: SongMap) -> Dictionary:
	song.route = Solar.usable(song.route, song.length)
	var its_flight := Flight.new(song)
	return {flight = its_flight, solar = Solar.new(its_flight)}


func prepare(song: SongMap, planned := {}) -> void:
	map = song
	if planned.is_empty():
		planned = plan(song)
	flight = planned.flight
	solar = planned.solar
	color_sections()
	beats_picture = ImageTexture.create_from_image(Image.create_empty(PLACES, 1, false, Image.FORMAT_RGB8))
	build()
	if MusicWay.can_paint(map):
		music = MusicWay.new()
		music.open(self)
	if map.show:
		labels = load("res://space_time/labels.gd").new()
		labels.open(map.show, self)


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


func shader(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://space_time/%s.gdshader" % path)
	return m


func picture(name_: String) -> Texture2D:
	return load("res://space_time/surfaces/" + name_)


func build() -> void:
	sheet_look = shader("sheet")
	sky_look = shader("sky")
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
	var world := {it = it, node = node, look = look, air = null, ring = null, at = Vector3.ZERO, looks = 0.0, after = it.from - SEEN, until = it.to + SEEN}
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
	worlds.append(world)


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
	var heard := 1.0 - flight.drama.dark(t)      # Where there is nothing to hear, nothing lights up.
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
		to.y -= to.length() * 0.10             # The ground just ahead, where the beats light up, stays in the picture.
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
	camera.fov = lerpf(60, 84, smoothstep(500, 2100, speed / SCALE)) + 9.0 * rush * shown * heard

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

	show_beats(t, us, flat_, heard * (0.3 if music else 1.0))
	if music:
		music.show_at(t, us, shown, wells, wells_near(x, z, i).size())
	var to_sun := show_sun(t, x, z, eye, slope, shown)
	sun_way = to_sun
	show_worlds(t, x, z, slope, to_sun, shown)
	if labels:
		labels.show_at(t, 1.0)
	spent = (Time.get_ticks_usec() - began) / 1000.0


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
			out.append(Vector4(w.x - zero_x, w.z - zero_z, w.depth, w.radius if w.body else -w.radius))
	return out


## What the drums have struck in the last moments. Each strike lights the lines at a place well ahead of us. The place lies still on
## the sheet, so the light comes towards us, and it is dimming before it gets here.
func show_beats(t: float, us: Vector2, way: Vector2, heard: float) -> void:
	var sums := PackedVector3Array()
	sums.resize(PLACES)
	var pace := pace_at(t)
	var reach := pace * LEADS * 1.35
	var struck: Array[Dictionary] = []
	for list in [map.drums, map.notes]:       # Where no drum plays, the bass strikes as the kick does, and the higher notes softly.
		var n := SongMap.first(list, t + 0.0001) - 1
		while n >= 0 and t - list[n].time < LEADS * 1.5:
			if list == map.drums or not drums_near(list[n].time):
				struck.append({time = list[n].time, strength = list[n].strength, kind = list[n].kind} if list == map.drums else {time = list[n].time, strength = 0.8, kind = "kick" if list[n].tone < BASS else "note"})
			n -= 1
	for d in struck:
		if d.time > silent.x and d.time < silent.y:
			continue
		var gone := Vector2(flight.at_x(t) - flight.at_x(d.time), flight.at_z(t) - flight.at_z(d.time)).length()
		var first := pace_at(d.time) * LEADS            # How far ahead of us it struck,
		var place := first - gone                       # and where that is now.
		var wide := maxf(pace * 0.05, 520.0)
		if place < -wide * 2.0:
			continue
		var bright: float = d.strength * (0.75 + 0.75 * exp(-(t - d.time) / 0.10)) * smoothstep(0.03, 0.45, place / first)
		var kind := Vector3(1, 0, 0) if d.kind == "kick" else Vector3(0, 0, 1.0) if d.kind == "note" else Vector3(0, 0, 0.6) if d.kind == "other" else Vector3(0, 1, 0)
		for k in range(maxi(0, int((place - wide * 2.0) / reach * PLACES)), mini(PLACES, int((place + wide * 2.0) / reach * PLACES) + 1)):
			var off := ((k + 0.5) / PLACES * reach - place) / wide
			sums[k] = sums[k].max(kind * bright * exp(-off * off))
	var bytes := PackedByteArray()
	bytes.resize(PLACES * 3)
	for k in PLACES:
		for c in 3:
			bytes[k * 3 + c] = int(clampf(sums[k][c] / 1.5, 0.0, 1.0) * 255.0)
	beats_now = Image.create_from_data(PLACES, 1, false, Image.FORMAT_RGB8, bytes)
	beats_picture.update(beats_now)
	# Our way bends as the next second of it does.
	var later := flight.ahead_at(t + 0.9)
	var looks: Array[ShaderMaterial] = [sheet_look]
	for w in worlds:
		if w.it.name == "Saturn":
			looks.append(w.ring)
	for m in looks:
		m.set_shader_parameter("beats", beats_picture)
		m.set_shader_parameter("struck", heard)
		m.set_shader_parameter("reach", reach)
		m.set_shader_parameter("us", us)
		m.set_shader_parameter("way", way)
		m.set_shader_parameter("bend", -way.angle_to(Vector2(later.x, later.z)) / (flight.speed_at(t) * 0.9))


## Whether a drum strikes within two seconds of a moment.
func drums_near(t: float) -> bool:
	var n := SongMap.first(map.drums, t - 2.0)
	return n < map.drums.size() and map.drums[n].time < t + 2.0


## How fast we go in the next second.
func pace_at(t: float) -> float:
	var sum := 0.0
	for k in 6:
		sum += flight.speed_at(t + k * 0.22) / 6
	return clampf(sum, 500 * SCALE, 2600 * SCALE)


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
	sky_look.set_shader_parameter("egg", egg(to))
	sky_look.set_shader_parameter("sun_level", shown)
	sky_look.set_shader_parameter("level", shown)
	sky_look.set_shader_parameter("time", t)
	stars.position = camera.position
	stars_look.set_shader_parameter("sun", to)
	stars_look.set_shader_parameter("sun_size", size)
	stars_look.set_shader_parameter("level", shown)
	return to


## How much a ball in that direction is drawn out by the wide view, and which way: across the line to it, away from the middle.
func egg(to: Vector3) -> Vector4:
	var ahead := -camera.basis.z
	var c := ahead.dot(to)
	var out := (to * c - ahead)
	if c < 0.05 or out.length() < 1e-4:
		return Vector4(1, 0, 0, 0)
	out = out.normalized()
	return Vector4(out.x, out.y, out.z, 1.0 - maxf(c, 0.5))


static func facing(z: Vector3) -> Basis:
	var x := Vector3.UP.cross(z).normalized()
	return Basis(x, z.cross(x), z)


func show_worlds(t: float, x: float, z: float, slope: float, to_sun: Vector3, shown: float) -> void:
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
		var drawn := egg((w.at - camera.position).normalized())
		for m: ShaderMaterial in [w.look, w.air, w.ring]:
			if m:
				m.set_shader_parameter("to_sun", to_sun)
				m.set_shader_parameter("turned", turned(it, t))
				m.set_shader_parameter("level", level)
				if it.name != "Saturn":        # We fly over its rings, which must lie where they are.
					m.set_shader_parameter("egg", drawn)
		if w.ring and it.name == "Saturn":
			var leg: Dictionary = flight.legs[it.leg]
			w.ring.set_shader_parameter("size", size)
			var over: int = 1 if leg.rings and t > leg.from - 5 and t < leg.to + 4 else 0
			if w.ring.render_priority != over:        # While we are over them they always lie over the sheet, or the two would change places from one frame to the next.
				w.ring.render_priority = over
			w.ring.set_shader_parameter("through", 1.0 - smoothstep(leg.from - 6, leg.from - 4, t) * (1 - smoothstep(leg.to + 1, leg.to + 3, t)) if leg.rings else 1.0)
	sheet_look.set_shader_parameter("to_sun", to_sun)


# ---------------------------------------------------------------- for the display
