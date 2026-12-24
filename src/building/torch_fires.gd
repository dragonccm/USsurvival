class_name TorchFires
extends Node3D
## Lửa của mọi ngọn đuốc: một MultiMesh, và vài ngọn đèn mượn từ kho cho những đuốc gần camera nhất.

const FLAME_AT := Vector3(0, 1.58, 0)
const WARM := Color(1.0, 0.60, 0.28)
const LIGHTS := 3 ## kho chỉ có 8 đèn, còn phải chừa cho bếp và phép
const LIGHT_RANGE := 45.0
const ENERGY := 3.2
const REACH := 9.0
const FADE := 2.5 ## mỗi giây
const RECHECK := 0.4
const TONGUES := 2

var _vfx: Vfx
var _state: WorldState
var _torches: Array[Piece] = []
var _view := MultiMeshInstance3D.new()
var _flame: ShaderMaterial
var _lit: Dictionary[Piece, VfxLight] = {}
var _chosen: Array[Piece] = []
var _wait := 0.0
var _spark_wait := 0.0
var _spark := ParticleStyle.make(ParticleStyle.Tile.EMBER, Color(1.0, 0.5, 0.14), Vector2(0.040, 0.008), Vector2(0.6, 1.4),
		{"last": Color(0.9, 0.08, 0.04), "gravity": 0.4, "drag": 1.2, "wind": 0.7, "glow": 1.3})


func _init(vfx: Vfx, state: WorldState) -> void:
	_vfx = vfx
	_state = state
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Bản riêng: bếp chỉnh độ cháy trên vật liệu của nó.
	_flame = vfx.material(&"flame").duplicate()
	_flame.set_shader_parameter("heat", 1.0)
	_flame.set_shader_parameter("shelter", 0.45)
	var card := QuadMesh.new()
	card.center_offset = Vector3(0, 0.5, 0)
	card.material = _flame
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = card
	_view.multimesh = mm
	_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_view)


func _exit_tree() -> void:
	for light: VfxLight in _lit.values():
		light.release()
	_lit.clear()


func add(piece: Piece) -> void:
	_torches.append(piece)
	_rebuild()


func remove(piece: Piece) -> void:
	_torches.erase(piece)
	_rebuild()


func lights_held() -> int:
	return _lit.size()


func _rebuild() -> void:
	var mm := _view.multimesh
	mm.instance_count = _torches.size() * TONGUES
	var bounds := AABB()
	for i in _torches.size():
		var at := _torches[i].at * FLAME_AT
		for k in TONGUES:
			mm.set_instance_transform(i * TONGUES + k, Transform3D(Basis(), at + Vector3(0.05 * k, -0.03 * k, 0.04 * k)))
			mm.set_instance_custom_data(i * TONGUES + k, Color(i * 0.37 + k * 0.51 + 0.2, 0.46 - 0.12 * k, 0.66 - 0.2 * k, 0))
		bounds = AABB(at, Vector3.ZERO) if i == 0 else bounds.expand(at)
	_view.custom_aabb = bounds.grow(1.0)
	_view.visible = not _torches.is_empty()
	_chosen = _chosen.filter(func(piece: Piece) -> bool: return _torches.has(piece))
	_wait = 0.0


func _process(delta: float) -> void:
	if _torches.is_empty() and _lit.is_empty():
		return
	_flame.set_shader_parameter("clock", _vfx.clock)
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = RECHECK
		_choose(camera.global_position)
	_spark_wait -= delta
	if _spark_wait <= 0.0 and not _chosen.is_empty():
		_spark_wait = randf_range(0.15, 0.5)
		_vfx.burst(_spark, 1, _chosen.pick_random().at * FLAME_AT + Vector3.UP * 0.15, Vector3.UP * 0.7, 0.35, 0.08)
	_burn(delta)


func _choose(eye: Vector3) -> void:
	var near := _torches.filter(func(piece: Piece) -> bool: return piece.at.origin.distance_to(eye) < LIGHT_RANGE)
	near.sort_custom(func(a: Piece, b: Piece) -> bool:
		return a.at.origin.distance_squared_to(eye) < b.at.origin.distance_squared_to(eye))
	_chosen.assign(near.slice(0, LIGHTS))


## Đèn đổi chủ bằng cách mờ dần, không nhảy bật.
func _burn(delta: float) -> void:
	for piece in _chosen:
		if not _lit.has(piece) and _lit.size() < LIGHTS:
			_lit[piece] = _vfx.lights.hold(piece.at * FLAME_AT, WARM, 0.0, REACH, VfxLights.Priority.TRAIL)
	var strength := ENERGY * lerpf(0.4, 1.0, _state.night_amount())
	for piece: Piece in _lit.keys():
		var light := _lit[piece]
		var wanted := strength if _chosen.has(piece) else 0.0
		var flicker := 1.0 + 0.14 * sin(_vfx.clock * 11.0 + piece.at.origin.x * 3.0) + 0.08 * sin(_vfx.clock * 27.0 + piece.at.origin.z * 5.0)
		light.energy = move_toward(light.energy, wanted * flicker, FADE * strength * delta * 2.0)
		if wanted == 0.0 and light.energy <= 0.01:
			light.release()
			_lit.erase(piece)
