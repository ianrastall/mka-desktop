extends RefCounted
## The canvases a song may ask for by name. One that says nothing, or a name that is not known here, gets the solar system.

const KNOWN := {
	"space_time": preload("res://space_time/space_time.gd"),
	"tube_city": preload("res://tube_city/tube_city.gd"),
}


static func of(map: SongMap) -> GDScript:
	return KNOWN.get(map.canvas, KNOWN.space_time)
