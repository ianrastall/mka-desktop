extends SceneTree
## godot --headless --path canvases -s res://tests/tell_city.gd -- SONG_FOLDER T,T,T
## Says what the ride through Tube City does at some moments, to hold it against the video's own numbers.

const Ride := preload("res://tube_city/ride.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var began := Time.get_ticks_msec()
	var ride := Ride.new(SongMap.read(args[0].path_join("map.json")))
	print("made in ", Time.get_ticks_msec() - began, " ms; ", ride.chambers.size(), " chambers, ", ride.plates.size(), " notes in them, table ", ride.table.get_size(), ", speed ", ride.levels)
	for t in args[1].split_floats(","):
		print(JSON.stringify(ride.at(t)))
	quit()
