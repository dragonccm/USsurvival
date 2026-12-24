class_name StateChase
extends CreatureState
## Áp sát mục tiêu; xin lượt đánh khi tới gần, hết lượt thì vây ngoài.

const PRESS := 2.6 ## m ngoài tầm đánh thì bắt đầu xin lượt
const FACING := 0.5 ## radian


func enter() -> void:
	c.view.locomotion()


func exit() -> void:
	c.motor.halt()


func think(step: float) -> void:
	if not c.senses.track(step):
		c.senses.forget()
		c.brain.go(c.rest_state() if c.is_ally() or time < 0.5 else &"investigate")
		return
	if c.global_position.distance_to(c.anchor()) > c.leash():
		c.senses.forget()
		c.brain.go(c.rest_state())
		return
	if c.motor.stuck > 3: # không có đường tới
		c.senses.forget()
		c.motor.stuck = 0
		c.brain.go(c.rest_state())
		return
	if c.def.style == "ranged":
		_think_ranged()
	else:
		_think_melee()


func _think_melee() -> void:
	var target := c.senses.target
	var distance := c.global_position.distance_to(target.global_position)
	if distance < c.def.attack_range + PRESS:
		# Còn đang hồi đòn mà có kẻ khác chờ thì lùi ra nhường.
		if (c.cooldown > 0.4 and c.manager.slots.has_waiter(target, c)) or not c.manager.slots.request(target, c):
			c.brain.go(&"reposition")
			return
	if distance > c.def.attack_range or not c.senses.sees_target:
		c.motor.go_to(c.senses.last_seen, c.def.run_speed, 0.6)
		return
	c.motor.halt()
	c.motor.face(target.global_position - c.global_position)
	if c.cooldown <= 0.0 and c.motor.facing_error(target.global_position) < FACING:
		c.brain.go(&"attack")


func _think_ranged() -> void:
	var target := c.senses.target
	var distance := c.global_position.distance_to(target.global_position)
	if distance < c.def.keep_distance and time > 0.3:
		c.brain.go(&"reposition")
	elif distance > c.def.attack_range:
		c.motor.go_to(c.senses.last_seen, c.def.run_speed, 0.6)
	elif not c.senses.sees_target:
		c.brain.go(&"reposition")
	else:
		c.motor.halt()
		c.motor.face(target.global_position - c.global_position)
		if c.cooldown <= 0.0 and c.motor.facing_error(target.global_position) < FACING:
			c.brain.go(&"attack")
