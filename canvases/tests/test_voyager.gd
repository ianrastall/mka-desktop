extends SceneTree
## godot --headless --path canvases -s res://tests/test_voyager.gd
## The flight of Voyager 2 against what NASA says of it.

const Voyager := preload("res://voyager/voyager.gd")

# Day, kilometers from the center of the planet: science.nasa.gov/mission/voyager and the mission's own reports.
const PASSES := {"Jupiter": ["1979-07-09", 721670.0], "Saturn": ["1981-08-26", 161000.0], "Uranus": ["1986-01-24", 107000.0], "Neptune": ["1989-08-25", 29240.0]}

var wrong := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		wrong += 1
		print("WRONG: ", what)


func _init() -> void:
	var v := Voyager.new()
	v.about = JSON.parse_string(FileAccess.get_file_as_string("res://voyager/voyage.json"))
	v.rows = FileAccess.get_file_as_bytes("res://voyager/voyage.bin").to_float32_array()
	v.length = v.about.length
	v.wide = v.about.columns.size()
	for i in v.wide:
		v.column[v.about.columns[i]] = i
	check(v.rows.size() == v.wide * (int(v.length * v.about.rate) + 1), "the size of voyage.bin")
	for name_: String in PASSES:
		var i: int = v.about.planets.find(name_)
		var t: float = v.about.passes[i]
		var date := Time.get_date_string_from_unix_time(int((float(v.about.launch) + v.days(t) - 2440587.5) * 86400))
		check(date == PASSES[name_][0], "%s on %s" % [name_, date])
		check(absf(v.place(t, name_).length() / PASSES[name_][1] - 1) < 0.005, "%s at %.0f km" % [name_, v.place(t, name_).length()])
	var before := -1.0
	var turned := 0.0
	var looked := v.place(0, "look")
	for k in int(v.length * 60):
		var t := k / 60.0
		check(v.days(t) > before, "time goes back at %.2f" % t)
		before = v.days(t)
		var look: Vector3 = v.place(t, "look")
		turned = maxf(turned, rad_to_deg(look.angle_to(looked)) * 60 / v.value(t, "view"))
		looked = look
		for name_: String in v.about.moons:       # Miranda came nearest, 28,238 km. Between two rows too.
			for part in [0.0, 0.004, 0.012]:
				var far := v.place(t + part, name_).length()
				check(far == 0.0 or far > 28000, "%s is %.0f km from us at %.3f" % [name_, far, t + part])
		# From the Sun to us and on to the planet is where the planet truly goes round.
		for name_: String in v.about.planets:
			var au: float = (v.place(t, "at") + v.place(t, name_) / v.AU).length()
			var e: Array = v.Solar.Journey.ORBITS[name_]
			check(au > e[0] * (1 - e[2]) * 0.99 and au < e[0] * (1 + e[2]) * 1.01, "%s stands %.2f au from the Sun at %.2f" % [name_, au, t])
	check(turned < 2.6, "the view turns by %.2f of its height a second" % turned)
	check(v.value(v.about.passes[1] + 2, "speed") > v.value(v.about.passes[1] - 2, "speed") + 5, "Jupiter throws us on")
	print("All passed" if wrong == 0 else "%d wrong" % wrong)
	v.free()
	quit(1 if wrong else 0)
