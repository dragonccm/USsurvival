class_name Ruins
extends Node3D
## Đền cổ gần điểm xuất phát: vòng đá đứng, hàng cột dẫn vào và cổng vòm mở ra đúng hướng Yggdrasil.

const MODELS := "res://assets/models/%s.glb"
const RING_RADIUS := 14.0
const RING_STONES := 11
const RUNE_COLOR := Color(0.34, 0.80, 1.0)

var runestones: Array[Runestone] = [] ## bia đầu tiên ở giữa vòng đá, gần lối vào nhất

var _generator: IslandGenerator
var _rng := RandomNumberGenerator.new()
var _parts: Dictionary = {} ## tên -> Mesh
var _shapes: Dictionary = {} ## tên -> Shape3D
var _lights: Array[OmniLight3D] = []


func setup(generator: IslandGenerator) -> void:
	_generator = generator
	_rng.seed = hash([generator.world_seed, "ruins"])
	for id in ["standing_stone", "ruin_pillar", "ruin_arch", "runestone"]:
		var meshes := ScatterLibrary.load_parts(MODELS % id)
		if meshes.is_empty():
			continue
		var mesh := meshes[0]
		for s in mesh.get_surface_count():
			mesh.surface_set_material(s, ScatterLibrary.convert_material(mesh.surface_get_material(s) as BaseMaterial3D, false, true))
		_parts[id] = mesh
		_shapes[id] = mesh.create_trimesh_shape()

	# Toạ độ cục bộ: x = ngang, y = dọc theo hướng nhìn ra cây.
	for i in RING_STONES:
		var a := TAU * (i + 0.5) / RING_STONES
		var p := Vector2(sin(a), -cos(a)) * (RING_RADIUS + _rng.randf_range(-0.8, 0.8))
		# Chừa lối vào phía người chơi và khoảng nhìn sau cổng vòm.
		if absf(p.x) < 4.5:
			continue
		_place("standing_stone", p, a, _rng.randf_range(0.85, 1.45), 0.13)
	_place("ruin_arch", Vector2(0, 11.0), 0.0, 1.25, 0.0)
	for row in 3:
		for side: float in [-1.0, 1.0]:
			var leaning := 0.05 if row != 1 else 0.16
			_place("ruin_pillar", Vector2(side * 4.6, -19.0 + row * 6.2), _rng.randf() * TAU, _rng.randf_range(0.8, 1.15), leaning)
	_place_rune(Vector2(-3.4, 2.5), 0.45, 1.05, "Chín cõi treo trên một thân cây. Kẻ đã ngã xuống sẽ thức dậy dưới tán của nó.")
	_place_rune(Vector2(6.8, 6.4), -0.6, 0.9, "Odin treo mình chín đêm để học chữ rune. Ngươi định trả giá bằng gì?")
	_place_rune(Vector2(-7.6, -9.0), 0.8, 0.85, "Lửa giữ người sống, mái che giữ lửa. Hãy dựng đại sảnh trước khi đông về.")


func update(night: float) -> void:
	for light in _lights:
		light.light_energy = lerpf(0.35, 2.2, night)


func _to_world(p: Vector2) -> Vector3:
	var dir := IslandGenerator.TREE_DIR
	var flat := _generator.ruin_center + dir * p.y + Vector2(-dir.y, dir.x) * p.x
	return Vector3(flat.x, _generator.surface_height(flat.x, flat.y), flat.y)


func _place(id: String, p: Vector2, yaw: float, size: float, lean: float) -> Vector3:
	var at := _to_world(p)
	if not _parts.has(id):
		return at
	var facing := atan2(-IslandGenerator.TREE_DIR.x, -IslandGenerator.TREE_DIR.y)
	var tilt := Vector3(_rng.randf_range(-lean, lean), 0, _rng.randf_range(-lean, lean))
	var node := MeshInstance3D.new()
	node.mesh = _parts[id]
	node.basis = Basis.from_euler(tilt) * Basis(Vector3.UP, facing + yaw) * Basis.from_scale(Vector3.ONE * size)
	node.position = at - Vector3(0, 0.05, 0)
	add_child(node)
	var body := StaticBody3D.new()
	body.collision_layer = TerrainChunk.COLLISION_LAYERS
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = _shapes[id]
	body.add_child(shape)
	node.add_child(body)
	return at


func _place_rune(p: Vector2, yaw: float, size: float, inscription: String) -> void:
	var at := _place("runestone", p, yaw + PI, size, 0.06)
	var light := OmniLight3D.new()
	light.light_color = RUNE_COLOR
	light.omni_range = 7.5
	light.omni_attenuation = 1.4
	light.light_specular = 0.3
	light.light_volumetric_fog_energy = 0.6
	light.distance_fade_enabled = true
	light.distance_fade_begin = 55.0
	light.distance_fade_length = 20.0
	light.position = at + Vector3(0, 1.5, 0) - _ahead() * 1.1
	add_child(light)
	_lights.append(light)
	var reader := Runestone.new()
	reader.inscription = inscription
	reader.position = at + Vector3(0, 1.0, 0) - _ahead() * 0.4
	add_child(reader)
	runestones.append(reader)


func _ahead() -> Vector3:
	return Vector3(IslandGenerator.TREE_DIR.x, 0, IslandGenerator.TREE_DIR.y)
