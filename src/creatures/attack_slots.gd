class_name AttackSlots
extends RefCounted
## Lượt đánh: mỗi mục tiêu chỉ bị tối đa LIMIT kẻ cận chiến áp vào cùng lúc, số còn lại phải vây ngoài.

const LIMIT := 2

const WAIT_FRAMES := 180 ## kẻ xin hụt trong chừng này tick vật lý vẫn tính là đang chờ

var _holders: Dictionary[int, Array] = {} ## id mục tiêu -> Array[int] id kẻ giữ lượt
var _refused: Dictionary[int, Dictionary] = {} ## id mục tiêu -> {id kẻ xin hụt: tick}


func request(target: Node3D, who: Node3D) -> bool:
	var id := who.get_instance_id()
	var list: Array = _holders.get_or_add(target.get_instance_id(), [])
	if list.has(id):
		return true
	if list.size() >= LIMIT:
		_refused.get_or_add(target.get_instance_id(), {})[id] = Engine.get_physics_frames()
		return false
	release(who)
	_refused.get(target.get_instance_id(), {}).erase(id)
	list.append(id)
	return true


## Có ai khác đang chờ lượt không: kẻ vừa đánh xong nên nhường.
func has_waiter(target: Node3D, who: Node3D) -> bool:
	var waiting: Dictionary = _refused.get(target.get_instance_id(), {})
	for id: int in waiting:
		if id != who.get_instance_id() and is_instance_id_valid(id) and Engine.get_physics_frames() - waiting[id] < WAIT_FRAMES:
			return true
	return false


func release(who: Node3D) -> void:
	var id := who.get_instance_id()
	for waiting: Dictionary in _refused.values():
		waiting.erase(id)
	give_back(who)


## Trả lượt nhưng vẫn giữ chỗ trong hàng chờ.
func give_back(who: Node3D) -> void:
	var id := who.get_instance_id()
	for key: int in _holders.keys():
		_holders[key].erase(id)
		if _holders[key].is_empty() and not is_instance_id_valid(key):
			_holders.erase(key)
			_refused.erase(key)


func count(target: Node3D) -> int:
	return _holders.get(target.get_instance_id(), []).size()
