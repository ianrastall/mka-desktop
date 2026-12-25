extends SceneTree
## godot --headless --path canvases -s res://tests/test_space_time.gd
## Rides the whole of several songs and checks the ride itself: no jumps, never under the sheet, clear of every planet.
## With names after --, only those: made, song, film.
## After "mix", a song folder and two times: only that stretch, for a map as long as a whole mix.

const Canvas := preload("res://space_time/space_time.gd")
var failed := 0
var rides := 0
var finished := 0       # A script error ends a ride early without a failure of its own.


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var only := OS.get_cmdline_user_args()
	var wanted := func(part: String) -> bool: return only.is_empty() or only.has(part)
	var song := SongMap.read(ProjectSettings.globalize_path("res://../build/test-song/map.json"))
	if not wanted.call("song"):
		pass
	elif song.error:
		print("The test song is not made yet; only the made-up maps are tested.")
	else:
		ride_through("test song", song, true)
	var film := SongMap.read(ProjectSettings.globalize_path("res://../build/xanadu/map.json"))
	if wanted.call("film") and not film.error:
		ride_through("Xanadu", film, true)
	if only.size() == 4 and only[0] == "mix":
		ride_through("the mix", SongMap.read(only[1].path_join("map.json")), true, float(only[2]), float(only[3]))
	if wanted.call("made"):
		ride_through("only a length", SongMap.from({length = 20}), false)
		ride_through("crowded", SongMap.from(crowded()), false)
		ride_through("sevens", SongMap.from(sevens()), false)
	expect(SongMap.from({}).error != "", "a map without a length is refused")
	expect(rides > 0 and finished == rides, "every ride reaches its end")
	print("FAILED: %d" % failed if failed else "All passed")
	quit(1 if failed else 0)


func crowded() -> Dictionary:
	var map := {length = 60.0, measures = [], sections = [], drums = [], notes = [], voice = [], big = []}
	for i in 1200:
		map.drums.append([i * 0.05, ["kick", "snare", "fill", "crash", "other"][i % 5], 1.0])
		map.notes.append([i * 0.05, 3.0, 30 + i % 60, 1.0, "unknown"])
	for i in 60:
		map.measures.append(i * 1.0)
		map.big.append([i * 1.0, 1.0])
		map.sections.append({start = i, end = i + 1, intensity = i % 2, voice = false, alike = str(i)})
	return map


func sevens() -> Dictionary:
	var map := {length = 126.0, measures = [], sections = [], drums = [], notes = [], voice = [[3, 9]], big = [[0.0, 0.5], [21.0, 0.6], [42.0, 0.6], [63.0, 1.0], [125.5, 0.9]]}
	for i in 60:
		map.measures.append(i * 2.1)
	for i in 6:
		map.sections.append({start = i * 21.0, end = i * 21.0 + 21, intensity = [0.2, 0.5, 0.9, 0.3, 0.8, 1.0][i], voice = i == 1, alike = "abcdef"[i]})
	for i in 500:
		map.notes.append([i * 0.25, 0.2, 40 + i * 7 % 30, 0.9, "guitar"])
	return map


func expect(what: bool, name: String) -> void:
	if not what:
		failed += 1
		print("  FAILED: ", name)


func ride_through(name: String, map: SongMap, detail: bool, from := 0.0, to := INF) -> void:
	rides += 1
	var canvas := Canvas.new()
	root.add_child(canvas)
	var began := Time.get_ticks_msec()
	canvas.prepare(map)
	var ready := Time.get_ticks_msec() - began
	var flight: RefCounted = canvas.flight
	var solar: RefCounted = canvas.solar
	var last := Basis()
	var before := PackedFloat64Array([0, 0, 0])
	var step := Vector3.ZERO
	var turn := [0.0, 0.0]
	var jerk := [0.0, 0.0]
	var least := [INF, 0.0]
	var fine := true
	var close := [INF, 0.0, ""]
	var rock := [INF, 0.0]
	var wells := 0
	var rings := INF
	var high := 0.0
	var speed := Vector2(INF, 0)
	var spent := PackedFloat64Array()
	var first := int(from * 60)
	var looked := {}               # How large each world looked in the picture before.
	var grows := [0.0, 0.0, ""]
	for i in range(first, int(minf(to, map.length) * 60)):
		var t := i / 60.0
		canvas.show_at(t)
		spent.append(canvas.spent)
		var now: Transform3D = canvas.camera.transform
		fine = fine and now.is_finite()
		var x: float = now.origin.x + canvas.zero_x
		var z: float = now.origin.z + canvas.zero_z
		var slope: float = solar.fall(flight.at_x(t), flight.at_z(t))
		var y: float = now.origin.y + slope
		var ground: float = solar.fall(x, z) + flight.relief(x, z, flight.leg_at(t))
		if y - ground < least[0]:
			least = [y - ground, t]
		high = maxf(high, y - ground)
		wells = maxi(wells, canvas.wells_near(x, z, flight.leg_at(t)).size())
		for w in canvas.worlds:
			if w.node.visible:
				var it: Dictionary = w.it
				var gap: float = now.origin.distance_to(w.node.position) - w.node.basis.get_scale()[w.node.basis.get_scale().max_axis_index()] * (1 + 0.5 * it.rugged)
				var leg: Dictionary = flight.legs[it.leg]
				if it.name:
					var more := 0.0        # It may grow fast as we rush up to it, but not all at once.
					if looked.has(it.leg) and looked[it.leg].x == i - 1:
						more = log(w.looks / looked[it.leg].y)
						if w.looks > 0.01 and looked[it.leg].x > looked[it.leg].z and absf(more - looked[it.leg].w) > grows[0]:
							grows = [absf(more - looked[it.leg].w), t, it.name]
					looked[it.leg] = Vector4(i, w.looks, looked[it.leg].z if looked.has(it.leg) and looked[it.leg].x == i - 1 else float(i), more)
				if leg.rings and t > leg.from + 1 and t < leg.to - 1:      # Never under the rings we fly over.
					rings = minf(rings, (now.origin - w.node.position).dot(it.axis.y.normalized()))
				if gap < close[0]:
					close = [gap, t, it.name if it.name else "a small body"]
		if i % 3 == 0:
			for n in canvas.patches.size():
				if canvas.patches[n].visible and Vector2(solar.patches[n].x - x, solar.patches[n].z - z).length() < 14000:
					var at: Vector3 = now.origin - canvas.patches[n].position
					for p: Transform3D in solar.patches[n].places:
						var far := at.distance_squared_to(p.origin)
						if far < 90000 and sqrt(far) - p.basis.x.length() < rock[0]:
							rock = [sqrt(far) - p.basis.x.length(), t]
		if i > first:
			var angle := rad_to_deg((last.inverse() * now.basis).get_rotation_quaternion().get_angle())
			if angle > turn[0]:
				turn = [angle, t]
			var moved := Vector3(x - before[0], y - before[1], z - before[2])
			speed = Vector2(minf(speed.x, moved.length() * 60), maxf(speed.y, moved.length() * 60))
			var change := (moved - step).length() / moved.length()
			if i > first + 1 and change > jerk[0]:
				jerk = [change, t]
			step = moved
		last = now.basis
		before = PackedFloat64Array([x, y, z])
	spent.sort()
	print("%s: ready in %d ms; %.0f to %.0f units a second; turns at most %.1f degrees a frame (at %.1f s); the way bends at most %.1f%% of itself a frame (at %.1f s); eyes %.1f (at %.1f s) to %.0f above the sheet; script %.2f ms, longest %.2f ms" % [name, ready, speed.x, speed.y, turn[0], turn[1], jerk[0] * 100, jerk[1], least[0], least[1], high, spent[spent.size() / 2], spent[-1]])
	print("  %d worlds, the closest %s at %.0f from us (at %.1f s); the closest rock at %.0f (at %.1f s); at most %d wells at once" % [canvas.worlds.size(), close[2], close[0], close[1], rock[0], rock[1], wells])
	if rings < INF:
		print("  at least %.1f over the rings" % rings)
	expect(rings > 4, "over the rings")
	expect(close[0] > 20, "clear of every world")
	expect(rock[0] > 5, "clear of every rock")
	expect(wells <= canvas.WELLS, "room for every well")
	expect(grows[0] < (0.15 if map.route else 0.25), "no world suddenly looks larger or smaller: %s by %.0f%% at %.2f s" % [grows[2], grows[0] * 100, grows[1]])
	if detail:
		var off := 0.0             # How far the landings lie from a measure.
		for w in flight.legs:
			var k := map.measures.bsearch(w.from)
			var best := INF
			for m in range(maxi(0, k - 1), mini(map.measures.size(), k + 1)):
				best = minf(best, absf(map.measures[m] - w.from))
			off = maxf(off, best) if not w.out and not w.sun and w.from < map.length else off
		print("  %d flights, %d turns in the air; landings at most %.2f s from a measure" % [flight.flights.size(), flight.stunts.size(), off])
		print("  ", ", ".join(solar.worlds.filter(func(w): return w.name != "").map(func(w): return "%s %.0f (%.0f)" % [w.name, w.from, w.size])))
		canvas.show_at(50.0)
		var once: Transform3D = canvas.camera.transform
		canvas.show_at(130.0)
		canvas.show_at(50.0)
		expect(once.is_equal_approx(canvas.camera.transform), "a moment looks the same however it is reached")
	finished += 1
	expect(fine, "every position is a number")
	expect(turn[0] < 5, "no sudden turn")
	expect(jerk[0] < 0.25, "no sudden change of the way")
	expect(least[0] > 4, "never under the sheet")
	canvas.free()
