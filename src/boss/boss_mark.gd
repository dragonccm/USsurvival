class_name BossMark
extends MeshInstance3D
## Một dấu báo đòn trên mặt đất: đầy dần tới lúc trúng, loé rồi tan. Nằm trong kho của BossFx.

enum Kind { CIRCLE, ARC, STRIP }

const FADE := 0.28
const LIFT := 0.07

var _life := 0.0
var _age := 0.0
var _gone := 0.0


func _init(p_mesh: Mesh, material: ShaderMaterial) -> void:
	mesh = p_mesh
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func _ready() -> void:
	set_process(false)


func is_free() -> bool:
	return not visible


func circle(at: Vector3, radius: float, life: float) -> BossMark:
	return _start(at, 0.0, Vector3(radius, 1, radius), Vector4(Kind.CIRCLE, 0, 1, 0), life)


func arc(at: Vector3, yaw: float, radius: float, half_angle: float, life: float) -> BossMark:
	return _start(at, yaw, Vector3(radius, 1, radius), Vector4(Kind.ARC, half_angle, 1, 0), life)


## Vệt chạy từ at về phía trước theo yaw.
func strip(at: Vector3, yaw: float, half_width: float, length: float, life: float) -> BossMark:
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, yaw) * length * 0.5
	return _start(at + ahead, yaw, Vector3(half_width, 1, length * 0.5), Vector4(Kind.STRIP, 0, length * 0.5 / half_width, 0), life)


func place(at: Vector3, yaw: float) -> void:
	position = at + Vector3.UP * LIFT
	rotation.y = yaw


## Đòn bị cắt: tan ngay, không loé.
func cancel() -> void:
	if visible and _gone <= 0.0:
		_gone = 0.001


func _start(at: Vector3, yaw: float, size: Vector3, shape: Vector4, life: float) -> BossMark:
	basis = Basis(Vector3.UP, yaw) * Basis.from_scale(size)
	position = at + Vector3.UP * LIFT
	_life = life
	_age = 0.0
	_gone = 0.0
	set_instance_shader_parameter(&"shape", shape)
	set_instance_shader_parameter(&"progress", 0.01)
	set_instance_shader_parameter(&"fade", 0.0)
	visible = true
	set_process(true)
	return self


func _process(delta: float) -> void:
	_age += delta
	if _age >= _life or _gone > 0.0:
		_gone += delta
		set_instance_shader_parameter(&"fade", clampf(_gone / FADE, 0.0, 1.0))
		if _gone >= FADE:
			visible = false
			set_process(false)
		return
	set_instance_shader_parameter(&"progress", clampf(_age / _life, 0.01, 1.0))
