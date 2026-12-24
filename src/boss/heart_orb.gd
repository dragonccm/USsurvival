class_name HeartOrb
extends Node3D
## Trái tim Jötunn: bay khỏi đống băng vỡ, lượn một vòng rồi nhập vào người thắng cuộc.

signal arrived

const HOVER := 1.6 ## giây lơ lửng cho người chơi kịp nhìn
const HASTE := 5.0

var _fx: BossFx
var _to: Player
var _age := 0.0
var _speed := 1.0
var _light: VfxLight
var _model := MeshInstance3D.new()
var _spark := ParticleStyle.make(ParticleStyle.Tile.STAR, Color(0.55, 0.95, 1.0), Vector2(0.18, 0.04), Vector2(0.4, 0.9), {"gravity": 0.4, "drag": 2.0, "glow": 1.6})


func _init(fx: BossFx) -> void:
	_fx = fx
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_model.mesh = ScatterLibrary.load_parts("res://assets/models/item_giant_heart.glb")[0]
	_model.scale = Vector3.ONE * 2.2
	add_child(_model)
	visible = false


func _ready() -> void:
	set_process(false)


func fly(from: Vector3, to: Player) -> void:
	global_position = from
	_to = to
	_age = 0.0
	_speed = 1.0
	visible = true
	_light = _fx.vfx.lights.hold(from, Color(0.5, 0.9, 1.0), 5.0, 12.0, VfxLights.Priority.HEARTH)
	set_process(true)


func _process(delta: float) -> void:
	_age += delta
	_model.rotate_y(delta * 2.4)
	_model.scale = Vector3.ONE * (2.2 + 0.35 * exp(-fposmod(_age * 1.3, 1.0) * 6.0))
	if _age < HOVER:
		global_position.y += delta * 1.3 * (1.0 - _age / HOVER)
	else:
		_speed += HASTE * delta * 2.0
		global_position = global_position.move_toward(_to.aim_point(), _speed * delta)
	_light.position = global_position
	_fx.vfx.burst(_spark, 1, global_position, Vector3.ZERO, 1.0, 0.25)
	if global_position.distance_to(_to.aim_point()) < 0.4 or _age > 14.0:
		_fx.vfx.burst(_spark, 40, _to.aim_point(), Vector3.UP * 1.5, 4.5, 0.3)
		_fx.vfx.ground_circle(_to.global_position, 2.6, Color(0.5, 0.95, 1.0), 1.8)
		_light.release()
		visible = false
		set_process(false)
		arrived.emit()
