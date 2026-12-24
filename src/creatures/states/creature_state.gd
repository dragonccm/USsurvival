class_name CreatureState
extends RefCounted
## Khung cho một trạng thái AI. think() chạy 6-7 lần mỗi giây, tick() mỗi tick vật lý.

var time := 0.0 ## giây đã ở trong trạng thái, theo nhịp của sinh vật
var can_flinch := true
var c: Creature


func _init(creature: Creature) -> void:
	c = creature


func enter() -> void:
	pass


func exit() -> void:
	pass


func think(_step: float) -> void:
	pass


func tick(_delta: float) -> void:
	pass


## Dùng chung cho các trạng thái rảnh: phát hiện địch thì đuổi, nghe động thì đi xem.
func _notice(step: float) -> bool:
	if c.senses.scan(step):
		c.manager.alert_allies(c, c.senses.target)
		c.brain.go(&"chase")
		return true
	if c.senses.noise != Vector3.INF:
		c.brain.go(&"investigate")
		return true
	return false
