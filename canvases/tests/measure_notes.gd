extends SceneTree
## godot --path canvases --resolution 640x360 -s res://tests/measure_notes.gd
## Shows moments just after a note with that note and without it, and counts what it changed.


func _initialize() -> void:
	run.call_deferred()


func picture() -> PackedByteArray:
	for i in 2:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image.get_data()


func run() -> void:
	var map := SongMap.read(ProjectSettings.globalize_path("res://../build/test-song/map.json"))
	var canvas: Node3D = preload("res://space_time/space_time.gd").new()
	root.add_child(canvas)
	canvas.prepare(map)
	var parts := {}
	for i in range(3, map.notes.size(), 5):
		var n := map.notes[i]
		canvas.without = -1
		canvas.show_at(n.time + 0.06)
		var with := await picture()
		canvas.without = i
		canvas.show_at(n.time + 0.06)
		var none := await picture()
		var changed := 0
		for k in range(0, with.size(), 3):
			if absi(with[k] - none[k]) + absi(with[k + 1] - none[k + 1]) + absi(with[k + 2] - none[k + 2]) > 90:
				changed += 1
		parts.get_or_add(n.instrument, []).append([changed * 300.0 / with.size(), n.time])
	for name in parts:
		var list: Array = parts[name]
		list.sort()
		print("%s: %d notes measured, middle %.2f%% of the picture, least %.2f%% (at %.2f s), unseen %d: %s" % [name, list.size(), list[list.size() / 2][0], list[0][0], list[0][1], list.filter(func(x): return x[0] < 0.1).size(), list.filter(func(x): return x[0] < 0.1).map(func(x): return snappedf(x[1], 0.01))])
	quit()
