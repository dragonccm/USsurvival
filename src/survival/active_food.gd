class_name ActiveFood
extends RefCounted
## Một món đang nằm trong bụng.

const FADE_PART := 0.25 ## phần cuối thời hạn mà tác dụng nhạt dần

var def: FoodDef
var left: float


func _init(food: FoodDef, time_left: float) -> void:
	def = food
	left = time_left


func ratio() -> float:
	return clampf(left / def.duration, 0.0, 1.0)


## 1 khi còn no, về 0 thật êm lúc hết hạn để giới hạn máu không tụt một phát.
func strength() -> float:
	return smoothstep(0.0, FADE_PART, ratio())
