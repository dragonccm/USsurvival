class_name StateReposition
extends CreatureState
## Cận chiến: vây ở vòng ngoài chờ lượt. Cung thủ: tìm chỗ vừa xa vừa nhìn thấy mục tiêu.

const RING := 2.2 ## m ngoài tầm đánh
const MELEE_TIME := 2.4
const RANGED_TIME := 2.6

var _goal := Vector3.ZERO
var _arrived := false


func enter() -> void:
	c.view.locomotion()
	c.motor.halt()
	_arrived = false
	c.manager.slots.give_back(c)
	if not c.senses.has_target():
		return
	_goal = _find_shot() if c.def.style == "ranged" else _ring_point()
	c.motor.go_to(_goal, c.def.run_speed)


func think(step: float) -> void:
	if not c.senses.track(step):
		c.brain.go(&"chase")
		return
	var ranged := c.def.style == "ranged"
	if not _arrived:
		var gap := c.global_position.distance_to(c.senses.target.global_position)
		_arrived = c.motor.go_to(_goal, c.def.run_speed if ranged or gap > c.def.attack_range + RING * 2.0 else c.def.walk_speed, 0.6)
	if _arrived:
		c.motor.face(c.senses.target.global_position - c.global_position)
	if ranged:
		if (_arrived and time > 0.4) or time > RANGED_TIME or c.motor.stuck > 0:
			c.brain.go(&"attack" if c.senses.sees_target else &"chase")
	elif time > MELEE_TIME or (time > 0.5 and c.manager.slots.count(c.senses.target) < AttackSlots.LIMIT):
		c.brain.go(&"chase")


## Điểm trên vòng quanh mục tiêu, lệch dần để cả nhóm toả ra thay vì xếp hàng.
func _ring_point() -> Vector3:
	var center := c.senses.target.global_position
	var out := c.global_position - center
	out.y = 0.0
	var side := 1.0 if c.get_instance_id() % 2 == 0 else -1.0
	var turned := out.normalized().rotated(Vector3.UP, side * randf_range(0.35, 0.9))
	return center + turned * (c.def.attack_range + RING)


## Thử vài điểm quanh mục tiêu ở tầm bắn đẹp, chấm điểm theo tầm nhìn, quãng đi và khoảng cách.
func _find_shot() -> Vector3:
	var center := c.senses.target.global_position
	var out := c.global_position - center
	out.y = 0.0
	out = out.normalized() if out.length() > 0.1 else c.motor.forward()
	var radius := clampf(c.global_position.distance_to(center), c.def.keep_distance * 1.5, c.def.attack_range * 0.75)
	var best := c.global_position
	var best_score := -INF
	for i in 7:
		var turn := (i - 3) * 0.42 + randf_range(-0.12, 0.12)
		var spot := c.motor.ground.at(center + out.rotated(Vector3.UP, turn) * radius)
		if spot.y < 0.2:
			continue
		var score := -c.global_position.distance_to(spot) * 0.15 + randf() * 0.4
		var eye := spot + Vector3.UP * c.def.body_height * 0.88
		if Combat.clear_line(c, eye, c.senses.target.aim_point()):
			score += 4.0
		if score > best_score:
			best_score = score
			best = spot
	return best
