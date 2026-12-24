class_name StateDead
extends CreatureState
## Ngã xuống, rơi đồ, nằm lại một lúc rồi tan.

const LIE_TIME := 3.0
const DROP_TIME := 0.7

var _length := 0.0
var _dropped := false


func _init(creature: Creature) -> void:
	super(creature)
	can_flinch = false


func enter() -> void:
	c.motor.halt()
	c.motor.turn_scale = 0.0
	_dropped = false
	_length = c.view.play(&"death", 0.08)
	c.view.settle_on_slope()


func tick(_delta: float) -> void:
	if not _dropped and time >= DROP_TIME:
		_dropped = true
		c.manager.drop_loot(c)
	if time >= _length + (0.2 if c.def.fades else LIE_TIME):
		c.brain.go(&"vanish")
