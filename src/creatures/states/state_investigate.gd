class_name StateInvestigate
extends CreatureState
## Đi tới chỗ có tiếng động hoặc chỗ mất dấu, ngó quanh rồi về.

const LOOK_TIME := 3.2

var _spot := Vector3.ZERO
var _look := 0.0


func enter() -> void:
	c.view.locomotion()
	_spot = c.senses.noise if c.senses.noise != Vector3.INF else c.senses.last_seen
	c.senses.noise = Vector3.INF
	_look = 0.0


func think(step: float) -> void:
	if c.senses.scan(step):
		c.manager.alert_allies(c, c.senses.target)
		c.brain.go(&"chase")
		return
	if c.senses.noise != Vector3.INF: # tiếng mới hơn thì đổi hướng
		_spot = c.senses.noise
		c.senses.noise = Vector3.INF
		_look = 0.0
	if _look <= 0.0 and not c.motor.go_to(_spot, c.def.walk_speed * 1.25, 1.2) and c.motor.stuck < 2 and time < 14.0 \
			and c.global_position.distance_to(c.home) < c.def.leash_range:
		return
	c.motor.halt()
	_look += step
	c.motor.face(c.motor.forward().rotated(Vector3.UP, 0.5 if _look < LOOK_TIME * 0.4 else -0.6))
	if _look > LOOK_TIME:
		c.brain.go(&"home")
