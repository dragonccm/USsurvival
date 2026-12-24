class_name BossFighter
extends RefCounted
## Máy tự đánh Hrímnir như một người chơi vừa phải: áp sát lúc gã thở, né lúc dấu đỏ sắp đầy, ném lửa khi ở xa.
## Dùng để chỉnh độ khó: đo thời gian trận và số lần trúng đòn.

const DODGE_LEAD := 0.22 ## giây trước khi trúng thì lộn
const CLOSE := 2.7
const LIMIT := 420.0
const STEP := 1.0 / 60.0

var _main: Node
var _skill := 0.6 ## xác suất phản ứng đúng với mỗi đòn
var _time := 0.0
var _hurt := 0
var _lost := 0.0
var _blocked := 0
var _dealt := 0
var _kneels := 0
var _kneeling := false
var _done := ""
var _judged: Array = []
var _will_react := true
var _phase_at: Array[float] = []
var _wait := 0.0
var _strafe := 1.0
var _by: Dictionary[String, int] = {} ## giai đoạn/đòn -> số lần trúng, để biết cái gì gây đau
var _ward_in := 0.0


func _init(main: Node, skill: float) -> void:
	_main = main
	_skill = skill


func fight() -> void:
	Events.combat_hit.connect(_on_hit)
	Events.boss_ended.connect(_on_end)
	var tree := _main.get_tree()
	var boss: Jotunn = _main.arena.boss
	while _done == "" and _time < LIMIT:
		await tree.physics_frame
		if not boss.is_fighting():
			continue
		_time += STEP
		if boss.phase > _phase_at.size() + 1:
			_phase_at.append(_time)
		if boss.is_staggered() != _kneeling:
			_kneeling = not _kneeling
			_kneels += int(_kneeling)
	Events.combat_hit.disconnect(_on_hit)
	Events.boss_ended.disconnect(_on_end)


func report() -> String:
	return "%s time=%.0fs phases=%s hurt=%d lost=%.0f blocked=%d landed=%d kneels=%d boss_hp=%.0f%% by=%s" % [_done if _done else "timeout", _time,
		_phase_at.map(func(t: float) -> int: return int(t)), _hurt, _lost, _blocked, _dealt, _kneels, _main.arena.boss.health_ratio() * 100.0, _by]


func intent() -> PlayerIntent:
	var i := PlayerIntent.new()
	var me: Player = _main.player
	var boss: Jotunn = _main.arena.boss
	var to := boss.global_position - me.global_position
	to.y = 0.0
	i.look_yaw = atan2(-to.x, -to.z)
	i.look_pitch = deg_to_rad(4)
	if not boss.is_fighting():
		i.move = Vector2(0, 1) if to.length() < 6.0 else Vector2.ZERO
		return i
	_wait -= STEP
	var move := boss.moves.current
	var due := boss.moves.time_to_hit()
	if move and _judged != [move, boss.moves._time < 0.05]:
		if _judged.is_empty() or _judged[0] != move:
			_will_react = randf() < _skill
			_strafe = 1.0 if randf() < 0.5 else -1.0
		_judged = [move, false]
	elif move == null:
		_judged = []
	if boss.is_staggered():
		_approach(i, to.length())
		i.attack = Engine.get_physics_frames() % 6 == 0
		return i
	if _dodge_ring(i, me):
		return i
	if move and move.id == &"beam" and boss.moves._hit and _will_react:
		i.move = Vector2(_strafe, -0.5) # chạy vòng vào gần: tia quét chậm hơn bước chân
		i.sprint = true
		return i
	if move and due < INF and _will_react and _in_danger(move, boss, me, to.length()):
		if move.can_parry and due < 0.6:
			i.block = due < 0.16
			return i
		if due < DODGE_LEAD:
			i.dodge = true
			i.move = Vector2(_strafe, 0.3)
		elif due < 0.9:
			i.move = Vector2(_strafe, 0.4)
		return i
	if _wait <= 0.0 and me.state.ward <= 0.0 and boss.phase > 1 and me.state.aether > 20.0 and randf() < _skill * 0.05:
		i.cast_slot = 2
		_wait = 0.9
		return i
	var pest := _nearest_minion(me)
	if pest:
		var at := pest.global_position - me.global_position
		i.look_yaw = atan2(-at.x, -at.z)
		i.attack = at.length() < 2.4 and Engine.get_physics_frames() % 9 == 0
		i.move = Vector2(0, -1) if at.length() > 1.8 else Vector2.ZERO
		return i
	if to.length() > 6.0 or boss.moves.is_transition():
		if _wait <= 0.0 and me.state.aether > 18.0:
			i.cast_slot = 1
			_wait = 0.6
		_approach(i, to.length())
		return i
	_approach(i, to.length())
	i.attack = to.length() < 3.4 and me.state.stamina > 22.0 and Engine.get_physics_frames() % 9 == 0
	if me.state.stamina < 20.0:
		i.move = Vector2(_strafe * 0.6, 0.8)
	return i


## Draugr đang bám sát thì chém nó trước.
func _nearest_minion(me: Player) -> Node3D:
	var best: Node3D
	for foe in _main.arena._minions:
		if is_instance_valid(foe) and foe.is_alive() and foe.global_position.distance_to(me.global_position) < 5.0:
			if best == null or foe.global_position.distance_squared_to(me.global_position) < best.global_position.distance_squared_to(me.global_position):
				best = foe
	return best


func _approach(i: PlayerIntent, distance: float) -> void:
	if distance > CLOSE:
		i.move = Vector2(0, -1)
		i.sprint = distance > 9.0


func _in_danger(move: JotunnMove, boss: Jotunn, me: Player, distance: float) -> bool:
	match move.id:
		&"slam", &"spikes": return absf(boss.forward().signed_angle_to(me.global_position - boss.global_position, Vector3.UP)) < 0.9
		&"sweep": return distance < move.radius + 0.6
		&"beam": return true
		&"stomp": return distance < 3.4
	return false


func _dodge_ring(i: PlayerIntent, me: Player) -> bool:
	for w: Dictionary in _main.arena.hazards._waves:
		var gap := me.global_position.distance_to(w.at) - float(w.radius)
		if float(w.radius) + gap > 3.6 and gap > 0.4 and gap < 2.2 and _will_react:
			i.jump = true
			i.jump_held = true
			return true
	for item: Dictionary in _main.arena.hazards._pending:
		if item.left < 0.5 and me.global_position.distance_to(item.at) < item.radius + 0.5 and _will_react:
			i.move = Vector2(_strafe, 0.2)
			i.dodge = item.left < 0.2
			return true
	return false


func _on_hit(_at: Vector3, outcome: int, amount: float, target: Node3D) -> void:
	if target == _main.player:
		if outcome == HitInfo.Outcome.HURT or outcome == HitInfo.Outcome.KILLED:
			_hurt += 1
			var boss: Jotunn = _main.arena.boss
			var key := "%d/%s%d" % [boss.phase, boss.moves.current.id if boss.moves.current else &"-", roundi(amount)]
			_by[key] = _by.get(key, 0) + 1
			_lost += amount
		elif outcome != HitInfo.Outcome.IGNORED:
			_blocked += 1
	elif target == _main.arena.boss:
		_dealt += 1


func _on_end(_boss: Node3D, won: bool) -> void:
	_done = "WIN" if won else "LOSS"
