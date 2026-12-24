class_name CampGround
extends MeshInstance3D
## Nền đất giẫm chặt ôm theo địa hình, mép loang lổ vào cỏ.

const RADIUS := 5.2
const RINGS := 9
const SPOKES := 28
const LIFT := 0.035


func _init(world: Node, camp: Transform3D) -> void:
	name = "Ground"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in RINGS + 1:
		for s in SPOKES:
			var flat := Vector2.from_angle(s * TAU / SPOKES) * RADIUS * r / RINGS
			var spot := camp * Vector3(flat.x, 0, flat.y)
			tool.set_uv(flat / RADIUS)
			tool.add_vertex(Vector3(flat.x, world.height_at(spot.x, spot.z) - camp.origin.y + LIFT, flat.y))
	for r in RINGS:
		for s in SPOKES:
			var a := r * SPOKES + s
			var b := r * SPOKES + (s + 1) % SPOKES
			for i: int in [a, a + SPOKES, b, b, a + SPOKES, b + SPOKES]:
				tool.add_index(i)
	tool.generate_normals()
	mesh = tool.commit()
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/vfx_ground.gdshader")
	material.set_shader_parameter("noise_tex", preload("res://shaders/textures/noise.png"))
	material_override = material
