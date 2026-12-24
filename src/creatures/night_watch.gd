class_name NightWatch
extends RefCounted
## Đêm xuống, draugr đội đất chui lên quanh người chơi. Có trần số lượng và không bao giờ mọc trong ánh bếp.

const DARK := 0.75
const FIRST_WAIT := 20.0
const WAIT := Vector2(28.0, 50.0)
const NEAR := 15.0
const FAR := 26.0
const HEARTH_LIGHT := 16.0
const CAP_BASE := 2
const CAP_MAX := 4

var risen: Array[Creature] = []
var paused := false ## đang đánh boss thì không ai chen vào

var _creatures: Creatures
var _wait := FIRST_WAIT


func _init(creatures: Creatures) -> void:
	_creatures = creatures


func update(focus: Node3D, state: WorldState, step: float) -> void:
	risen = risen.filter(func(c: Creature) -> bool: return is_instance_valid(c) and c.is_alive() and not c.is_ally())
	if state.night_amount() < DARK:
		_wait = FIRST_WAIT
		if state.night_amount() < 0.3:
			_send_back()
		return
	if paused:
		return
	_wait -= step
	if _wait > 0.0:
		return
	_wait = randf_range(WAIT.x, WAIT.y)
	if risen.size() >= cap(state.day) or _creatures.is_full() or in_hearth_light(focus.global_position):
		return
	if focus.has_method(&"is_alive") and not focus.is_alive():
		return
	var spot := find_spot(focus)
	if spot != Vector3.INF:
		risen.append(_creatures.spawn(&"draugr", spot))


static func cap(day: int) -> int:
	return mini(CAP_BASE + (day - 1) / 2, CAP_MAX)


## Chỗ trồi lên: đất khô, khá phẳng, ngoài ánh bếp. Vector3.INF nếu không tìm được.
func find_spot(focus: Node3D) -> Vector3:
	for i in 10:
		var out := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(NEAR, FAR)
		var spot := _creatures.ground.at(focus.global_position + out)
		if _creatures.ground.is_standable(spot, 1.2, 0.7) and not in_hearth_light(spot) \
				and _creatures.is_free(spot):
			return spot
	return Vector3.INF


func in_hearth_light(at: Vector3) -> bool:
	for hearth: Node3D in _creatures.get_tree().get_nodes_in_group(&"hearth"):
		if hearth.is_lit() and hearth.global_position.distance_to(at) < HEARTH_LIGHT:
			return true
	return false


## Trời sáng thì chìm lại xuống đất, trừ con đang đánh nhau.
func _send_back() -> void:
	for creature in risen:
		if not creature.senses.has_target():
			creature.dismiss()
