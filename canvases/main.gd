extends Node
## Plays a song and shows a canvas for it. This is a stand for building canvases, not the player.
##
##   godot --path canvases -- --song=FOLDER [--at=SECONDS] [--shots=T,T,T --out=FOLDER] [--measure=SECONDS] [--window=WxH] [--to=SECONDS]

const Canvas := preload("res://space_time/space_time.gd")
const Voyager := preload("res://voyager/voyager.gd")      # Has no song: --canvas=voyager
const Theremin := preload("res://theremin/theremin.gd")   # Has a song folder of its own kind: --canvas=theremin

var args := {}
var canvas: Node3D
var player := AudioStreamPlayer.new()
var time := 0.0
var filming := false
var shots := PackedFloat64Array()
var frames := PackedFloat64Array()
var measured := 0.0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var parts := a.trim_prefix("--").split("=", true, 1)
		args[parts[0]] = parts[1] if parts.size() > 1 else ""
	filming = OS.has_feature("movie")
	var folder: String = args.get("song", "res://../build/test-song")
	if folder.begins_with("res://"):
		folder = ProjectSettings.globalize_path(folder)
	if args.has("window"):
		var size: PackedStringArray = args.window.split("x")
		get_window().size = Vector2i(int(size[0]), int(size[1]))
	var alone: bool = args.get("canvas", "") == "voyager"
	var theremin: bool = args.get("canvas", "") == "theremin"
	var map: SongMap = null
	if not (alone or theremin):
		map = SongMap.read(folder.path_join("map.json"))
		if map.error:
			push_error(map.error)
			get_tree().quit(1)
			return
	canvas = Theremin.new() if theremin else Voyager.new() if alone else Canvas.new()
	add_child(canvas)
	if theremin:
		canvas.open(folder)
	else:
		canvas.prepare(map)
		if FileAccess.file_exists(folder.path_join("way.json")):
			canvas.music = load("res://space_time/music_way.gd").new()
			canvas.music.open(folder, canvas)
		if FileAccess.file_exists(folder.path_join("show.json")):
			canvas.labels = load("res://space_time/labels.gd").new()
			canvas.labels.open(canvas.labels.read(folder.path_join("show.json")), canvas)
	time = float(args.get("at", "0"))
	for t in args.get("shots", "").split(",", false):
		shots.append(float(t))
	get_window().unfocusable = busy()
	if shots.size():
		take_shots()
		return
	if args.has("measure"):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	elif not alone:
		player.stream = AudioStreamWAV.load_from_file(folder.path_join("song.wav"))
		add_child(player)
		player.play(time)


func take_shots() -> void:
	set_process(false)
	for t in shots:
		show_at(t)
		for i in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(args.out.path_join("%07.2f.png" % t))
	get_tree().quit()


func _process(delta: float) -> void:
	time += delta
	if args.has("measure"):
		# The whole song in the seconds given, as fast as the machine draws.
		measured += delta
		var view := get_viewport().get_viewport_rid()
		if measured > 0.5:
			frames.append(delta * 1000)
			frames.append(RenderingServer.viewport_get_measured_render_time_gpu(view))
			frames.append(canvas.spent)
			time = (measured - 0.5) / float(args.measure) * length()
		if time >= length():
			report()
			return
	elif player.playing and not filming:
		var heard := player.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
		# Follow the sound smoothly; jump only when far from it.
		time = heard if absf(heard - time) > 0.1 else lerpf(time, heard, 0.05)
	if time >= float(args.get("to", length())):
		get_tree().quit()
		return
	show_at(time)


func length() -> float:
	return canvas.length if canvas is Voyager else canvas.map.length


func show_at(t: float) -> void:
	canvas.show_at(t)


func report() -> void:
	set_process(false)
	for i in 3:
		var part := PackedFloat64Array()
		for k in range(i, frames.size(), 3):
			part.append(frames[k])
		part.sort()
		print("%s: middle %.2f ms, 99%% under %.2f ms, longest %.2f ms (%d frames)" % [["Frame", "Graphics", "Script"][i], part[part.size() / 2], part[int(part.size() * 0.99)], part[-1], part.size()])
	print("Size %s on %s" % [get_viewport().get_visible_rect().size, RenderingServer.get_video_adapter_name()])
	get_tree().quit()


## At work by itself. Then it takes no keys, and leaves them to the window someone is typing in.
func busy() -> bool:
	return filming or shots.size() > 0 or args.has("measure")


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not busy():
		match event.keycode:
			KEY_ESCAPE:
				get_tree().quit()
			KEY_F, KEY_F11:
				var full := get_window().mode == Window.MODE_FULLSCREEN
				get_window().mode = Window.MODE_WINDOWED if full else Window.MODE_FULLSCREEN
			KEY_SPACE:
				player.stream_paused = not player.stream_paused
				set_process(not player.stream_paused)
			KEY_RIGHT, KEY_LEFT:
				time = clampf(time + (5 if event.keycode == KEY_RIGHT else -5), 0, length() - 1)
				player.play(time)
