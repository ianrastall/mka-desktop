extends SceneTree
## godot --path canvases --resolution 640x360 -s res://tests/measure_sound.gd
## After --, a song folder, which drum hit to start from and how many to skip: -- FOLDER 3 60
## Shows moments just after a hit with the sound of the last quarter of a second and without it, and counts what it changed.


func _initialize() -> void:
	run.call_deferred()


func picture() -> PackedByteArray:
	for i in 2:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image.get_data()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if args.size() else ProjectSettings.globalize_path("res://../build/test-song")
	var map := SongMap.read(folder.path_join("map.json"))
	var canvas: Node3D = preload("res://space_time/space_time.gd").new()
	root.add_child(canvas)
	canvas.prepare(map)
	var air: Array = []
	var ground: Array = []
	for i in range(int(args[1]) if args.size() > 1 else 3, map.drums.size(), int(args[2]) if args.size() > 2 else 5):
		var t: float = map.drums[i].time + 0.15
		if map.drums[i].strength < 0.5:
			continue
		canvas.silent = Vector2.ZERO
		canvas.show_at(t)
		var with := await picture()
		canvas.silent = Vector2(t - 0.25, t + 0.1)
		canvas.show_at(t)
		var none := await picture()
		var changed := 0
		for k in range(0, with.size(), 3):
			if absi(with[k] - none[k]) + absi(with[k + 1] - none[k + 1]) + absi(with[k + 2] - none[k + 2]) > 90:
				changed += 1
		var leg: Dictionary = canvas.flight.legs[canvas.flight.leg_at(t)]
		(ground if t >= leg.from else air).append([changed * 300.0 / with.size(), t])
	for part in [["On the sheet", ground], ["In the air", air]]:
		var list: Array = part[1]
		if list.is_empty():
			continue
		list.sort()
		print("%s: %d hits measured, middle %.2f%% of the picture, unseen %d: %s" % [part[0], list.size(), list[list.size() / 2][0], list.filter(func(x): return x[0] < 0.1).size(), list.filter(func(x): return x[0] < 0.1).map(func(x): return snappedf(x[1], 0.1))])
	quit()
