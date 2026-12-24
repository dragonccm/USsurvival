class_name PackHunt
extends RefCounted
## Quyết định săn mồi của các bầy sói: chọn ai, đuổi bao lâu, khi nào bỏ cuộc.

const DARK := 0.6
const LOSE := 46.0 ## m: cách xa hơn thì thôi
const CHASE_TIME := 16.0 ## giây rượt một con thú
const TIRE_AFTER := 3.5 ## con mồi đuối sức sau chừng này
const HERD_RANGE := 42.0
const GRUDGE := 12.0 ## giây còn đuổi vào tận ánh bếp sau khi bị đánh

var _w: Wildlife
var _since: Dictionary[AnimalPack, float] = {}
var _grudge: Dictionary[AnimalPack, float] = {}


func _init(wildlife: Wildlife) -> void:
	_w = wildlife


func set_quarry(pack: AnimalPack, prey: Node3D, provoked := false) -> void:
	if provoked:
		_grudge[pack] = GRUDGE
	if pack.quarry == prey:
		return
	pack.mood = AnimalPack.Mood.HUNT
	pack.quarry = prey
	pack.biter = null
	pack.bite_wait = randf_range(0.8, 1.6) # vây trước đã
	_since[pack] = 0.0


func is_hunting_hour(pack: AnimalPack) -> bool:
	return pack.night_hunter and _w.night() > DARK


func forget(pack: AnimalPack) -> void:
	_since.erase(pack)
	_grudge.erase(pack)


func update(pack: AnimalPack, night: float, step: float) -> void:
	_grudge[pack] = _grudge.get(pack, 0.0) - step
	if pack.mood == AnimalPack.Mood.HUNT:
		_follow(pack, night, step)
	elif pack.mood == AnimalPack.Mood.CALM and pack.wary <= 0.0 and is_hunting_hour(pack):
		_search(pack)


func _follow(pack: AnimalPack, night: float, step: float) -> void:
	var prey := pack.quarry
	_since[pack] += step
	if not is_instance_valid(prey) or not prey.is_alive():
		var ate := is_instance_valid(prey) and prey is Animal
		pack.calm_down()
		if ate:
			for wolf in pack.members:
				(wolf.mind as WolfMind).feast_at(prey.global_position)
		return
	var gap := pack.center().distance_to(prey.global_position)
	if prey is Animal:
		if _since[pack] > TIRE_AFTER:
			(prey as Animal).mind.tire()
		if _since[pack] > CHASE_TIME or gap > LOSE:
			pack.calm_down()
		return
	var angry: bool = _grudge[pack] > 0.0
	if gap > LOSE or (not angry and (night < DARK * 0.5 or _is_safe(prey))):
		pack.calm_down()


func _search(pack: AnimalPack) -> void:
	var at := pack.center()
	var sight: float = pack.leader().def.sight_range
	for node in _w.fighters():
		if node.faction == Combat.PLAYERS and at.distance_to(node.global_position) < sight and not _is_safe(node):
			set_quarry(pack, node)
			return
	var best: Animal
	var best_gap := HERD_RANGE
	for other in _w.active():
		if other.def.temper == "herd" and other.is_alive():
			var gap := at.distance_to(other.global_position)
			if gap < best_gap:
				best = other
				best_gap = gap
	if best:
		set_quarry(pack, best)
		best.pack.bolt(pack.leader())


## Lửa trại làm sói ngại, trừ khi vừa bị đánh.
func _is_safe(node: Node3D) -> bool:
	return Sanctuary.covers(_w.get_tree(), node.global_position)
