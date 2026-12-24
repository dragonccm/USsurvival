class_name BossWave
extends MeshInstance3D
## Hình của vòng sóng băng; bán kính do BossHazards đặt mỗi tick để khớp với chỗ gây sát thương.

const SEGMENTS := 96


func _init(p_mesh: Mesh, material: ShaderMaterial) -> void:
	mesh = p_mesh
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 30.0
	visible = false


static func band() -> ArrayMesh:
	var verts := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in SEGMENTS + 1:
		var a := i * TAU / SEGMENTS
		for up: float in [0.0, 1.0]:
			verts.append(Vector3(sin(a), up, cos(a)))
			uv.append(Vector2(float(i) / SEGMENTS, up))
		if i > 0:
			var v := verts.size()
			idx.append_array([v - 4, v - 3, v - 2, v - 2, v - 3, v - 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


func show_at(at: Vector3, reach: float, share: float) -> void:
	position = at
	visible = share < 1.0
	set_instance_shader_parameter(&"reach", reach)
	set_instance_shader_parameter(&"fade", smoothstep(0.7, 1.0, share))
