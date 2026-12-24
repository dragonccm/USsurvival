class_name StateHurt
extends CreatureState
## Khựng ngắn khi trúng đòn đủ mạnh. CreatureVitals giữ thời gian miễn nên không khoá đòn được.

const MAX_TIME := 0.5

var _length := 0.0


func _init(creature: Creature) -> void:
	super(creature)
	can_flinch = false


func enter() -> void:
	c.motor.halt()
	_length = clampf(c.view.play(&"hurt", 0.05), 0.25, MAX_TIME)


func tick(_delta: float) -> void:
	if time >= _length:
		c.brain.go(&"chase" if c.senses.has_target() else (&"investigate" if c.senses.noise != Vector3.INF else c.rest_state()))
