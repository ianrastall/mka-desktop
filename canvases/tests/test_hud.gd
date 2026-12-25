extends SceneTree
## Tests the words and the display: godot --headless --path canvases -s res://tests/test_hud.gd -- SONG_FOLDER ...
## The LRC lines are made up here. Each folder must hold a map.json.

const Canvas := preload("res://space_time/space_time.gd")
const Hud := preload("res://hud.gd")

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
	words()
	places()
	for folder in OS.get_cmdline_user_args():
		display(folder)
	check(finished == 2 + OS.get_cmdline_user_args().size(), "%d parts reached their end" % finished)
	print("All passed" if failed == 0 else "%d failed" % failed)
	quit(mini(failed, 1))


func words() -> void:
	var path := "user://test.lrc"
	FileAccess.open(path, FileAccess.WRITE).store_string("[ti:Nothing]\n[00:20.00][00:05.50]plain and twice\n[00:01.00]<00:01.00>one <00:01.50>two <00:02.25>\n[00:30.00]\nno time\n[01:02]<01:02.00>last\n")
	var map := SongMap.from({length = 80.0})
	map.read_lyrics(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	check(map.lyrics.map(func(l): return l.time) == [1.0, 5.5, 20.0, 62.0], "the lines in their order, the empty one left out: %s" % str(map.lyrics))
	if map.lyrics.size() == 4:
		var line := map.lyrics[0]
		check(line.words.map(func(w): return [w.time, w.text]) == [[1.0, "one"], [1.5, "two"]] and line.end == 2.25, "words with times of their own: %s" % str(line))
		check(map.lyrics[1].words.map(func(w): return w.text) == ["plain", "and", "twice"] and map.lyrics[1].end == 10.5, "a plain line: %s" % str(map.lyrics[1]))
	map.lyrics.clear()
	map.read_lyrics("user://not there.lrc")
	check(map.lyrics.is_empty(), "no file, no words")
	finished += 1


## The planets stand where JPL's Horizons says, and the orbits from another of its pages agree with that. That they lie between their nearest and their furthest is known of each,
## and so is where the Earth is at the end of December: all but at its nearest to the Sun.
func places() -> void:
	var Journey := Hud.Journey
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


func display(folder: String) -> void:
	var map := SongMap.read(folder.path_join("map.json"))
	var canvas: Node3D = Canvas.new()
	root.add_child(canvas)
	canvas.prepare(map)
	var hud: Control = Hud.new()
	root.add_child(hud)
	hud.prepare(map, canvas)
	travel(folder, canvas, map.length)
	# Nothing stands in our way.
	var stops: Array = canvas.solar.journey.stops
	for n in stops.size() - 1:
		for name: String in Hud.Journey.PLACES:
			if name not in [stops[n].name, stops[n + 1].name]:
				var by: float = canvas.Solar.passes(stops[n].place, stops[n + 1].place, Hud.Journey.planet(name)) / canvas.Solar.km_of(name)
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
		canvas.show_at(t)
		var now: Dictionary = canvas.readings(t)
		for key in ["shown", "quick", "au", "high", "far", "roll"]:
			check(is_finite(now[key]), "%s: %s at %.1f s is %s" % [folder, key, t, now[key]])
		check(now.shown >= 0 and now.shown <= 1 and now.quick >= 0 and now.au > 0, "%s: figures at %.1f s: %s" % [folder, t, str(now)])
		if t < canvas.flight.drama.begins:
			check(now.shown == 0, "%s: nothing is shown before the music, at %.1f s" % [folder, t])
		fastest = maxf(fastest, now.quick / Hud.Journey.LIGHT)
		t += maxf(0.37, map.length / 600)
	print("%s: %d lines, at most %.0f times the speed of light" % [folder.get_file(), map.lyrics.size(), fastest])
	hud.free()
	canvas.free()
	finished += 1
