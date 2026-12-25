extends SceneTree
## godot --headless --path canvases -s res://tests/test_theremin.gd -- SONG_FOLDER
## The flight laid out for a mix (mix/make_orb.py): the beat never runs back, the view stays calm, nothing jumps, and the planets are passed as they were.

const Theremin := preload("res://theremin/theremin.gd")
const NEAREST := {"Jupiter": 721670.0, "Saturn": 161000.0, "Uranus": 107000.0, "Neptune": 29240.0}

var wrong := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		wrong += 1
		if wrong < 20:
			print("WRONG: ", what)


func _init() -> void:
	# A window cut from the lines of a file: what is before its beginning or after its end is empty.
	var file := PackedFloat32Array()
	for i in 10:
		file.append_array([i + 1.0, 0, 0, 0])
	for first in [-3, 0, 4, 8, 12]:
		var got: Image = Theremin.cut(file.to_byte_array(), first, 4, 1, Image.FORMAT_RGBAF, 16)
		for k in 4:
			var at: int = first + k
			check(is_equal_approx(got.get_pixel(0, k).r, at + 1.0 if at >= 0 and at < 10 else 0.0), "line %d of a window from %d" % [k, first])

	var folder: String = OS.get_cmdline_user_args()[0]
	var v := Theremin.new()
	v.about = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("theremin.json")))
	v.rows = FileAccess.get_file_as_bytes(folder.path_join("flight.bin")).to_float32_array()
	v.length = v.about.length
	v.wide = v.about.columns.size()
	for i in v.wide:
		v.column[v.about.columns[i]] = i
	check(v.rows.size() == v.wide * ceili(v.length * v.about.rate), "the size of flight.bin")
	for x in v.rows:
		if not is_finite(x):
			check(false, "a number in flight.bin that is none")
			break
	var beats := v.value(v.length, "beat")
	check(absf(FileAccess.get_size(folder.path_join("sheet.bin")) / (v.about.fine * 8.0 * v.about.per_beat) - beats) < 1, "the size of sheet.bin")
	for name_: String in ["near", "high"]:
		check(absf(FileAccess.get_size(folder.path_join(name_ + ".bin")) / (v.about.lanes * 64.0) - beats) < 1, "the size of %s.bin" % name_)
	var nearest := {}
	var before := {}
	var most := 0.0
	var when := 0.0
	for k in int((v.length - 1) * 30):
		var t := k / 30.0
		var now := {"beat": v.value(t, "beat"), "heading": v.value(t, "heading"), "view": v.value(t, "view"), "down": v.value(t, "down"), "height": v.value(t, "height")}
		if before:
			var went: float = (now.beat - before.beat) * 30
			check(went > 0.02 and went < 2.6, "%.2f beats a second at %.2f" % [went, t])
			var turned: float = (absf(now.heading - before.heading) + absf(now.down - before.down)) * 30 / now.view
			if turned > most:
				most = turned
				when = t
			check(absf(now.height - before.height) < 0.2, "the height jumps at %.2f" % t)
			check(absf(now.view - before.view) < 0.1, "the width of the view jumps at %.2f" % t)
		before = now
		for name_: String in v.about.planets:
			nearest[name_] = minf(nearest.get(name_, 1e12), v.place(t, name_).length())
		for name_: String in v.about.moons:
			var far := v.place(t, name_).length()
			check(far == 0.0 or far > 28000, "%s is %.0f km from us at %.2f" % [name_, far, t])
	check(most < 0.06, "the view turns by %.3f of its height a second at %.1f" % [most, when])
	for name_: String in NEAREST:
		check(absf(nearest[name_] / NEAREST[name_] - 1) < 0.005, "%s passed at %.0f km" % [name_, nearest[name_]])
	print("The view turns by at most %.3f of its height a second, at %.1f." % [most, when])
	print("All passed" if wrong == 0 else "%d wrong" % wrong)
	v.free()
	quit(1 if wrong else 0)
