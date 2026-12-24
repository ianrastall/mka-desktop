extends SceneTree
## godot --path canvases --disable-vsync --resolution 512x288 -s res://tests/measure_flashes.gd -- FOLDER FROM TO
## Draws every frame of a stretch of a song and finds where much of the picture changes brightness
## within 4 frames, away from the big moments and the turns in the air. A quarter of the picture is the limit.

const WIDE := 16
const HIGH := 9


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var map := SongMap.read(args[0].path_join("map.json"))
	var canvas: Node3D = preload("res://space_time/space_time.gd").new()
	root.add_child(canvas)
	canvas.prepare(map)
	if root.size != Vector2i(512, 288):
		print("ERROR: the window must be 512x288, not ", root.size)
		quit(1)
		return
	var kept: Array[PackedByteArray] = []
	var found: Array[Dictionary] = []
	var light := 0.0
	var many := 0
	var over := 0
	var from := int(float(args[1]) * 60)
	var to := int(minf(float(args[2]), map.length) * 60)
	for i in range(from, to):
		var t := i / 60.0
		canvas.show_at(t)
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.convert(Image.FORMAT_L8)
		while image.get_width() > WIDE:       # Halving averages every pixel; other ways skip some.
			image.shrink_x2()
		var now := image.get_data()
		kept.append(now)
		many += 1
		if kept.size() <= 4:
			continue
		var before: PackedByteArray = kept.pop_front()
		var changed := 0
		for k in WIDE * HIGH:
			light += now[k]
			if absi(now[k] - before[k]) > 25:
				changed += 1
		var part := float(changed) / (WIDE * HIGH)
		if part <= 0.25 or map.big.any(func(b): return t > b.time - 1.3 and t < b.time + 0.6) or canvas.flight.stunts.any(func(k): return t > k.from and t < k.to + 0.3):
			continue
		over += 1
		if found.is_empty() or t - found[-1].to > 0.3:
			found.append({from = t, to = t, part = part})
		found[-1].to = t
		found[-1].part = maxf(found[-1].part, part)
	var list := found.map(func(f): return "%.1f s %d%%" % [f.from, roundi(f.part * 100)])
	print("%s to %s s: %d frames, mean light %.3f, %d over a quarter: %s" % [args[1], args[2], many, light / many / 255 / (WIDE * HIGH), over, list])
	quit()
