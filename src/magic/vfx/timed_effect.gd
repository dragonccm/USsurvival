class_name TimedEffect
extends MeshInstance3D
## Hiệu ứng dạng lưới chạy một mạch 0 -> 1 rồi tự ẩn. Shader đọc tiến độ qua instance uniform.

var grow := Vector2.ONE ## cỡ đầu -> cỡ cuối, chạy nhanh rồi chậm lại
var shape := Vector3.ONE ## tỉ lệ riêng từng trục, nhân vào grow

var _progress: StringName
var _life := 0.0
var _age := 0.0


func _init(p_mesh: Mesh, material: ShaderMaterial, progress: StringName) -> void:
	mesh = p_mesh
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 2.0
	_progress = progress
	visible = false


## Godot bật lại _process khi node vào cây nên phải tắt ở đây chứ không phải trong _init.
func _ready() -> void:
	set_process(false)


static func ground_plane() -> PlaneMesh:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0
	return plane


func start(at: Vector3, life: float) -> void:
	position = at
	_life = life
	_age = 0.0
	visible = true
	set_process(true)
	_show()


func is_running() -> bool:
	return _age < _life


func time_left() -> float:
	return maxf(_life - _age, 0.0)


func _process(delta: float) -> void:
	_age += delta
	if _age >= _life:
		visible = false
		set_process(false)
		return
	_show()


func _show() -> void:
	var k := _age / _life
	set_instance_shader_parameter(_progress, maxf(k, 0.001))
	scale = shape * lerpf(grow.x, grow.y, 1.0 - pow(1.0 - k, 3.0))
