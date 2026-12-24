class_name StateStagger
extends CreatureState
## Choáng: đứng hở hoàn toàn, sát thương chí mạng do người đánh tự nhân.


func _init(creature: Creature) -> void:
	super(creature)
	can_flinch = false


func enter() -> void:
	c.motor.halt()
	c.motor.turn_scale = 0.0
	c.manager.slots.release(c)
	# Kéo clip vừa khít thời gian choáng: đứng thẳng lại đúng lúc hết bị chí mạng.
	c.view.play(&"stagger", 0.06, c.def.stagger_time)


func tick(_delta: float) -> void:
	if c.vitals.staggered <= 0.0:
		c.cooldown = maxf(c.cooldown, 0.5)
		c.brain.go(&"chase" if c.senses.has_target() else c.rest_state())
