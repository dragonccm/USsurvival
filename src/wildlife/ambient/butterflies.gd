class_name Butterflies
extends MultiMeshInstance3D
## Bướm ban ngày quanh người chơi. Con nào bị bỏ lại phía sau thì được đặt lại phía trước, ngoài tầm hiện.

const COUNT := 26
const FAR := 22.0
const STEP := 0.3
const TINTS: Array[Color] = [Color(0.18, 0.62, 1.0), Color(1.0, 0.55, 0.12), Color(1.0, 0.88, 0.28), Color(0.95, 0.95, 1.0), Color(0.78, 0.42, 1.0)]

var _ground: GroundMap
var _spots: PackedVector3Array = []
var _wait := 0.0
var _presence := 0.0
var _material := ShaderMaterial.new()


func build(ground: GroundMap) -> void:
	_ground = ground
	_material.shader = preload("res://src/wildlife/ambient/butterfly.gdshader")
	material_override = _material
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.use_colors = true
	multimesh.mesh = BirdMesh.butterfly(0.085)
	multimesh.instance_count = COUNT
	for i in COUNT:
		_spots.append(Vector3(0, -500, 0))
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, _spots[i]))
		multimesh.set_instance_color(i, TINTS[i % TINTS.size()])
		multimesh.set_instance_custom_data(i, Color(randf(), randf(), randf(), 0))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	custom_aabb = AABB(Vector3(-1000, -50, -1000), Vector3(2000, 300, 2000))


func advance(delta: float, focus: Vector3, amount: float) -> void:
	_presence = move_toward(_presence, amount, delta * 0.4)
	visible = _presence > 0.02
	if not visible:
		return
	_material.set_shader_parameter("presence", _presence)
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = STEP
	for i in COUNT:
		if Vector2(_spots[i].x - focus.x, _spots[i].z - focus.z).length() < FAR:
			continue
		# Lần đầu thì rải khắp, sau đó chỉ đặt ở vành ngoài.
		var gap := randf_range(3.0, 19.0) if _spots[i].y < -400.0 else randf_range(17.0, FAR - 1.0)
		var p := focus + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * gap
		var h := _ground.height(p.x, p.z)
		if h < 1.0:
			continue
		_spots[i] = Vector3(p.x, h + randf_range(0.7, 1.7), p.z)
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, _spots[i]))
