extends SceneTree
## Draws moments of each song given, to find what breaks a canvas: tests/stage6_broken.py runs it on made-up maps.
##
##   Godot --headless --path canvases --script res://tests/draw_maps.gd -- SONG_FOLDER...

const Canvases := preload("res://canvases.gd")


func _process(_delta: float) -> bool:
	var slowest := 0
	var folders := OS.get_cmdline_user_args()
	for folder in folders:
		print("map ", folder)
		var began := Time.get_ticks_msec()
		var map := SongMap.read(folder.path_join("map.json"))
		if map.error:
			print("ERROR ", map.error)
			continue
		var kind := Canvases.of(map)
		var canvas: Node3D = kind.new()
		canvas.prepare(map, kind.plan(map))
		root.add_child(canvas)
		slowest = maxi(slowest, Time.get_ticks_msec() - began)
		for k in 41:
			canvas.show_at(map.length * k / 40.0)
			var eye: Transform3D = canvas.camera.global_transform
			if not eye.is_finite() or not is_finite(canvas.camera.fov):
				print("ERROR the camera is nowhere")
				break
		for d in map.drums.slice(0, 40):
			canvas.show_at(clampf(d.time, 0.0, map.length))
		canvas.free()
	print("All drawn: %d songs, slowest to get ready %d ms" % [folders.size(), slowest])
	return true
