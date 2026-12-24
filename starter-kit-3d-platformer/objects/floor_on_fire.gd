extends Node3D

const DAMAGE_TICK_INTERVAL := 0.25
const DAMAGE_PER_TICK := 5 # 20 damage per second.

var _damage_area: Area3D
var _damage_tick_remaining := DAMAGE_TICK_INTERVAL


func _ready() -> void:
	_damage_area = Area3D.new()
	_damage_area.name = "DamageArea"
	_damage_area.position = Vector3(0.45, 1.5, 0.52)
	_damage_area.collision_layer = 0
	_damage_area.collision_mask = 3 # Player and enemy character physics layers.
	_damage_area.monitoring = true
	add_child(_damage_area)

	var collision := CollisionShape3D.new()
	collision.name = "DamageRadius"
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 5.0
	cylinder.height = 3.0
	collision.shape = cylinder
	_damage_area.add_child(collision)


func _physics_process(delta: float) -> void:
	_damage_tick_remaining -= delta
	if _damage_tick_remaining > 0.0:
		return
	_damage_tick_remaining += DAMAGE_TICK_INTERVAL
	_apply_damage_to_overlapping_bodies()


func _apply_damage_to_overlapping_bodies() -> void:
	if not is_instance_valid(_damage_area):
		return
	for body in _damage_area.get_overlapping_bodies():
		if not is_instance_valid(body) or not body.has_method("take_damage"):
			continue
		if body.is_in_group("player"):
			body.take_damage(DAMAGE_PER_TICK, self)
		elif body.is_in_group("enemy"):
			body.take_damage(DAMAGE_PER_TICK)
