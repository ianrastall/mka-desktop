extends SceneTree
## godot --headless --path canvases -s res://tests/test_music_way.gd
## The music on our way, painted from a small map whose every note is known.

const Canvas := preload("res://space_time/space_time.gd")
const Way := preload("res://space_time/music_way.gd")
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func expect(what: bool, name: String) -> void:
	print("ok  " if what else "FAIL", " ", name)
	if not what:
		failed += 1


## 40 seconds at 120 beats a minute. The bass holds 12 half tones up from 10 s to 12 s, then 24 until 14 s.
func song() -> Dictionary:
	var line := PackedByteArray()
	line.resize(40 * 100 * 2)
	for k in range(1000, 1400):
		line[k * 2] = 48 if k < 1200 else 96
		line[k * 2 + 1] = 200
	var ground := PackedByteArray()
	ground.resize(79 * 8 * 64)
	var look := Way.PLAIN.duplicate()
	var quiet := look.duplicate()
	quiet.few = true
	quiet.line = [1.0, 0.0, 0.0]
	return {length = 40.0, beats = range(80).map(func(k): return k * 0.5), measures = range(20).map(func(k): return k * 2.0),
			sections = [{start = 0, end = 20, intensity = 0.5, alike = "a"}, {start = 20, end = 40, intensity = 0.5, alike = "b"}], looks = [look, quiet],
			drums = [[5.0, "kick", 0.9], [25.0, "kick", 0.9], [6.06, "snare", 0.5]], notes = [[10.0, 0.3, 36.0, 1.0, "bass"], [7.0, 0.2, 70.0, 0.8, "high"]],
			bass = {rate = 100, rows = Marshalls.raw_to_base64(line)}, rise = {per_beat = 8, wide = 64, rows = Marshalls.raw_to_base64(ground)}}


func square(way: Node3D, from: PackedByteArray, t: float, lane: int) -> Vector3:
	var at: int = floori(way.counted(t) * 4 + 0.5) * Way.SQUARES + lane * 16
	return Vector3(from.decode_float(at), from.decode_float(at + 4), from.decode_float(at + 8))


## The brightest place across at a moment, in lanes, and how bright it is.
func fire(way: Node3D, t: float) -> Vector2:
	var line := int(way.counted(t) * Way.LINES)
	var piece: PackedByteArray = way.painted(line / (Way.PIECE * Way.LINES))
	var row := piece.slice(line % (Way.PIECE * Way.LINES) * Way.FINE).slice(0, Way.FINE)
	var sum := 0.0
	var where := 0.0
	var most := 0
	for x in Way.FINE:
		sum += row[x]
		where += row[x] * x
		most = maxi(most, row[x])
	return Vector2(where / maxf(sum, 1.0) * Way.LANES / Way.FINE, most / 255.0 * Way.BRIGHT)


func run() -> void:
	var map := SongMap.from(song())
	var canvas := Canvas.new()
	root.add_child(canvas)
	canvas.prepare(map)
	var way: Node3D = canvas.music
	expect(way != null, "a map with the line of a bass is painted")
	if way == null:
		quit(1)
		return
	expect(absf(way.counted(10.25) - 20.5) < 1e-6 and absf(way.time_at(20.5) - 10.25) < 1e-6, "beats and seconds agree")
	expect(absf(way.counted(-1.0) + 2.0) < 1e-6 and absf(way.counted(45.0) - 90.0) < 1e-6, "the count goes on before the first beat and after the last")
	expect(fire(way, 9.0).y == 0.0 and fire(way, 15.0).y == 0.0, "no fire without a bass")
	expect(absf(fire(way, 11.0).x - 13.5) < 0.1 and absf(fire(way, 13.0).x - 21.5) < 0.1, "each half tone is the same step to the side")
	expect(fire(way, 11.0).y > 0.8 and fire(way, 11.0).y < 1.2, "a loud note is as bright as it was in the film")
	expect(fire(way, 12.0).x > 14.5 and fire(way, 12.0).x < 20.5, "it steps across when the note changes")
	expect(square(way, way.near, 5.0, 4) == square(way, way.near, 5.0, 27) and is_equal_approx(square(way, way.near, 5.0, 4).y, 0.9), "a kick lights both sides")
	expect(square(way, way.near, 5.0, 5).y > 0 and square(way, way.near, 25.0, 4).y > 0 and square(way, way.near, 25.0, 5).y == 0, "two squares a side, or one where the section says few")
	expect(absf(square(way, way.near, 6.06, 2).z - 0.48) < 0.001, "a strike between two rows keeps its own moment")
	expect(square(way, way.near, 10.0, 13).y == 1.0 and is_equal_approx(square(way, way.high, 7.0, 10).y, 0.8), "notes light the lane of their pitch")
	expect(way.color("line", 10.0).is_equal_approx(Vector3(0.16, 0.34, 0.8)) and way.color("line", 30.0).is_equal_approx(Vector3(1, 0, 0)), "each section has its colors")
	for t: float in [0.0, 10.0, 39.9, 3.0, 12.0]:
		canvas.show_at(t)
	expect(way.first == 16, "the textures hold what is around the moment shown")
	canvas.free()
	var bare := song()
	bare.erase("bass")
	canvas = Canvas.new()
	root.add_child(canvas)
	canvas.prepare(SongMap.from(bare))
	expect(canvas.music == null, "without it the sheet answers alone, as before")
	canvas.free()
	print("FAILED: %d" % failed if failed else "All passed")
	quit(1 if failed else 0)
