class_name CreatureHealthBar
extends MeshInstance3D
## Thanh máu nhỏ trên đầu, chỉ hiện khi vừa bị thương hoặc đang bị nhắm.

const HOLD := 5.0
const FADE_RATE := 6.0
const LAG_RATE := 0.45
const BLOOD := Color(0.56, 0.13, 0.1) ## cùng màu thanh máu trong HUD
const RANGE := 32.0

static var _quad: QuadMesh

var _left := 0.0
var _opacity := 0.0
var _lag := 1.0


func _init() -> void:
	if _quad == null:
		_quad = _build_quad()
	mesh = _quad
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = RANGE
	reset()


func reset() -> void:
	_left = 0.0
	_opacity = 0.0
	_lag = 1.0
	hide()


func wake(seconds := HOLD) -> void:
	_left = maxf(_left, seconds)


func tick(vitals: CreatureVitals, alive: bool, delta: float) -> void:
	_left -= delta
	var wanted := 1.0 if _left > 0.0 and alive else 0.0
	if wanted == 0.0 and _opacity <= 0.0:
		return
	_opacity = move_toward(_opacity, wanted, FADE_RATE * delta)
	visible = _opacity > 0.0
	var health := vitals.health_ratio()
	_lag = maxf(move_toward(_lag, health, LAG_RATE * delta), health)
	set_instance_shader_parameter(&"health", health)
	set_instance_shader_parameter(&"lag", _lag)
	set_instance_shader_parameter(&"stagger", 1.0 if vitals.staggered > 0.0 else vitals.stagger / vitals.def.stagger_limit * 0.98)
	set_instance_shader_parameter(&"opacity", _opacity)


static func _build_quad() -> QuadMesh:
	var material := ShaderMaterial.new()
	material.shader = preload("res://src/creatures/health_bar.gdshader")
	material.set_shader_parameter("iron", NorseStyle.IRON)
	material.set_shader_parameter("gold", NorseStyle.GOLD)
	material.set_shader_parameter("gold_dark", NorseStyle.GOLD_DARK)
	material.set_shader_parameter("bone", NorseStyle.BONE)
	material.set_shader_parameter("blood", BLOOD)
	material.render_priority = 5
	var quad := QuadMesh.new()
	quad.size = Vector2(0.92, 0.22)
	quad.material = material
	return quad
