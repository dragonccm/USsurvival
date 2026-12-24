class_name IceBoulder
extends Node3D
## Tảng băng Hrímnir bứt từ đất rồi ném: nằm trong tay, bay vòng cung, vỡ khi chạm đất hoặc chạm người.

const GRAVITY := 11.0
const HIT := 1.25 ## bán kính tảng băng khi chạm thẳng vào người

var _hazards: BossHazards
var _mesh := MeshInstance3D.new()
var _velocity := Vector3.ZERO
var _to := Vector3.ZERO
var _move: JotunnMove
var _flying := false
var _spin := Vector3.RIGHT


func _init(hazards: BossHazards) -> void:
	_hazards = hazards
	_mesh.mesh = _rock()
	add_child(_mesh)
	visible = false


func _ready() -> void:
	set_physics_process(false)


static func _rock() -> Mesh:
	var mesh := (ScatterLibrary.load_parts("res://assets/models/frost_crystals.glb")[0] as ArrayMesh)
	return mesh


func is_flying() -> bool:
	return _flying


## Đang nằm trong tay.
func carry(at: Vector3) -> void:
	scale = Vector3.ONE
	global_position = at
	_mesh.position = Vector3(0, -0.6, 0)
	visible = true


func launch(to: Vector3, time: float, move: JotunnMove) -> void:
	_to = to
	_move = move
	var from := global_position
	_velocity = (to - from) / time + Vector3.UP * GRAVITY * time * 0.5
	_spin = (to - from).cross(Vector3.UP).normalized() * -1.0
	_flying = true
	set_physics_process(true)


func vanish() -> void:
	_flying = false
	visible = false
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	_velocity.y -= GRAVITY * delta
	global_position += _velocity * delta
	rotate(_spin, 5.5 * delta)
	_hazards.fx.vfx.burst(BossFx._mist, 1, global_position, Vector3.ZERO, 0.6, 0.4)
	_hazards.fx.vfx.burst(BossFx._chip, 1, global_position, Vector3.ZERO, 1.0, 0.6)
	var foe: Player = _hazards.source.target
	var touching := is_instance_valid(foe) and foe.is_alive() and not foe.is_invulnerable() and foe.aim_point().distance_to(global_position) < HIT
	if global_position.y <= _to.y + 0.3 or touching:
		_burst()


func _burst() -> void:
	var at := Vector3(global_position.x, _to.y, global_position.z)
	vanish()
	_hazards.fx.impact(at, 1.0)
	_hazards.fx.cluster(at, 1.25, 1.6)
	_hazards._shake(at, 0.7, 14.0)
	_hazards.strike(at, _move.radius, _move, at, 1.0, true)
