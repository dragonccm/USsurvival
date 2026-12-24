class_name StateVanish
extends CreatureState
## Linh hồn tan dần, xác sống chìm vào đất; xong thì trả về pool.

const SINK_TIME := 2.0
const FADE_TIME := 1.1


func _init(creature: Creature) -> void:
	super(creature)
	can_flinch = false


func enter() -> void:
	c.motor.halt()
	c.view.dig(true)


func exit() -> void:
	c.view.dig(false)


func tick(_delta: float) -> void:
	var part := time / (FADE_TIME if c.def.fades else SINK_TIME)
	if c.def.fades:
		c.view.set_fade(1.0 - part)
	else:
		c.view.set_sink(smoothstep(0.0, 1.0, part) * c.def.body_height * 1.1)
	if part >= 1.0:
		c.manager.recycle(c)
