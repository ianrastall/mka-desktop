extends SceneTree
## godot --headless --path canvases -s res://tools/licenses.gd -- OUT.txt
## Writes the licences of Godot and of everything inside it, as the running Godot reports them.


func _initialize() -> void:
	var out := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	out.store_line("Godot Engine %s\nhttps://godotengine.org\n" % Engine.get_version_info().string)
	out.store_line(Engine.get_license_text())
	out.store_line("\nParts of Godot by others\n========================\n")
	for part in Engine.get_copyright_info():
		out.store_line(part.name)
		for p in part.parts:
			for c in p.copyright:
				out.store_line("  Copyright " + c)
			out.store_line("  License: " + p.license)
		out.store_line("")
	out.store_line("License texts\n=============\n")
	var texts := Engine.get_license_info()
	for name in texts:
		out.store_line("%s\n%s\n%s\n" % [name, "-".repeat(name.length()), texts[name]])
	out.close()
	quit()
