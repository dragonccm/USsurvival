class_name StateFollow
extends CreatureState
## Đồng minh đi bên hông người triệu hồi và lao vào kẻ địch gần họ nhất.

const HURRY := 5.0
const IDLE_ROOM := 1.6 ## đã đứng yên thì chỉ đi tiếp khi lệch hơn mức này

var _side := 1.0


func enter() -> void:
	c.view.locomotion()
	c.senses.forget()
	c.senses.noise = Vector3.INF
	_side = 1.0 if c.get_instance_id() % 2 == 0 else -1.0


func think(_step: float) -> void:
	var lord := c.summoner
	var gap := c.global_position.distance_to(lord.global_position)
	if gap > c.def.teleport_distance or (c.motor.stuck > 2 and gap > 6.0):
		_rejoin(lord)
		return
	var foes := Combat.enemies_near(c.get_tree(), lord.aim_point(), c.def.guard_range, c.faction)
	for foe in foes:
		if not c.senses.ignores(foe):
			c.senses.set_target(foe)
			c.brain.go(&"chase")
			return
	# Bên hông, nhích về trước: không nằm giữa camera và người chơi.
	var spot := lord.global_position + lord.global_basis * Vector3(_side * c.def.follow_distance, 0.0, -0.4)
	var away := c.global_position.distance_to(spot)
	var lord_speed := Vector2(lord.velocity.x, lord.velocity.z).length()
	if away < 0.5 or (away < IDLE_ROOM and lord_speed < 0.2):
		c.motor.halt()
		c.motor.face(lord.global_basis * Vector3.FORWARD)
	else:
		var speed := c.def.run_speed if away > HURRY else clampf(lord_speed + (away - 0.5) * 1.5, c.def.walk_speed, c.def.run_speed)
		c.motor.go_to(spot, speed, 0.4)


func _rejoin(lord: Node3D) -> void:
	c.motor.teleport(lord.global_position + lord.global_basis * Vector3(_side * c.def.follow_distance, 0.3, 2.0))
	c.view.fade_in()
