class_name StatePatrol
extends CreatureState
## Lang thang chậm quanh nhà, thỉnh thoảng đứng lại nhìn.

var _goal := Vector3.ZERO
var _rest := 0.0


func enter() -> void:
	c.motor.halt()
	c.view.locomotion()
	_rest = randf_range(0.5, 3.5)


func think(step: float) -> void:
	if _notice(step):
		return
	if _rest > 0.0:
		_rest -= step
		if _rest <= 0.0:
			_pick()
	elif c.motor.go_to(_goal, c.def.walk_speed) or c.motor.stuck > 1:
		c.motor.halt()
		c.motor.stuck = 0
		_rest = randf_range(2.0, 6.0)


func _pick() -> void:
	_goal = c.home + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * c.def.patrol_radius * sqrt(randf())
	c.motor.go_to(_goal, c.def.walk_speed)
