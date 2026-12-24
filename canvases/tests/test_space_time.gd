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
	var last := Transform3D()
	var step := Vector3.ZERO
	var corner: Vector2 = canvas.zero
	var turn := [0.0, 0.0]
	var jerk := [0.0, 0.0]
	var least := [INF, 0.0]
	var fine := true
	var close := [INF, 0.0, ""]
	var wells := 0
	var spent := PackedFloat64Array()
	for i in range(int(from * 60), int(minf(to, map.length) * 60)):
		var t := i / 60.0
		canvas.show_at(t)
		spent.append(canvas.spent)
		var now: Transform3D = canvas.camera.transform
		fine = fine and now.is_finite() and canvas.board.transform.is_finite()
		var clear: float = now.origin.y - canvas.land.height(Vector2(now.origin.x, now.origin.z))
		if clear < least[0]:
			least = [clear, t]
		wells = maxi(wells, canvas.land.near.size())
		for w in canvas.worlds:
			if w.node.visible:
				var it: Dictionary = w.moon if w.moon else w.body
				var gap: float = now.origin.distance_to(w.node.position) - it.size
				if gap < close[0]:
					close = [gap, t, it.name]
		if i > int(from * 60):
			var angle := rad_to_deg((last.basis.inverse() * now.basis).get_rotation_quaternion().get_angle())
			if angle > turn[0]:
				turn = [angle, t]
			var moved := now.origin - last.origin
			moved += Vector3(canvas.zero.x - corner.x, 0, canvas.zero.y - corner.y)
			var change := (moved - step).length() * minf(1, 5.0 / maxf(0.001, step.length() / 0.8))    # At great speed, against that speed.
			if i > int(from * 60) + 1 and change > jerk[0]:
				jerk = [change, t]
			step = moved
		last = now
		corner = canvas.zero
	spent.sort()
	print("%s: ready in %d ms; turns at most %.1f degrees a frame (at %.1f s); speed changes at most %.3f (at %.1f s); eyes at least %.2f above the sheet (at %.1f s); script %.2f ms, longest %.2f ms" % [name, ready, turn[0], turn[1], jerk[0], jerk[1], least[0], least[1], spent[spent.size() / 2], spent[-1]])
	print("  %d worlds, the closest %s at %.1f from us (at %.1f s); at most %d wells at once" % [canvas.worlds.size(), close[2], close[0], close[1], wells])
	expect(close[0] > 1.5, "clear of every planet and moon")
	expect(wells < canvas.Land.MOST, "room for every well")
	for i in range(1, canvas.solar.bodies.size()):
		expect(canvas.solar.bodies[i].time > canvas.solar.bodies[i - 1].time, "the planets come in their order")
	if detail:
		print("  ", ", ".join(canvas.solar.bodies.map(func(b): return "%s %.1f" % [b.name, b.time])))
		for k in canvas.ride.tricks.filter(func(k): return k.from >= from and k.to < to):
			print("  %-5s %6.2f to %6.2f s, %4.1f high" % [k.kind, k.from, k.to, k.height])
		print("  bowls ", canvas.ride.bowls.map(func(b): return "%.0f to %.0f s, %d turns, radius %.0f" % [b.from, b.to, b.turns, b.radius]), ", strings ", canvas.ride.rails.map(func(r): return "%.0f to %.0f s" % [r.from, r.to]))
		canvas.show_at(50.0)
		var once: Transform3D = canvas.camera.transform
		canvas.show_at(130.0)
		canvas.show_at(50.0)
		expect(once.is_equal_approx(canvas.camera.transform), "a moment looks the same however it is reached")
	finished += 1
	expect(fine, "every position is a number")
	expect(turn[0] < 9, "no sudden turn")
	expect(jerk[0] < 0.25, "no sudden change of speed")
	expect(least[0] > 1.0, "never under the sheet")
	canvas.free()
