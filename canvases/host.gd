extends Node
## Shows a canvas inside the player's window and follows the player's clock.
##
## The player starts it with `--wid <window>` and `res://host.tscn`, writes commands to its input,
## each ended by `|`, and reads answers from its output, one to a line:
##
##   song FOLDER|          get a song ready            ->  ready MILLISECONDS, and shown once it is drawn
##   time SECONDS SPEED|   where the song is now; speed 0 is paused
##   rest 1|               draw nothing until `rest 0`
##   hud 0|                take away the display in front, until `hud 1`
##   report 1|             say what every frame shows  ->  drew SECONDS FRAME_MS
##   quit|
##
## It also says `sized` whenever its window has taken a new size.
##
## The end mark is `|` because Godot 4.8 drops the last line ending it reads, and no path holds one.
##
## When the player goes away its end of the input closes, and the canvas closes with it.

const Canvas := preload("res://space_time/space_time.gd")
const Hud := preload("res://hud.gd")

var reader := Thread.new()
var lock := Mutex.new()
var waiting: Array[PackedStringArray] = []
var canvas: Node3D
var hud: Control
var wanted := true            # The display in front.
var anchor := 0.0             # Song time at the moment `heard`.
var heard := 0                # Ticks when the last time arrived, taken on the reading thread.
var speed := 0.0
var shown := -1.0
var reporting := false
var resting := false
var unseen := false           # The song has not been drawn yet.
var patch: ColorRect


func _ready() -> void:
	reader.start(read_commands)
	var user := OS.get_cmdline_user_args()
	if user.has("--patch"):
		# For measuring only: a corner that turns white and black every half second of the song.
		patch = ColorRect.new()
		patch.size = Vector2(48, 48)
		add_child(patch)
	get_window().size_changed.connect(func(): print("sized"))
	RenderingServer.frame_post_draw.connect(drawn)
	print("open ", DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE))


func drawn() -> void:
	if unseen and not resting and canvas and shown >= 0:
		unseen = false
		print("shown")


func read_commands() -> void:
	var rest := ""
	while true:
		# Not read_buffer_from_stdin: in 4.8 it does not say how much it read.
		var got := OS.read_string_from_stdin(65536)
		var now := Time.get_ticks_usec()
		if got.is_empty():
			break
		rest += got
		var parts := rest.split("|")
		rest = parts[-1]
		lock.lock()
		for i in parts.size() - 1:
			var command := parts[i].strip_edges()
			waiting.append(PackedStringArray([command.get_slice(" ", 0), command.substr(command.find(" ") + 1), str(now)]))
		lock.unlock()
	lock.lock()
	waiting.append(PackedStringArray(["quit", "", "0"]))
	lock.unlock()


func _process(delta: float) -> void:
	lock.lock()
	var commands := waiting
	waiting = []
	lock.unlock()
	for c in commands:
		obey(c[0], c[1], int(c[2]))
	if canvas == null:
		return
	var time := clampf(anchor + (Time.get_ticks_usec() - heard) / 1e6 * speed, 0.0, canvas.map.length)
	if time != shown:
		canvas.show_at(time)
		hud.show_at(time)
		shown = time
	if patch:
		patch.color = Color.WHITE if int(time * 2) % 2 else Color.BLACK
	if reporting:
		print("drew %.6f %.3f" % [time, delta * 1000])


func obey(what: String, with: String, when: int) -> void:
	match what:
		"song":
			var began := Time.get_ticks_msec()
			var map := SongMap.read(with.path_join("map.json"))
			if map.error:
				print("error ", map.error)
				return
			if canvas:
				canvas.free()
				hud.free()
			canvas = Canvas.new()
			add_child(canvas)
			hud = Hud.new()
			hud.visible = wanted
			add_child(hud)
			if patch:
				patch.move_to_front()
			canvas.prepare(map)
			hud.prepare(map, canvas)
			shown = -1.0
			unseen = true
			print("ready ", Time.get_ticks_msec() - began)
		"time":
			var parts := with.split(" ")
			anchor = float(parts[0])
			speed = float(parts[1])
			heard = when
			ease_off()
		"rest":
			resting = with == "1"
			RenderingServer.render_loop_enabled = not resting
			ease_off()
		"hud":
			wanted = with == "1"
			if hud:
				hud.visible = wanted
		"report":
			reporting = with == "1"
		"hang":
			# For measuring only: what the player does when a canvas stops answering.
			OS.delay_msec(int(with))
		"quit":
			get_tree().quit()


## While nothing moves, a frame is drawn only when something changes, such as the size.
func ease_off() -> void:
	OS.low_processor_usage_mode = resting or speed == 0.0


func _exit_tree() -> void:
	# After `quit` the reading thread still waits for input, and joining it would wait too.
	if not reader.is_alive():
		reader.wait_to_finish()
