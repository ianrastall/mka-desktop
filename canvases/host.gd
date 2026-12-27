extends Node
## Shows a canvas inside the player's window and follows the player's clock.
##
## The player starts it with `--wid <window>` and `res://host.tscn`, writes commands to its input,
## each ended by `|`, and reads answers from its output, one to a line:
##
##   song FOLDER|          get a song ready            ->  ready MILLISECONDS, and shown once it is drawn; working every second until then
##   next FOLDER|          get the song ready that comes after this one, without showing it  ->  prepared MILLISECONDS. When `song` asks for it, it is there at once
##   time SECONDS SPEED|   where the song is now; speed 0 is paused
##   rest 1|               draw nothing until `rest 0`
##   report 1|             say what every frame shows  ->  drew SECONDS FRAME_MS
##   quit|
##
## It also says `sized` whenever its window has taken a new size.
##
## The end mark is `|` because Godot 4.8 drops the last line ending it reads, and no path holds one.
##
## When the player goes away its end of the input closes, and the canvas closes with it.

const Canvases := preload("res://canvases.gd")

var reader := Thread.new()
var planner: Thread            # Makes a song's picture ready, which takes seconds for a long one. The window answers meanwhile.
var making := ""               # The folder it is at work on.
var stale: Thread              # An earlier one, at work on a song that is no longer the first to be wanted.
var next := ""                 # The folder of the song that is asked for and not shown yet,
var after := ""                # and of the one that comes after it.
var kept := {}                 # That one, made ready: its folder, and what make() gave.
var began := 0
var said := 0
var lock := Mutex.new()
var waiting: Array[PackedStringArray] = []
var canvas: Node3D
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
			waiting.append(PackedStringArray([command.get_slice(" ", 0), command.substr(command.find(" ") + 1) if " " in command else "", str(now)]))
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
	lay_out()
	if canvas == null or next != "":     # The clock is that of the song to come: what is shown stands still until it is there.
		return
	var time := clampf(anchor + (Time.get_ticks_usec() - heard) / 1e6 * speed, 0.0, canvas.map.length)
	if time != shown:
		canvas.show_at(time)
		shown = time
	if patch:
		patch.color = Color.WHITE if int(time * 2) % 2 else Color.BLACK
	if reporting:
		print("drew %.6f %.3f" % [time, delta * 1000])


func obey(what: String, with: String, when: int) -> void:
	match what:
		"song":
			next = with
			began = when / 1000
			ease_off()
		"next":
			after = with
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
		"report":
			reporting = with == "1"
		"hang":
			# For measuring only: what the player does when a canvas stops answering.
			OS.delay_msec(int(with))
		"quit":
			get_tree().quit()


## Gets the song ready that was asked for last, and then the one after it. One is made at a time.
func lay_out() -> void:
	if stale and not stale.is_alive():
		drop(stale.wait_to_finish())
		stale = null
	if planner:
		if planner.is_alive() and next != "" and making != next and not stale:
			stale = planner          # Nobody waits for a song that comes later.
			planner = null
	if planner:
		if planner.is_alive():
			if next != "" and Time.get_ticks_msec() - said >= 1000:
				said = Time.get_ticks_msec()
				print("working")
			return
		var got: Dictionary = planner.wait_to_finish()
		planner = null
		if making in [next, after]:
			drop(kept)
			kept = got
			if making != next:
				print("prepared ", got.took)
		else:                        # Neither is wanted any more.
			drop(got)
	if next != "" and kept.get("folder", "") == next:
		var got := kept
		kept = {}
		next = ""
		take(got)
	elif next != "":
		make(next)
	elif after != "" and not stale and kept.get("folder", "") != after:
		make(after)
	ease_off()


## All of it is done away from the screen. The picture that is shown goes on meanwhile.
func make(folder: String) -> void:
	drop(kept)
	kept = {}
	making = folder
	said = Time.get_ticks_msec()
	planner = Thread.new()
	planner.start(func() -> Dictionary:
		var start := Time.get_ticks_msec()
		var map := SongMap.read(folder.path_join("map.json"))
		if map.error:
			return {folder = folder, error = map.error, took = 0}
		var kind := Canvases.of(map)
		var plan: Dictionary = kind.plan(map)
		var made: Node3D = kind.new()
		made.prepare(map, plan)
		return {folder = folder, canvas = made, took = Time.get_ticks_msec() - start}, Thread.PRIORITY_LOW)


func drop(got: Dictionary) -> void:
	if got.has("canvas"):
		got.canvas.free()


func take(got: Dictionary) -> void:
	if got.has("error"):
		print("error ", got.error)
		return
	if canvas:
		canvas.free()
	canvas = got.canvas
	if after == got.folder:
		after = ""
	add_child(canvas)
	if patch:
		patch.move_to_front()
	shown = -1.0
	unseen = true
	print("ready ", Time.get_ticks_msec() - began)


## While nothing moves, a frame is drawn only when something changes, such as the size.
func ease_off() -> void:
	OS.low_processor_usage_mode = resting or speed == 0.0 or next != ""


func _exit_tree() -> void:
	# After `quit` the reading thread still waits for input, and joining it would wait too.
	if not reader.is_alive():
		reader.wait_to_finish()
	for thread: Thread in [planner, stale]:
		if thread:
			drop(thread.wait_to_finish())
	drop(kept)
