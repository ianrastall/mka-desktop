extends SceneTree
## godot --path canvases --disable-vsync --resolution 512x288 -s res://tests/measure_flashes.gd -- FOLDER FROM TO [CANVAS]
## Draws every frame of a stretch of a song and finds where much of the picture changes brightness
## within 4 frames, away from the big moments and the turns in the air. A quarter of the picture is the limit.
## Then the rule of the broadcasters: three flashes within a second, each a tenth of full light there and back, in a quarter of it.

const WIDE := 16
const HIGH := 9


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var map := SongMap.read(args[0].path_join("map.json"))
	if args.size() > 3:
		map.canvas = args[3]
	var canvas: Node3D = preload("res://canvases.gd").of(map).new()
	root.add_child(canvas)
	canvas.prepare(map)
	if root.size != Vector2i(512, 288):
		print("ERROR: the window must be 512x288, not ", root.size)
		quit(1)
		return
	var kept: Array[PackedByteArray] = []
	var found: Array[Dictionary] = []
	var all: Array[PackedByteArray] = []
	var stunts: Array = canvas.flight.stunts if "flight" in canvas else []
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
		var colors: Image = image.duplicate()
		image.convert(Image.FORMAT_L8)
		while image.get_width() > WIDE:       # Halving averages every pixel; other ways skip some.
			image.shrink_x2()
		var now := image.get_data()
		kept.append(now)
		colors.convert(Image.FORMAT_RGB8)     # The rule weighs the colors as the eye does.
		while colors.get_width() > WIDE:
			colors.shrink_x2()
		var rgb := colors.get_data()
		var seen := PackedByteArray()
		for k in WIDE * HIGH:
			seen.append(roundi(0.2126 * rgb[3 * k] + 0.7152 * rgb[3 * k + 1] + 0.0722 * rgb[3 * k + 2]))
		all.append(seen)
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
		if part <= 0.25 or map.big.any(func(b): return t > b.time - 1.3 and t < b.time + 0.6) or stunts.any(func(k): return t > k.from and t < k.to + 0.3):
			continue
		over += 1
		if found.is_empty() or t - found[-1].to > 0.3:
			found.append({from = t, to = t, part = part})
		found[-1].to = t
		found[-1].part = maxf(found[-1].part, part)
	var list := found.map(func(f): return "%.1f s %d%%" % [f.from, roundi(f.part * 100)])
	print("%s to %s s: %d frames, mean light %.3f, %d over a quarter: %s" % [args[1], args[2], many, light / many / 255 / (WIDE * HIGH), over, list])
	flashing(all, from)
	quit()


## Half a second at a time: how much of the picture flashes three times within the second that begins there.
func flashing(all: Array[PackedByteArray], from: int) -> void:
	var worst := [0.0, 0.0]
	var over: Array[String] = []
	for first in range(0, all.size() - 60, 30):
		var many := 0
		for k in WIDE * HIGH:
			var high := light_of(all[first][k])
			var low := high
			var way := 0
			var turns := 0
			for i in range(first, first + 60):
				var v := light_of(all[i][k])
				var falls := way >= 0 and v < high - 0.1 and v < 0.8
				var climbs := way <= 0 and v > low + 0.1 and low < 0.8 and not falls
				if falls or climbs:
					turns += 1
					way = -1 if falls else 1
					high = v
					low = v
				high = maxf(high, v)
				low = minf(low, v)
			many += int(turns >= 6)
		var part := float(many) / (WIDE * HIGH)
		var t := (from + first) / 60.0
		if part > worst[0]:
			worst = [part, t]
		if part > 0.25:
			over.append("%.1f s %d%%" % [t, roundi(part * 100)])
	print("  three flashes in a second: at most %d%% of the picture (at %.1f s), over a quarter: %s" % [roundi(worst[0] * 100), worst[1], over])


static func light_of(signal_: int) -> float:
	var v := signal_ / 255.0
	return v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4)
