class_name AnimalPack
extends RefCounted
## Đầu óc chung của một bầy: ai dẫn, đang yên hay đang chạy, chạy hướng nào, đang săn ai. Không đụng tới node.

enum Mood { CALM, FLEE, HUNT }

const AHEAD: Array[float] = [9.0, 20.0, 32.0] ## m dò địa hình phía trước khi chọn hướng chạy
const TURNS: Array[float] = [0.0, 0.4, -0.4, 0.85, -0.85, 1.35, -1.35, 2.0, -2.0]
const CALM_AFTER := 2.0
const LONGEST_RUN := 14.0

var mood := Mood.CALM
var members: Array[Animal] = []
var home := Vector3.ZERO
var spot := Vector3.ZERO ## chỗ cả đàn đang ăn, dời dần quanh home
var reach := 24.0
var threat: Node3D ## kẻ làm cả đàn chạy
var heading := Vector3.FORWARD
var quarry: Node3D ## con mồi của bầy săn
var biter: Animal ## con đang tới lượt cắn, để người chơi không bị cả bầy đớp một lúc
var bite_wait := 0.0
var started := 0 ## số con lúc xuất hiện
var night_hunter := false
var wary := 0.0 ## giây sau khi bị doạ: chưa dám tò mò hay săn tiếp
var ground: GroundMap

var _safe := 0.0
var _running := 0.0
var _roam := 0.0


func leader() -> Animal:
	return members[0] if not members.is_empty() else null


func center() -> Vector3:
	var sum := Vector3.ZERO
	for animal in members:
		sum += animal.global_position
	return sum / maxf(members.size(), 1.0)


func remove(animal: Animal) -> void:
	members.erase(animal)
	if biter == animal:
		biter = null


## Một con phát hiện nguy hiểm là cả đàn chạy; mỗi con giật mình trễ một chút.
func bolt(from: Node3D) -> void:
	threat = from
	_safe = 0.0
	if mood == Mood.FLEE:
		return
	mood = Mood.FLEE
	quarry = null
	biter = null
	_running = 0.0
	var away := center() - from.global_position
	away.y = 0.0
	heading = away.normalized() if away.length() > 0.1 else Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	_choose_heading()


func calm_down() -> void:
	mood = Mood.CALM
	threat = null
	quarry = null
	biter = null
	wary = 25.0
	# Ăn tiếp ở chỗ mới, rồi thong thả quay về vùng cũ.
	spot = center()
	_roam = randf_range(10.0, 18.0)


func update(step: float) -> void:
	if members.is_empty():
		return
	wary = maxf(wary - step, 0.0)
	bite_wait -= step
	match mood:
		Mood.CALM:
			_wander(step)
		Mood.FLEE:
			_run(step)


func _wander(step: float) -> void:
	_roam -= step
	if _roam > 0.0:
		return
	_roam = randf_range(16.0, 30.0)
	for i in 6:
		var pick := home + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * reach * sqrt(randf())
		# Về dần từng chặng, không băng một mạch qua cả cánh đồng.
		pick = spot + (pick - spot).limit_length(16.0)
		if ground.is_standable(pick, 2.0, 1.6):
			spot = ground.at(pick)
			return


func _run(step: float) -> void:
	_running += step
	if not is_instance_valid(threat):
		calm_down()
		return
	var gap := center().distance_to(threat.global_position)
	var settle: float = leader().def.settle_range
	_safe = _safe + step if gap > settle else 0.0
	if _safe > CALM_AFTER or _running > LONGEST_RUN and gap > settle * 0.6:
		calm_down()
		return
	if _running > LONGEST_RUN:
		_running = LONGEST_RUN * 0.5
	_choose_heading()


## Hướng chạy: xa kẻ đe doạ, giữ đà đang chạy, tránh nước và vách, không bỏ quê quá xa.
func _choose_heading() -> void:
	var at := center()
	var away := at - threat.global_position
	away.y = 0.0
	away = away.normalized()
	var homeward := home - at
	homeward.y = 0.0
	var pull := clampf((homeward.length() - 45.0) / 40.0, 0.0, 1.0)
	homeward = homeward.normalized()
	var base := (heading + away * 0.8).normalized()
	if base == Vector3.ZERO:
		base = heading
	var best := -INF
	var chosen := heading
	for turn in TURNS:
		var way := base.rotated(Vector3.UP, turn)
		var score := way.dot(away) * 1.4 + way.dot(heading) * 0.6 + way.dot(homeward) * pull - _roughness(at, way)
		if score > best:
			best = score
			chosen = way
	heading = chosen


func _roughness(at: Vector3, way: Vector3) -> float:
	var cost := 0.0
	var last := ground.height(at.x, at.z)
	var travelled := 0.0
	for ahead in AHEAD:
		var p := at + way * ahead
		var h := ground.height(p.x, p.z)
		var weight := 1.0 - travelled / 45.0
		if h < 0.4:
			cost += 3.0 * weight
		cost += clampf(absf(h - last) / (ahead - travelled) - 0.35, 0.0, 1.5) * 2.0 * weight
		last = h
		travelled = ahead
	return cost
