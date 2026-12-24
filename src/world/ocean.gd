class_name Ocean
extends MeshInstance3D
## Mặt biển: lưới tròn đi theo camera, dày ở gần và thưa dần ra chân trời.

const SEGMENTS := 144
const RINGS := 74
const NEAR_RADIUS := 1.2
const FAR_RADIUS := 3200.0

var waves: OceanWaves
var _material := ShaderMaterial.new()


func setup(p_waves: OceanWaves) -> void:
	waves = p_waves
	mesh = _build_disc()
	_material.shader = preload("res://shaders/ocean.gdshader")
	_material.set_shader_parameter("depth_map", waves.depth_texture())
	_material.set_shader_parameter("ripple_tex", preload("res://shaders/textures/water.png"))
	_material.set_shader_parameter("map_extent", OceanWaves.MAP_EXTENT)
	_material.set_shader_parameter("full_depth", OceanWaves.FULL_DEPTH)
	_material.set_shader_parameter("shore_swell", OceanWaves.SHORE_SWELL)
	_material.set_shader_parameter("steepness", OceanWaves.STEEPNESS)
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	custom_aabb = AABB(Vector3(-FAR_RADIUS, -4, -FAR_RADIUS), Vector3(FAR_RADIUS * 2, 8, FAR_RADIUS * 2))


func update(delta: float, center: Vector3, wind_angle: float, wind: float, time: float) -> void:
	waves.advance(delta, wind_angle, wind)
	position = Vector3(center.x, 0, center.z)
	_material.set_shader_parameter("waves", waves.params)
	_material.set_shader_parameter("ripple_time", time)


static func _build_disc() -> ArrayMesh:
	var verts := PackedVector3Array([Vector3.ZERO])
	var idx := PackedInt32Array()
	for r in RINGS:
		var t := float(r) / (RINGS - 1)
		var radius := NEAR_RADIUS * pow(FAR_RADIUS / NEAR_RADIUS, t)
		# Gần camera giãn đều ~1 m, xa mới giãn theo cấp số nhân.
		radius = maxf(radius, NEAR_RADIUS * (r + 1))
		for s in SEGMENTS:
			var a := TAU * (s + 0.5 * (r % 2)) / SEGMENTS
			verts.append(Vector3(cos(a) * radius, 0, sin(a) * radius))
	for s in SEGMENTS:
		idx.append_array([0, 1 + s, 1 + (s + 1) % SEGMENTS])
	for r in RINGS - 1:
		for s in SEGMENTS:
			var n := (s + 1) % SEGMENTS
			var a := 1 + r * SEGMENTS + s
			var b := 1 + r * SEGMENTS + n
			var c := a + SEGMENTS
			var d := b + SEGMENTS
			if r % 2 == 0:
				idx.append_array([a, c, b, b, c, d])
			else:
				idx.append_array([a, c, d, a, d, b])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out
