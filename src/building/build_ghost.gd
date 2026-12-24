class_name BuildGhost
extends MeshInstance3D
## Bóng mờ của mảnh sắp đặt; lướt êm tới chỗ mới thay vì nhảy.

const GLIDE := 26.0
const JUMP := 3.0 ## m, xa hơn thì nhảy thẳng tới
const GOOD := Color(0.30, 0.95, 0.52)
const WEAK := Color(1.0, 0.74, 0.18)
const BAD := Color(1.0, 0.16, 0.10)

var _material := ShaderMaterial.new()
var _goal: Transform3D


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material.shader = preload("res://shaders/build_ghost.gdshader")
	material_override = _material
	visible = false


func show_plan(plan: BuildPlan, shape: Mesh) -> void:
	if plan == null:
		visible = false
		return
	mesh = shape
	_goal = plan.place()
	if not visible or _goal.origin.distance_to(global_position) > JUMP:
		global_transform = _goal
	visible = true
	var strength := plan.support / float(Piece.FULL)
	var tint := BAD if not plan.is_ok() else WEAK.lerp(GOOD, smoothstep(0.2, 0.7, strength))
	_material.set_shader_parameter("tint", tint)


func _process(delta: float) -> void:
	if visible:
		global_transform = global_transform.interpolate_with(_goal, 1.0 - exp(-GLIDE * delta))
