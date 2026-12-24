class_name FarIsland
extends MeshInstance3D
## Bóng cả hòn đảo ở độ phân giải thô, chỉ hiện ngoài vùng chunk đã nạp để đường chân trời không bị cụt.

const STEP := 12.0
const HALF := 62 ## số ô mỗi phía
const SINK := 2.5 ## hạ xuống để không chọc qua mesh thật ở vùng giáp ranh

var _material: ShaderMaterial


func setup(builder: ChunkBuilder, waves: OceanWaves, terrain: ShaderMaterial) -> void:
	_material = terrain.duplicate() as ShaderMaterial
	var side := HALF * 2 + 1
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for j in side:
		for i in side:
			var p := Vector2(i - HALF, j - HALF) * STEP
			var h := waves.floor_height(p)
			verts.append(Vector3(p.x, h - SINK, p.y))
			normals.append(Vector3(
					waves.floor_height(p - Vector2(STEP, 0)) - waves.floor_height(p + Vector2(STEP, 0)), STEP * 2.0,
					waves.floor_height(p - Vector2(0, STEP)) - waves.floor_height(p + Vector2(0, STEP))).normalized())
			var tint := builder.ground_tint(builder.generator.biome_weights(p.x, p.y), p.x, p.y, builder.generator.land_weights(p.x, p.y))
			# Ở xa không còn cây, tô sẵn màu tán rừng.
			tint = tint.lerp(Color(0.035, 0.095, 0.055), tint.a * 0.85)
			tint.a = 0.0
			colors.append(tint)
	var idx := PackedInt32Array()
	for j in side - 1:
		for i in side - 1:
			var a := j * side + i
			if maxf(maxf(verts[a].y, verts[a + 1].y), maxf(verts[a + side].y, verts[a + side + 1].y)) < -SINK - 1.0:
				continue
			# Đáy biển phẳng xa bờ: không ai thấy.
			if (verts[a] * Vector3(1, 0, 1)).length() > IslandGenerator.WORLD_RADIUS + 60.0:
				continue
			idx.append_array([a, a + 1, a + side + 1, a, a + side + 1, a + side])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = out
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func update(center: Vector3, covered_radius: float) -> void:
	_material.set_shader_parameter("clip_center", Vector2(center.x, center.z))
	_material.set_shader_parameter("clip_radius", covered_radius)
