extends SceneTree
## godot --headless --path canvases -s res://tools/make_sky.gd -- BSC5.DAT.GZ MILKYWAY.EXR
## Makes space_time/sky: the stars as points and the Milky Way behind them.
## third_party/README.md says where the two files come from.
##
## The stars are laid out from the plane of the Earth's orbit: +y is its north, +z the direction of
## longitude 0 (where the Sun stands in March) and +x that of longitude 90.

const TILT := 23.4392911      # Degrees between the Earth's equator and its orbit, J2000.


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	make_stars(args[0])
	make_milky_way(args[1])
	quit()


func make_stars(path: String) -> void:
	var lines := FileAccess.get_file_as_bytes(path).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).get_string_from_ascii().split("\n")
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var sizes := PackedVector2Array()
	for l in lines:
		if l.substr(75, 2).strip_edges() == "" or l.substr(102, 5).strip_edges() == "":
			continue                # Fourteen entries turned out to be no stars.
		var ra := deg_to_rad((l.substr(75, 2).to_float() + l.substr(77, 2).to_float() / 60 + l.substr(79, 4).to_float() / 3600) * 15)
		var dec := deg_to_rad(l.substr(84, 2).to_float() + l.substr(86, 2).to_float() / 60 + l.substr(88, 2).to_float() / 3600)
		if l[83] == "-":
			dec = -dec
		var q := Vector3(cos(dec) * cos(ra), cos(dec) * sin(ra), sin(dec)).rotated(Vector3.RIGHT, -deg_to_rad(TILT))
		points.append(Vector3(q.y, q.z, q.x))
		var bv := l.substr(109, 5).strip_edges()
		colors.append(color_of(bv.to_float() if bv else 0.4))
		sizes.append(Vector2(l.substr(102, 5).to_float(), 0))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = sizes
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, arrays)
	print("%d stars, %s" % [points.size(), error_string(ResourceSaver.save(mesh, "res://space_time/sky/stars.res", ResourceSaver.FLAG_COMPRESS))])


## The color of a star from its B-V index: the temperature after Ballesteros, then the color of a glowing body.
static func color_of(bv: float) -> Color:
	var k := 46.0 * (1 / (0.92 * bv + 1.7) + 1 / (0.92 * bv + 0.62))     # Hundreds of kelvin.
	var c := Color(1, 1, 1)
	if k > 66:
		c.r = clampf(1.2929 * pow(k - 60, -0.1332), 0, 1)
		c.g = clampf(1.1299 * pow(k - 60, -0.0755), 0, 1)
	else:
		c.g = clampf(0.3901 * log(k) - 0.6318, 0, 1)
		c.b = clampf(0.5432 * log(k - 10) - 1.1963, 0, 1)
	return c


func make_milky_way(path: String) -> void:
	var sky := Image.load_from_file(path)
	var most := []
	for i in 20000:
		var c := sky.get_pixel(randi() % sky.get_width(), randi() % sky.get_height())
		most.append(maxf(c.r, maxf(c.g, c.b)))
	most.sort()
	print("%s, format %d; brightness: middle %.4f, 90%% %.4f, 99%% %.4f, 99.9%% %.4f" % [sky.get_size(), sky.get_format(), most[10000], most[18000], most[19800], most[19980]])
	var gain: float = 0.8 / most[19980]
	sky.convert(Image.FORMAT_RGBF)
	for y in sky.get_height():
		for x in sky.get_width():
			var c := sky.get_pixel(x, y) * gain
			sky.set_pixel(x, y, Color(minf(c.r, 1), minf(c.g, 1), minf(c.b, 1)).linear_to_srgb())
	sky.convert(Image.FORMAT_RGB8)
	print(error_string(sky.save_jpg("res://space_time/sky/milky_way.jpg", 0.94)))
