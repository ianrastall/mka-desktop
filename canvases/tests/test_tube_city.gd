extends SceneTree
## godot --headless --path canvases -s res://tests/test_tube_city.gd [-- SONG_FOLDER...]
## Rides the whole of several songs through Tube City and checks the ride: no jumps, no fits and starts, one way round, always
## inside, the drums and the chambers where they are played.

const Canvas := preload("res://tube_city/tube_city.gd")
const Canvases := preload("res://canvases.gd")
const Ride := Canvas.Ride

var failed := 0
var rides := 0
var finished := 0       # A script error ends a ride early without a failure of its own.


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var folders := OS.get_cmdline_user_args()
	for folder in folders:
		var map := SongMap.read(folder.path_join("map.json"))
		expect(map.error == "", folder + " can be read")
		if map.error == "":
			ride_through(folder.get_file(), map)
	if folders.is_empty():
		ride_through("only a length", SongMap.from({length = 20}))
		ride_through("one second", SongMap.from({length = 1}))
		ride_through("crowded", SongMap.from(crowded()))
		ride_through("told what to do", SongMap.from(told()))
		choices()
	expect(rides > 0 and finished == rides, "every ride reaches its end")
	print("FAILED: %d" % failed if failed else "All passed")
	quit(1 if failed else 0)


func expect(what: bool, name: String) -> void:
	if not what:
		failed += 1
		print("  FAILED: ", name)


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


func told() -> Dictionary:
	var tones := []
	for i in 10:
		tones.append([i / 10.0, 0.5, 1.0 - i / 10.0])
	return {length = 60.0, canvas = "tube_city", big = [[20.0, 1.0], [40.0, 0.5]], sections = [{start = 0, end = 20, intensity = 0.2}, {start = 20, end = 60, intensity = 0.9}],
		city = {looks = [{wall = "waves", tones = tones}, {wall = "no such wall", tones = tones}], when = [[20, 1]], tints = [[1, 0.5, 0.2]], speed = [[0, 1.5], [20, 3.5]], floods = [3, 4], spin = [[15, 30, 25]], calm = [[19, 22, 0.5]]}}


func choices() -> void:
	expect(Canvases.of(SongMap.from(told())) == Canvas, "a song gets the canvas it asks for")
	for name: String in ["", "space_time", "no such canvas"]:
		expect(Canvases.of(SongMap.from({length = 5, canvas = name})) == Canvases.KNOWN.space_time, "'%s' gives the solar system" % name)
	var ride := Ride.new(SongMap.from(told()))
	expect(absf(ride.at(10.0).speed - 1.5) < 0.05 and absf(ride.at(50.0).speed - 3.5) < 0.05, "a song sets its own speed")
	expect(ride.at(20.5).flood_tone == 3 and ride.at(40.5).flood_tone == 4, "and the colors of its big moments")
	expect(ride.at(5.0).look < 0.01 and ride.at(40.0).look > 0.99, "and when its look changes")
	expect(absf((ride.lane_at(40.0) - ride.lane_at(39.0)) * 3.6 - 25.0) < 0.01 and (ride.lane_at(15.0) - ride.lane_at(14.0)) * 3.6 < 15.0, "and how fast it goes round the tube")
	expect(ride.calm(20.0) < 0.6 and ride.calm(30.0) == 1.0, "and where the light is held back")


func numbers(of: Variant) -> bool:
	match typeof(of):
		TYPE_FLOAT:
			return is_finite(of)
		TYPE_VECTOR3:
			return of.is_finite()
		TYPE_PACKED_VECTOR4_ARRAY:
			return Array(of).all(func(v): return v.is_finite())
	return true


func ride_through(name: String, map: SongMap) -> void:
	rides += 1
	var canvas := Canvas.new()
	root.add_child(canvas)
	var began := Time.get_ticks_msec()
	canvas.prepare(map)
	var ready := Time.get_ticks_msec() - began
	var ride: Ride = canvas.ride
	var fine := true
	var spent := PackedFloat64Array()
	var last := {}
	var before := Basis()
	var slowest := INF
	var fastest := 0.0
	var sped := [0.0, 0.0]          # The most that the speed changes in a frame, against itself.
	var turned := [0.0, 0.0]
	var least := INF
	var back := false
	var many := 0
	for i in int(map.length * 60):
		var t := i / 60.0
		canvas.show_at(t)
		spent.append(canvas.spent)
		var now: Dictionary = canvas.now
		var stand: Transform3D = canvas.camera.transform
		fine = fine and stand.is_finite() and now.values().all(numbers)
		many = maxi(many, ride.trusses_at.bsearch(now.far + 23500.0) - ride.trusses_at.bsearch(now.far - 60.0))
		least = minf(least, minf(now.height, 2.0 * Canvas.BORE - now.height))
		if i > 0:
			var moved: float = (now.far - last.far) * 60.0
			slowest = minf(slowest, moved)
			fastest = maxf(fastest, moved)
			back = back or now.lane < last.lane - 1e-6
			var change := absf(now.speed / last.speed - 1.0)
			if change > sped[0]:
				sped = [change, t]
			var angle := rad_to_deg((before.inverse() * stand.basis).get_rotation_quaternion().get_angle())
			if angle > turned[0]:
				turned = [angle, t]
		last = now
		before = stand.basis
	spent.sort()
	print("%s: ready in %d ms; %.0f to %.0f km/h in %d levels, changing at most %.1f%% a frame (at %.1f s); turns at most %.2f degrees a frame (at %.1f s); %d trusses in sight at most; script %.2f ms, longest %.2f ms" % [
			name, ready, slowest * 3.6, fastest * 3.6, ride.levels.size(), sped[0] * 100, sped[1], turned[0], turned[1], many, spent[spent.size() / 2], spent[-1]])
	expect(fine, "every value is a number")
	expect(slowest > 0, "always forward")
	expect(not back, "round the tube one way only")
	expect(sped[0] < 0.05, "no sudden change of speed")
	expect(turned[0] < 3.0, "no sudden turn")
	expect(least > 20, "never near the wall")
	expect(many <= Canvas.RINGS, "room for every truss")

	# The drums lie in the table ahead of where they are played, and the chambers follow one another.
	var held := true
	for i in range(1, ride.chambers.size()):
		held = held and is_equal_approx(ride.chambers[i].from, ride.chambers[i - 1].to)
	var there := 0
	var struck := 0
	var places := ride.table.get_data().to_float32_array()
	for k in 4:
		var kind: String = ["kick", "snare", "fill", "crash"][k]
		var last_time := -1.0
		for d: Array in ride.drums[kind]:
			if d[0] - last_time < 0.06:        # Two in one cell: only one is kept.
				continue
			last_time = d[0]
			struck += 1
			var from := int((ride.place(d[0]) + 800.0 + Ride.LEAD) / Ride.CELL)
			for cell in range(from, from + 56):
				var row := cell / Ride.ACROSS * Ride.ROWS * Ride.ACROSS + cell % Ride.ACROSS
				if absf(places[row * 4 + k]) <= Ride.CELL / 2 + 0.01 and is_equal_approx(places[(row + Ride.ACROSS) * 4 + k], d[1]):
					there += 1
					break
	expect(there == struck, "every drum is built in 0.8 to 3.5 km ahead of where it is played: %d of %d" % [there, struck])
	expect(held, "the chambers follow one another without a gap")
	expect(ride.chambers[-1].to > map.length, "and go on past the end")
	expect(ride.table.get_height() <= 16384, "the table fits in a picture")
	var where := map.length * 0.4
	canvas.show_at(where)
	var once := [canvas.camera.transform, canvas.now]
	canvas.show_at(map.length * 0.9)
	canvas.show_at(where)
	expect(once[0] == canvas.camera.transform and str(once[1]) == str(canvas.now), "a moment looks the same however it is reached")
	finished += 1
	canvas.free()
