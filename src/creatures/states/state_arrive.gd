class_name StateArrive
extends CreatureState
## Vừa sinh ra: đội mồ đứng dậy hoặc hú gọi, rồi mới hành động để người chơi kịp thấy.

const ALLY_LIMIT := 1.5 ## đồng minh hú ngắn thôi rồi vào trận
const DIG_PART := 0.55 ## phần đầu clip còn đang bới đất

var _length := 0.0


func _init(creature: Creature) -> void:
	super(creature)
	can_flinch = false


func enter() -> void:
	c.motor.halt()
	_length = c.view.play(c.def.spawn_clip, 0.0) if c.announced else 0.0
	if c.is_ally():
		_length = minf(_length, ALLY_LIMIT)
	if _length <= 0.0:
		c.view.locomotion()


func exit() -> void:
	c.view.dig(false)


func tick(_delta: float) -> void:
	c.view.dig(time < _length * DIG_PART)
	if time >= _length:
		c.brain.go(&"follow" if c.is_ally() else (&"chase" if c.senses.has_target() else &"patrol"))
