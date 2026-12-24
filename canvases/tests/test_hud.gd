extends SceneTree
## Tests the words and the display: godot --headless --path canvases -s res://tests/test_hud.gd -- SONG_FOLDER ...
## The LRC lines are made up here. Each folder must hold a map.json.

const Canvas := preload("res://space_time/space_time.gd")
const Hud := preload("res://hud.gd")

var failed := 0
var finished := 0         # A script error ends a part without a word, so count those that reach their end.


func check(what: bool, text: String) -> void:
	if not what:
		failed += 1
		print("FAILED: ", text)


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	await process_frame
	words()
	for folder in OS.get_cmdline_user_args():
		display(folder)
	check(finished == 1 + OS.get_cmdline_user_args().size(), "%d parts reached their end" % finished)
	print("All passed" if failed == 0 else "%d failed" % failed)
	quit(mini(failed, 1))


func words() -> void:
	var path := "user://test.lrc"
	FileAccess.open(path, FileAccess.WRITE).store_string("[ti:Nothing]\n[00:20.00][00:05.50]plain and twice\n[00:01.00]<00:01.00>one <00:01.50>two <00:02.25>\n[00:30.00]\nno time\n[01:02]<01:02.00>last\n")
	var map := SongMap.from({length = 80.0})
	map.read_lyrics(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	check(map.lyrics.map(func(l): return l.time) == [1.0, 5.5, 20.0, 62.0], "the lines in their order, the empty one left out: %s" % str(map.lyrics))
	if map.lyrics.size() == 4:
		var line := map.lyrics[0]
		check(line.words.map(func(w): return [w.time, w.text]) == [[1.0, "one"], [1.5, "two"]] and line.end == 2.25, "words with times of their own: %s" % str(line))
		check(map.lyrics[1].words.map(func(w): return w.text) == ["plain", "and", "twice"] and map.lyrics[1].end == 10.5, "a plain line: %s" % str(map.lyrics[1]))
	map.lyrics.clear()
	map.read_lyrics("user://not there.lrc")
	check(map.lyrics.is_empty(), "no file, no words")
	finished += 1


func display(folder: String) -> void:
	var map := SongMap.read(folder.path_join("map.json"))
	var canvas: Node3D = Canvas.new()
	root.add_child(canvas)
	canvas.prepare(map)
	var hud: Control = Hud.new()
	root.add_child(hud)
	hud.prepare(map, canvas)
	check(not hud.notices.is_empty(), folder + ": it has notices")
	for i in range(1, hud.notices.size()):
		check(hud.notices[i].time - hud.notices[i - 1].time > Hud.LASTS, "%s: the notice at %.1f s comes too soon" % [folder, hud.notices[i].time])
	var fastest := 0.0
	var t := 0.0
	while t < map.length:
		canvas.show_at(t)
		var now: Dictionary = canvas.readings(t)
		for key in ["shown", "light", "share", "au", "high", "load", "roll"]:
			check(is_finite(now[key]), "%s: %s at %.1f s is %s" % [folder, key, t, now[key]])
		check(now.shown >= 0 and now.shown <= 1 and now.share <= 1.02 and now.au > 0, "%s: figures at %.1f s: %s" % [folder, t, str(now)])
		if t < canvas.flight.drama.begins:
			check(now.shown == 0, "%s: nothing is shown before the music, at %.1f s" % [folder, t])
		fastest = maxf(fastest, now.light)
		t += maxf(0.37, map.length / 600)
	print("%s: %d notices, %d lines, at most %.0f times the speed of light" % [folder.get_file(), hud.notices.size(), map.lyrics.size(), fastest])
	hud.free()
	canvas.free()
	finished += 1
