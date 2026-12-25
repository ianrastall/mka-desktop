extends SceneTree
## Tests where we are and who is on: godot --headless --path canvases -s res://tests/test_journey.gd -- SONG_FOLDER ...
## Each folder must hold a map.json.

const Canvas := preload("res://space_time/space_time.gd")
const Journey := Canvas.Solar.Journey

var failed := 0
var finished := 0         # A script error ends a part without a word, so count those that reach their end.


func check(what: bool, text: String) -> void:
	if not what:
		failed += 1
		print("FAILED: ", text)


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	await process_frame
	beats()
	places()
	for folder in OS.get_cmdline_user_args():
		ride(folder)
	check(finished == 2 + OS.get_cmdline_user_args().size(), "%d parts reached their end" % finished)
	print("All passed" if failed == 0 else "%d failed" % failed)
	quit(mini(failed, 1))


## A light for each beat that a man is on, and none for one that he only runs over into.
func beats() -> void:
	var data := {length = 40.0, beats = [], turns = [[2.0, 3.0, "Ad-Rock"], [3.0, 4.1, "MCA"], [3.0, 3.5, "Mike D"], [20.0, 21.0, "Mix Master Mike"], [5.0, 6.0, "Somebody"]]}
	for n in 60:
		if n < 20 or n > 30:           # The beat rests for a while.
			data.beats.append(n * 0.5)
	var canvas: Node3D = Canvas.new()
	canvas.map = SongMap.from(data)
	canvas.lay_out_beats()
	check(canvas.beats.size() == 60, "the beat goes on where it rests: %d" % canvas.beats.size())
	var lit := []
	for k in canvas.on.size():
		if canvas.on[k]:
			lit.append([k / 4, k % 4])
	check(lit == [[4, 0], [5, 0], [6, 1], [6, 2], [7, 2], [40, 3], [41, 3]], "who is on at which beat: %s" % str(lit))
	check(absf(canvas.beat_at(3.25) - 6.5) < 0.001 and absf(canvas.beat_time(6.5) - 3.25) < 0.001, "which beat it is")
	check(canvas.from_side[6 * 4 + 1] == 1 and canvas.from_side[4 * 4] == 0 and canvas.from_side[7 * 4 + 2] == 0, "a light comes in from the side of the man before")
	canvas.free()
	# Heard beat by beat: one leads, another answers.
	data.men = [[2.0, 1, 0, 0, 0], [2.49, 0.6, 0, 1, 0], [3.0, 0, 0, 0, 1]]
	canvas = Canvas.new()
	canvas.map = SongMap.from(data)
	canvas.lay_out_beats()
	var row: PackedByteArray = canvas.on.slice(16, 28)
	check(row == PackedByteArray([255, 0, 0, 0, 153, 0, 255, 0, 0, 0, 0, 255]), "who leads and who answers: %s" % str(row))
	check(canvas.from_side[5 * 4 + 2] == 1 and canvas.from_side[5 * 4] == 0 and canvas.from_side[6 * 4 + 3] == 1, "and from where they come")
	canvas.free()
	finished += 1


## The planets stand where JPL's Horizons says, and the orbits from another of its pages agree with that. That they lie between their nearest and their furthest is known of each,
## and so is where the Earth is at the end of December: all but at its nearest to the Sun.
func places() -> void:
	var sun := Journey.Place.new()
	for name: String in Journey.ORBITS:
		var far: float = Journey.planet(name).far(sun) / Journey.AU
		var o: Array = Journey.ORBITS[name]
		var off: float = Journey.planet(name).far(Journey.from_orbit(name)) / Journey.AU / far
		check(off < 0.002, "%s is %.2f%% of its distance away from where its orbit puts it" % [name, off * 100])
		check(far > o[0] * (1 - o[2]) * 0.999 and far < o[0] * (1 + o[2]) * 1.001, "%s is %f au from the Sun" % [name, far])
	var earth: float = Journey.planet("Earth").far(sun) / Journey.AU
	check(absf(earth - 0.9835) < 0.0006, "the Earth is %f au from the Sun" % earth)
	# The poles, from the IAU, stand to the orbits, from JPL, as far tilted as JPL says. Tilts over 90 degrees are those that turn backwards.
	var Solar := Canvas.Solar
	for b: Array in Solar.BODIES:
		if not Journey.ORBITS.has(b[0]):
			continue
		var o: Array = Journey.ORBITS[b[0]]
		var i := deg_to_rad(o[4])
		var n := deg_to_rad(o[10])
		var pole := Solar.pole_of(Solar.POLES[b[0]])
		var tilt := rad_to_deg(pole.angle_to(Vector3(-cos(n) * sin(i), cos(i), sin(n) * sin(i))))
		check(absf((tilt if b[4] > 0 else 180 - tilt) - b[5]) < 0.6, "%s is tilted %.2f degrees and not %.2f" % [b[0], tilt, b[5]])
	# Every moon is as far from its planet as its orbit allows, which is nearly a circle for all of them. Our own was at its nearest that day.
	for home: String in Solar.MOONS:
		for m: Array in Solar.MOONS[home]:
			if Journey.MOONS.has(m[0]):
				var at: Array = Journey.MOONS[m[0]]
				var far := Vector3(at[0], at[1], at[2]).length()
				check(absf(far / m[1] - 1) < 0.08, "%s is %.0f km from %s" % [m[0], far, home])
	var to := Journey.planet("Earth").way_to(sun)
	var south := rad_to_deg(Solar.pole_of(Solar.POLES.Earth).angle_to(Vector3(to.y, to.z, to.x))) - 90
	check(absf(south - 23.4) < 0.1, "at the end of December the Sun stands %.2f degrees south" % south)
	finished += 1


## That we are where we say: the whole true way lies between two worlds, and we never jump.
func travel(folder: String, canvas: Node3D, length: float) -> void:
	var journey: RefCounted = canvas.solar.journey
	for n in journey.ways.size():
		var w: Dictionary = journey.ways[n]
		check(absf(w.gone[-1] + journey.close_by(journey.stops[n + 1], journey.stops[n + 1].from) - w.long) < 0.001 * w.long,
			"%s: from %s to %s the way is %.0f km and we go %.0f" % [folder, journey.stops[n].name, journey.stops[n + 1].name, w.long, w.gone[-1]])
	var before: Dictionary = journey.at(0.0)
	var t := 0.05
	while t < length:
		var here: Dictionary = journey.at(t)
		if here.n == before.n and here.there == before.there and not here.there:
			check(here.behind >= before.behind, "%s: we go back at %.1f s" % [folder, t])
		var far: float = before.before if here.n > before.n else before.behind
		check(absf(here.behind - far) <= maxf(here.quick, before.quick) * 0.05 * 1.5 + 0.002 * here.behind + 50, "%s: a jump at %.2f s, from %.0f to %.0f km" % [folder, t, far, here.behind])
		before = here
		t += 0.05


func ride(folder: String) -> void:
	var map := SongMap.read(folder.path_join("map.json"))
	var canvas: Node3D = Canvas.new()
	root.add_child(canvas)
	canvas.prepare(map)
	travel(folder, canvas, map.length)
	# Nothing stands in our way.
	var stops: Array = canvas.solar.journey.stops
	for n in stops.size() - 1:
		for name: String in Journey.PLACES:
			if name not in [stops[n].name, stops[n + 1].name]:
				var by: float = canvas.Solar.passes(stops[n].place, stops[n + 1].place, Journey.planet(name)) / canvas.Solar.km_of(name)
				check(by > 1.5, "%s: from %s to %s we come within %.1f radii of %s" % [folder, stops[n].name, stops[n + 1].name, by, name])
	# We pass every world at the same height, so that they look as large against each other as they are. The two largest, and Saturn for
	# its rings, may be further off.
	for s: Dictionary in canvas.solar.journey.stops:
		if s.size > 0 and s.name != "Sun" and s.from < map.length:
			var least := INF
			var when: float = s.from
			while when < s.to:
				least = minf(least, canvas.solar.journey.close_by(s, when) - s.km)
				when += 0.1
			var most := 90000.0 if s.name in ["Jupiter", "Saturn"] else 45000.0
			check(least > 12000 and least < most, "%s: we pass %s at %.0f km" % [folder, s.name, least])
	var fastest := 0.0
	var t := 0.0
	while t < map.length:
		var now: Dictionary = canvas.solar.journey.at(t)
		check(is_finite(now.quick) and now.quick >= 0, "%s: %s km/s at %.1f s" % [folder, now.quick, t])
		fastest = maxf(fastest, now.quick / Journey.LIGHT)
		t += 0.37
	print("%s: at most %.0f times the speed of light, %d beats" % [folder.get_file(), fastest, canvas.beats.size()])
	canvas.free()
	finished += 1
