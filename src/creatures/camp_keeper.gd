class_name CampKeeper
extends RefCounted
## Gọi quái của trại ra khi người chơi tới gần, cất đi khi xa, và nhớ ai đã chết.

signal member_died(camp_id: int, index: int)

const WAKE := 105.0 ## ngoài tầm nhìn thấy quái nên không ai hiện ra trước mắt
const SLEEP := 125.0
const RESPAWN_DAYS := 2.0

var camps: Array[Dictionary] = []

var _creatures: Creatures
var _dead_until: Dictionary[Vector2i, float] = {} ## (trại, thành viên) -> ngày tính cả phần lẻ
var _alive: Dictionary[Vector2i, Creature] = {}


func _init(creatures: Creatures, plan: Array[Dictionary]) -> void:
	_creatures = creatures
	camps = plan


func update(focus: Vector3, today: float) -> void:
	for camp in camps:
		var distance := CampPlanner._flat_distance(camp.at, focus)
		if distance < WAKE:
			_wake(camp, focus, today)
		elif distance > SLEEP:
			_sleep(camp, focus)


## Con cuối cùng của mỗi (trại, thành viên) còn sống; để kiểm thử và gỡ lỗi.
func living() -> int:
	return _alive.size()


## Thay quân của một trại (lính gác rune). Gọi trước khi người chơi tới gần.
func muster(camp_id: int, members: Array[Dictionary]) -> void:
	camps[camp_id].members = members


## Chết hẳn, không bao giờ trở lại.
func bury(camp_id: int, index: int) -> void:
	_dead_until[Vector2i(camp_id, index)] = INF


## Cả trại sống lại ngay, trừ con đang đứng đó sẵn.
func rouse(camp_id: int) -> void:
	for i: int in camps[camp_id].members.size():
		_dead_until.erase(Vector2i(camp_id, i))


## Con đang đứng của trại; bỏ qua con đã chết hoặc còn ngủ.
func present(camp_id: int) -> Array[Creature]:
	var out: Array[Creature] = []
	for key in _alive:
		if key.x == camp_id:
			out.append(_alive[key])
	return out


func _wake(camp: Dictionary, focus: Vector3, today: float) -> void:
	for i: int in camp.members.size():
		var key := Vector2i(camp.id, i)
		if _alive.has(key) or today < _dead_until.get(key, -1.0):
			continue
		var member: Dictionary = camp.members[i]
		# Hồi sinh khi người chơi đang đứng ngay đó thì vô lý: chờ họ đi xa.
		if _dead_until.has(key) and member.at.distance_to(focus) < 60.0:
			continue
		if _creatures.is_full():
			return
		_dead_until.erase(key)
		var creature := _creatures.spawn_quiet(member.id, member.at)
		_alive[key] = creature
		creature.died.connect(_on_died.bind(key))


func _sleep(camp: Dictionary, focus: Vector3) -> void:
	for i: int in camp.members.size():
		var key := Vector2i(camp.id, i)
		var creature: Creature = _alive.get(key)
		if creature and creature.global_position.distance_to(focus) > SLEEP * 0.8 and not creature.senses.has_target():
			_alive.erase(key)
			_creatures.recycle(creature)


func _on_died(_creature: Creature, key: Vector2i) -> void:
	_alive.erase(key)
	_dead_until[key] = _creatures.today() + RESPAWN_DAYS
	member_died.emit(key.x, key.y)
