class_name HandFlame
extends Node3D
## Lửa trên đầu ngọn đuốc cầm tay: lưỡi lửa, tàn bay và đèn mượn từ kho. Xuống nước thì tắt, lên bờ tự bén lại.

const HEAD := Vector3(0, 0.56, 0)
const WARM := Color(1.0, 0.62, 0.30)
const ENERGY := 4.2
const REACH := 13.0
const TONGUES: Array[Vector3] = [Vector3(0, 0, 0), Vector3(0.03, -0.02, 0.02), Vector3(-0.03, -0.02, -0.02)]

var burning := false:
	set(value):
		burning = value
		visible = value
		if not value:
			_drop_light()

var _vfx: Vfx
var _flame: ShaderMaterial
var _view := MultiMeshInstance3D.new()
var _light: VfxLight
var _heat := 0.0
var _wait := 0.0
var _spark := ParticleStyle.make(ParticleStyle.Tile.EMBER, Color(1.0, 0.5, 0.14), Vector2(0.036, 0.008), Vector2(0.5, 1.2),
		{"last": Color(0.9, 0.08, 0.04), "gravity": 0.6, "drag": 1.4, "wind": 0.7, "glow": 1.3})


func _ready() -> void:
	_vfx = Vfx.of(self)
	_flame = _vfx.material(&"flame").duplicate()
	_flame.set_shader_parameter("shelter", 0.3)
	var card := QuadMesh.new()
	card.center_offset = Vector3(0, 0.5, 0)
	card.material = _flame
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = card
	mm.instance_count = TONGUES.size()
	for i in TONGUES.size():
		mm.set_instance_transform(i, Transform3D(Basis(), TONGUES[i]))
		mm.set_instance_custom_data(i, Color(i * 0.41 + 0.2, 0.34 - 0.07 * i, 0.52 - 0.12 * i, 0))
	_view.multimesh = mm
	_view.top_level = true
	_view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_view.custom_aabb = AABB(Vector3(-1, -0.5, -1), Vector3(2, 2, 2))
	add_child(_view)


func _exit_tree() -> void:
	_drop_light()


func is_lit() -> bool:
	return burning and _heat > 0.4


func _process(delta: float) -> void:
	if not burning:
		return
	var at := global_transform * HEAD
	var player := _bearer()
	var doused: bool = player != null and (player.mode == Player.Mode.SWIM or player.water_level_at(at) > at.y)
	_heat = move_toward(_heat, 0.0 if doused else 1.0, delta * (4.0 if doused else 1.6))
	_view.global_transform = Transform3D(Basis(), at) # lửa luôn bốc thẳng lên dù cán nghiêng
	_view.visible = is_visible_in_tree() and _heat > 0.02
	_flame.set_shader_parameter("clock", _vfx.clock)
	_flame.set_shader_parameter("heat", _heat)
	if _light == null:
		_light = _vfx.lights.hold(at, WARM, 0.0, REACH, VfxLights.Priority.HEARTH)
	_light.position = at + Vector3.UP * 0.25
	_light.energy = ENERGY * _heat * (1.0 + 0.10 * sin(_vfx.clock * 11.0) + 0.07 * sin(_vfx.clock * 27.0))
	_wait -= delta
	if _wait <= 0.0 and _heat > 0.5:
		_wait = randf_range(0.08, 0.25)
		_vfx.burst(_spark, 1, at + Vector3.UP * 0.2, Vector3.UP * 0.9, 0.4, 0.05)


func _bearer() -> Player:
	var node := get_parent()
	while node and not node is Player:
		node = node.get_parent()
	return node as Player


func _drop_light() -> void:
	if _light:
		_light.release()
		_light = null
