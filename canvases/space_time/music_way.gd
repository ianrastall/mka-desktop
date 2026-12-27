extends MeshInstance3D
## The music, painted on the ground along the way we shall go. What sounds now lights up LEAD beats ahead of us and lies still there,
## so that we ride over it, and over the line of each beat on a beat. It is painted from the map alone, wherever that has the line of the bass.
##
## The fire is the bass and nothing else, by one rule for every song: each half tone is the same step to the side, low to the left and
## high to the right. A held note runs straight, a slide bends, a new note is a step. Without a bass there is no fire.
##
## The strip is laid out from ROWS places on our way (row 0 of the picture `path`: place, and which way is right; row 1: how the ground lies
## there, and which beat of the music was painted on it). music_way.gdshader does the rest.

const LEAD := 6.0                # Beats.
const BEYOND := 1.5              # Seconds of our way that are drawn beyond where the music is painted.
const ROWS := 160
const BEHIND := 8
const PIECE := 4                 # The fire is painted so many beats at a time,
const KEPT := 16                 # and so many are in the textures.
const RATE := 30                 # How often a second the count of beats is kept.
const LANES := 32                # Squares across,
const SQUARES := LANES * 16      # and the bytes of a row of them.
const FINE := 128                # Places across for the fire,
const LINES := 32                # and its lines in a beat.
const LEFT := 5.5                # The lane of the lowest tone, 32.7 Hz,
const STEP := 2.0 / 3.0          # and how far each half tone lies from the next.
const BRIGHT := 1.5              # What a full byte of the fire stands for,
const USUAL := 0.672             # and how bright a loud note is after the softening.
const SOFT_ON: Array[float] = [0.0044, 0.0540, 0.2420, 0.3991, 0.2420, 0.0540, 0.0044]
const SOFT_ACROSS: Array[float] = [0.0010, 0.1384, 0.7212, 0.1384, 0.0010]
const KINDS := ["bass", "kick", "snare", "hat", "high"]
const DRUMS := {"kick": [4, 5], "crash": [4, 5], "snare": [2, 3], "fill": [2, 3], "other": [1]}      # The lanes of each at the left. At the right they are the same.
const FIRE := Vector3(1.0, 0.44, 0.13)
const PLAIN := {"line": [0.16, 0.34, 0.8], "bass": [1.0, 0.36, 0.12], "kick": [1, 1, 1], "snare": [0.6, 0.8, 1], "hat": [0.4, 0.58, 1], "high": [0.3, 1, 0.95]}

var ride: Node3D                 # space_time.gd
var map: SongMap
var look := ShaderMaterial.new()
var beats := PackedFloat64Array()   # Which beat we are at, RATE times a second.
var near := PackedByteArray()       # Four rows of squares a beat, each: kind, strength, how much later than its row it strikes.
var high := PackedByteArray()
var pieces := {}                 # What is painted of the fire.
var windows := {}
var first := -1000               # The first beat in the textures.
var path: ImageTexture


static func can_paint(song: SongMap) -> bool:
	return song.bass.size() > 1 and song.beats.size() > 1


func open(its_ride: Node3D) -> void:
	ride = its_ride
	map = ride.map
	count_beats()
	lay_squares()
	look.shader = load("res://space_time/music_way.gdshader")
	fill(0)
	for name_: String in windows:
		look.set_shader_parameter(name_ + "_lines", windows[name_])
	path = ImageTexture.create_from_image(Image.create_empty(ROWS, 2, false, Image.FORMAT_RGBAF))
	look.set_shader_parameter("path", path)
	look.set_shader_parameter("start", ride.solar.start)
	look.set_shader_parameter("kept", float(KEPT))
	look.set_shader_parameter("fire_full", BRIGHT)
	look.set_shader_parameter("rise_full", 255.0 / 5.0)
	look.set_shader_parameter("glow_color", FIRE)
	look.render_priority = 2          # Over the rings of Saturn too.
	mesh = strip()
	material_override = look
	custom_aabb = AABB(Vector3.ONE * -4e5, Vector3.ONE * 8e5)
	sorting_offset = 1000
	ride.add_child(self)


## Which beat it is, and when a beat is. Before the first and after the last they go on as they were.
func counted(t: float) -> float:
	var b := map.beats
	var i := clampi(b.bsearch(t) - 1, 0, b.size() - 2)
	return i + (t - b[i]) / maxf(b[i + 1] - b[i], 0.01)


func time_at(beat: float) -> float:
	var b := map.beats
	var i := clampi(floori(beat), 0, b.size() - 2)
	return b[i] + (beat - i) * (b[i + 1] - b[i])


func count_beats() -> void:
	beats.resize(int((map.length + 20.0) * RATE))
	for k in beats.size():
		beats[k] = counted(k / float(RATE))


## Each strike and each note at its own moment, in the row nearest to it.
func lay_squares() -> void:
	var rows := int(counted(map.length)) * 4 + 8
	near.resize(rows * SQUARES)
	high.resize(rows * SQUARES)
	for d in map.drums:
		var lanes: Array = DRUMS.get(d.kind, DRUMS.other)
		if lanes.size() > 1 and look_at_time(d.time).get("few", false):
			lanes = lanes.slice(0, 1)
		var kind := 1 if d.kind in ["kick", "crash"] else 2 if d.kind in ["snare", "fill"] else 3
		for lane: int in lanes:
			strike(near, d.time, lane, kind, d.strength)
			strike(near, d.time, LANES - 1 - lane, kind, d.strength)
	for n in map.notes:
		if n.instrument == "bass":
			strike(near, n.time, clampi(int(LEFT + (n.tone - 24.0) * STEP), 0, LANES - 1), 0, n.strength)
		else:
			strike(high, n.time, clampi(int(n.tone) - 60, 0, LANES - 1) if n.instrument == "high" else 3 + roundi(n.pitch * (LANES - 7)), 4, n.strength)


func strike(to: PackedByteArray, t: float, lane: int, kind: int, strength: float) -> void:
	var x := counted(t) * 4.0
	var row := floori(x + 0.5)
	var at := row * SQUARES + lane * 16
	if row >= 0 and at + 16 <= to.size() and strength > to.decode_float(at + 4):
		to.encode_float(at, kind)
		to.encode_float(at + 4, strength)
		to.encode_float(at + 8, x - row)


func look_at_time(t: float) -> Dictionary:
	return map.looks[ride.flight.section_at(t)] if map.looks else {}


## The fire over PIECE beats, one byte for each place.
func painted(piece: int) -> PackedByteArray:
	if pieces.has(piece):
		return pieces[piece]
	const MORE := 3                                    # Lines before and after, for the softening.
	var from := piece * PIECE * LINES - MORE
	var many := PIECE * LINES + MORE * 2
	var hard := PackedFloat32Array()
	hard.resize(many * FINE)
	var least := PackedInt32Array()                    # Where something is, line by line.
	var most := PackedInt32Array()
	for k in many:
		var a := time_at((from + k - 0.5) / LINES) * SongMap.LINE_RATE
		var b := time_at((from + k + 0.5) / LINES) * SongMap.LINE_RATE
		var steps := maxi(2, ceili((b - a) * 2.0))
		var was := -1.0
		var lo := FINE
		var hi := -1
		for i in steps + 1:
			var at := lerpf(a, b, i / float(steps))
			var j := roundi(at)
			if at < 0.0 or j * 2 + 1 >= map.bass.size():
				continue
			var c := lane_at(at) * FINE / LANES
			var v := map.bass[j * 2 + 1] / 200.0
			var left := c if was < 0.0 else minf(was, c)
			var right := c if was < 0.0 else maxf(was, c)
			was = c
			if v <= 0.0:
				continue
			for x in range(maxi(ceili(left) - 1, 0), mini(floori(right) + 1, FINE - 1) + 1):
				var here := v * (1.0 - maxf(maxf(left - x, x - right), 0.0))
				if here > hard[k * FINE + x]:
					hard[k * FINE + x] = here
			lo = mini(lo, maxi(ceili(left) - 1, 0))
			hi = maxi(hi, mini(floori(right) + 1, FINE - 1))
		least.append(lo)
		most.append(hi)
	var soft := PackedFloat32Array()                    # Softened across, and from line to line.
	soft.resize(PIECE * LINES * FINE)
	for k in many:
		for x in range(maxi(least[k] - 2, 0), mini(most[k] + 2, FINE - 1) + 1):
			var v := 0.0
			for i in 5:
				var q := x + i - 2
				if q >= 0 and q < FINE:
					v += hard[k * FINE + q] * SOFT_ACROSS[i]
			if v > 0.0:
				for i in range(maxi(0, MORE * 2 - k), mini(7, many - k)):
					soft[(k - MORE * 2 + i) * FINE + x] += v * SOFT_ON[i]
	var got := PackedByteArray()
	got.resize(soft.size())
	for i in soft.size():
		if soft[i] > 0.0:
			got[i] = mini(roundi(soft[i] / USUAL / BRIGHT * 255.0), 255)
	if pieces.size() > 32:
		pieces.clear()
	pieces[piece] = got
	return got


## The lane of the bass at a moment, counted as its line is.
func lane_at(at: float) -> float:
	var i := clampi(int(at), 0, map.bass.size() / 2 - 2)
	return LEFT + lerpf(map.bass[i * 2], map.bass[i * 2 + 2], clampf(at - i, 0.0, 1.0)) / 4.0 * STEP


## Rows of a long picture, empty where it has none.
static func cut(from: PackedByteArray, row: int, count: int, long_: int) -> PackedByteArray:
	var a := maxi(row, 0)
	var b := mini(row + count, from.size() / long_)
	var got := PackedByteArray()
	if row < 0:
		got.resize(mini(-row, count) * long_)
	if b > a:
		got.append_array(from.slice(a * long_, b * long_))
	got.resize(count * long_)
	return got


## Puts the beats from this one on into the textures.
func fill(from: int) -> void:
	if from == first:
		return
	first = from
	var fire := PackedByteArray()
	for k in KEPT / PIECE:
		fire.append_array(painted(from / PIECE + k))
	var row := from * 4
	for it: Array in [["fire", FINE, KEPT * LINES, Image.FORMAT_R8, fire],
			["rise", SongMap.RISE_WIDE, KEPT * SongMap.RISE_BEAT, Image.FORMAT_R8, cut(map.rise, from * SongMap.RISE_BEAT, KEPT * SongMap.RISE_BEAT, SongMap.RISE_WIDE)],
			["near", LANES, KEPT * 4, Image.FORMAT_RGBAF, cut(near, row, KEPT * 4, SQUARES)],
			["high", LANES, KEPT * 4, Image.FORMAT_RGBAF, cut(high, row, KEPT * 4, SQUARES)]]:
		var image := Image.create_from_data(it[1], it[2], false, it[3], it[4])
		if windows.has(it[0]):
			windows[it[0]].update(image)
		else:
			windows[it[0]] = ImageTexture.create_from_image(image)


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


## A color at a moment. It goes over softly from one section to the next.
func color(kind: String, t: float) -> Vector3:
	var sum := Vector3.ZERO
	var n: int = ride.flight.section_at(t)
	for k in range(maxi(n - 1, 0), mini(n + 1, map.sections.size() - 1) + 1):
		var s: Dictionary = map.sections[k]
		var share := (smoothstep(s.start - 3.0, s.start + 3.0, t) if k else 1.0) * (1.0 - smoothstep(s.end - 3.0, s.end + 3.0, t) if k < map.sections.size() - 1 else 1.0)
		var c: Array = map.looks[k][kind] if map.looks else PLAIN[kind]
		sum += Vector3(c[0], c[1], c[2]) * share
	return sum


func beat_at(t: float) -> float:
	var x: float = clampf(t * RATE, 0.0, beats.size() - 1.001)
	return lerpf(beats[int(x)], beats[int(x) + 1], x - int(x)) + minf(t, 0.0) * 2.0


func show_at(t: float, us: Vector2, level: float, wells: PackedVector4Array, many: int) -> void:
	var flight: RefCounted = ride.flight
	var solar: RefCounted = ride.solar
	var now := beat_at(t)
	fill(floori(now / PIECE) * PIECE - BEHIND)
	var span := LEAD / maxf(beat_at(t + 1.0) - now, 0.1) + BEYOND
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
	for kind: String in KINDS:
		kinds.append(color(kind, t))
	look.set_shader_parameter("kinds", kinds)
	look.set_shader_parameter("line_color", color("line", t))
