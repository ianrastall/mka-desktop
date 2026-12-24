extends Node3D
## A skateboard drawn as wire: a dark deck with bright edges, two trucks and four wheels.
## It lies along -z, with its top towards +y.

const HALF := 1.5
const WIDE := 0.42

var material := ShaderMaterial.new()


func _init() -> void:
	material.shader = preload("res://space_time/wire.gdshader")
	add_child(deck(0.0))
	add_child(deck(-0.05))
	var bright := ShaderMaterial.new()
	bright.shader = material.shader
	bright.set_shader_parameter("plain", Vector4(0.89, 0.48, 0.13, 1))
	var dark := ShaderMaterial.new()
	dark.shader = material.shader
	dark.set_shader_parameter("plain", Vector4(0.04, 0.022, 0.009, 1))
	for end: float in [-0.85, 0.85]:
		var axle := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(WIDE * 1.7, 0.05, 0.09)
		axle.mesh = box
		axle.material_override = dark
		axle.position = Vector3(0, -0.2, end)
		add_child(axle)
		for side: float in [-1.0, 1.0]:
			var wheel := MeshInstance3D.new()
			var ring := TorusMesh.new()
			ring.inner_radius = 0.07
			ring.outer_radius = 0.125
			ring.rings = 20
			ring.ring_segments = 8
			wheel.mesh = ring
			wheel.material_override = bright
			wheel.rotation.z = PI / 2
			wheel.position = Vector3(side * WIDE * 0.85, -0.2, end)
			add_child(wheel)


static func deck(drop: float) -> MeshInstance3D:
	const ROUND := 64
	const INSETS := [0.0, 0.03, 0.08, 0.2, 0.42]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for inset: float in INSETS:
		for i in ROUND:
			var a := i * TAU / ROUND
			var x := signf(cos(a)) * pow(absf(cos(a)), 0.45) * WIDE * (1 - inset / 0.42)
			var z := signf(sin(a)) * pow(absf(sin(a)), 0.62) * (HALF - inset)
			var kick := maxf(0, absf(z) / HALF - 0.62) / 0.38
			tool.set_uv(Vector2(inset, 0))
			tool.add_vertex(Vector3(x, kick * kick * 0.34 + drop, z))
	for r in INSETS.size() - 1:
		for i in ROUND:
			var j := (i + 1) % ROUND
			for k in [r * ROUND + i, r * ROUND + j, (r + 1) * ROUND + i, r * ROUND + j, (r + 1) * ROUND + j, (r + 1) * ROUND + i]:
				tool.add_index(k)
	var part := MeshInstance3D.new()
	part.mesh = tool.commit()
	return part


func _ready() -> void:
	for i in 2:
		get_child(i).material_override = material
