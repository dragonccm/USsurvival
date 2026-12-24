class_name ShatterFx
extends MultiMeshInstance3D
## Xác Hrímnir vỡ thành mảnh băng lăn trên đất rồi tan. Một lần vẽ cho mọi mảnh, tính bằng tay vì chỉ vài chục mảnh.

const LIFE := 7.0
const MELT := 2.0
const GRAVITY := 15.0

var _count := 0
var _at: Array[Vector3] = []
var _velocity: Array[Vector3] = []
var _turn: Array[Quaternion] = []
var _axis: Array[Vector3] = []
var _size: PackedFloat32Array
var _floor := 0.0
var _age := LIFE
var _middle := Vector3.ZERO


func _init(count: int) -> void:
	_count = count
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _shard_mesh()
	multimesh.instance_count = count
	extra_cull_margin = 40.0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false
	_size.resize(count)
	for i in count:
		multimesh.set_instance_transform(i, Transform3D())
		_at.append(Vector3.ZERO)
		_velocity.append(Vector3.ZERO)
		_turn.append(Quaternion.IDENTITY)
		_axis.append(Vector3.UP)


func _ready() -> void:
	set_process(false)


static func _shard_mesh() -> Mesh:
	var mesh := SphereMesh.new() # bát diện kéo dài: đủ dáng mảnh băng
	mesh.radius = 0.5
	mesh.height = 1.6
	mesh.radial_segments = 5
	mesh.rings = 1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.74, 0.92)
	mat.roughness = 0.15
	mat.emission_enabled = true
	mat.emission = Color(0.12, 0.45, 0.75)
	mat.emission_energy_multiplier = 0.7
	mesh.material = mat
	return mesh


## Chỗ xác vỡ lần gần nhất: trái tim bay lên từ đây.
func last_center() -> Vector3:
	return _middle


func blow(hips: Vector3, head: Vector3, floor_y: float) -> void:
	global_transform = Transform3D.IDENTITY
	_floor = floor_y
	_middle = hips.lerp(head, 0.4)
	_age = 0.0
	var side := (head - hips).cross(Vector3.UP).normalized()
	for i in _count:
		var along := randf_range(-0.7, 1.15)
		_at[i] = hips.lerp(head, along) + side * randf_range(-1.1, 1.1) + Vector3.UP * randf_range(0.0, 1.1)
		var out := _at[i] - hips.lerp(head, 0.4)
		_velocity[i] = Vector3(out.x, 0, out.z).normalized() * randf_range(1.0, 6.0) + Vector3.UP * randf_range(2.0, 9.0)
		_axis[i] = Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5).normalized()
		_turn[i] = Quaternion(_axis[i], randf() * TAU)
		_size[i] = randf_range(0.22, 0.85) * (1.0 if randf() < 0.7 else 1.5)
	visible = true
	set_process(true)
	_process(0.0)


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFE:
		visible = false
		set_process(false)
		return
	var melt := clampf((LIFE - _age) / MELT, 0.0, 1.0)
	for i in _count:
		var rest := _floor + _size[i] * 0.32
		_velocity[i].y -= GRAVITY * delta
		_at[i] += _velocity[i] * delta
		var spin := _velocity[i].length() * 1.4
		if _at[i].y < rest:
			_at[i].y = rest
			_velocity[i] = Vector3(_velocity[i].x * 0.55, absf(_velocity[i].y) * 0.28 if _velocity[i].y < -2.0 else 0.0, _velocity[i].z * 0.55)
		_turn[i] = Quaternion(_axis[i], spin * delta) * _turn[i]
		multimesh.set_instance_transform(i, Transform3D(Basis(_turn[i]).scaled(Vector3.ONE * _size[i] * melt), _at[i]))
