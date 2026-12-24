class_name StateHome
extends CreatureState
## Bỏ cuộc và về nhà; chỉ để ý lại khi đã về gần, tránh bị kéo ra kéo vào ở mép dây.

const NOTICE_PART := 0.55


func enter() -> void:
	c.view.locomotion()
	c.senses.noise = Vector3.INF


func think(step: float) -> void:
	var gap := c.global_position.distance_to(c.home)
	var arrived := c.motor.go_to(c.home, c.def.run_speed * 0.7 if gap > 12.0 else c.def.walk_speed, 1.0)
	if arrived:
		c.vitals.heal(c.def.home_heal * step)
	if gap < c.def.leash_range * NOTICE_PART and _notice(step):
		return
	if arrived and c.vitals.health_ratio() >= 1.0:
		c.brain.go(&"patrol")
	elif c.motor.stuck > 5 and c.manager.is_unseen(c.global_position):
		c.motor.teleport(c.home)
