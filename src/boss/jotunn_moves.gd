class_name JotunnMoves
extends RefCounted
## Chọn đòn và diễn đòn. Mỗi đòn: lấy đà có dấu báo, thôi xoay trước lúc trúng một nhịp, trúng, rồi hở sườn.

const TURN := 1.5 ## rad/s khi đang lấy đà
const SLAM_AHEAD := 3.3 ## chuỳ bổ xuống trước tâm chừng này
const STOMP_AHEAD := 1.0
const STOMP_SIDE := -0.75
const SWEEP_HALF := 1.75 ## rad
const LINES := 3
const LINE_SPREAD := 0.42
const LINE_LENGTH := 17.0
const THROW_GRAB := 0.60
const THROW_SPEED := 15.0
const BEAM := Vector2(1.10, 3.30) ## giây trong clip beam: bắt đầu và ngừng phun
const BEAM_LENGTH := 19.0
const BEAM_TURN := 0.46 ## chậm hơn bước ngang của người đang tê cóng, kẻo dính là hết đường thoát
const BEAM_STEP := 0.25
const ROAR_AT := 0.95
const SUMMON_AT := 1.70
const STAR_COUNT := 9
const STAR_GAP := 0.24
const COMBO_CHANCE := 0.55

var current: JotunnMove

var _b: Jotunn
var _time := 0.0 ## tính theo clip, đã nhân nhịp
var _hit := false
var _marks: Array[BossMark] = []
var _cooldowns: Dictionary[StringName, float] = {}
var _last: StringName
var _transition := 0
var _length := 0.0
var _beam_wait := 0.0
var _stars_left := 0
var _star_wait := 0.0
var _combo := false
var hazards: BossHazards
var minions: Callable ## (count: int) -> void: đấu trường gọi draugr
var on_storm: Callable ## (phase: int) -> void: đấu trường đổi trời
var forced: StringName ## chỉ để chụp ảnh và test: đòn kế tiếp phải là đòn này


func _init(boss: Jotunn) -> void:
	_b = boss


func reset() -> void:
	abort()
	_cooldowns.clear()
	_last = &""
	_combo = false


func is_transition() -> bool:
	return _transition > 0


func is_winding() -> bool:
	return current != null and not _hit


## Giây (thật) còn lại tới lúc trúng; INF nếu không đang lấy đà. Máy tự đánh dùng để né.
func time_to_hit() -> float:
	return (current.hit_time - _time) / _b.tempo() if is_winding() and not is_transition() else INF


func choose(distance: float) -> JotunnMove:
	if forced != &"":
		for move in _b.def.moves:
			if move.id == forced:
				return move
	var now := _b.age
	var options: Array[JotunnMove] = []
	var total := 0.0
	for move in _b.def.moves:
		if _b.phase < move.from_phase or _b.phase > move.to_phase or distance < move.distance.x or distance > move.distance.y:
			continue
		if _cooldowns.get(move.id, 0.0) > now or (move.id == _last and randf() < 0.75):
			continue
		if move.id == &"throw" and hazards.boulder().is_flying():
			continue
		options.append(move)
		total += move.weight
	var roll := randf() * total
	for move in options:
		roll -= move.weight
		if roll <= 0.0:
			return move
	return null


func begin(move: JotunnMove) -> void:
	_start(move.clip)
	current = move
	_last = move.id
	_cooldowns[move.id] = _b.age + move.cooldown
	var wind := move.hit_time / _b.tempo()
	var fx := _b.fx
	match move.id:
		&"slam": _marks = [fx.mark().circle(_slam_spot(), move.radius, wind)]
		&"sweep": _marks = [fx.mark().arc(_b.global_position, _b.rotation.y, move.radius, SWEEP_HALF, wind)]
		&"stomp": _marks = [fx.mark().circle(_stomp_spot(), 2.4, wind)]
		&"spikes":
			_marks = []
			for i in LINES:
				_marks.append(fx.mark().strip(_b.global_position, _line_yaw(i), move.radius, LINE_LENGTH, wind + 0.1))
		&"beam": _marks = [fx.mark().strip(_b.global_position, _b.rotation.y, move.radius, BEAM_LENGTH, wind)]
	_follow()


func begin_transition(phase: int) -> void:
	_transition = phase
	_start(&"roar" if phase == 2 else &"summon")
	_transition = phase
	_b.fx.gather(_b.global_position + Vector3.UP * 3.0)


## Đỡ chuẩn: bỏ phần còn lại của đòn, đứng loạng choạng một nhịp.
func cut_short() -> void:
	_combo = false
	if current:
		_time = maxf(_time, current.hit_time)
		_b.view.set_pace(0.55)


func abort() -> void:
	for mark in _marks:
		mark.cancel()
	_marks = []
	if hazards:
		if current and current.id == &"throw" and not hazards.boulder().is_flying():
			hazards.boulder().vanish()
		hazards.fx.beam.stop()
	current = null
	_transition = 0
	_stars_left = 0


func tick(delta: float) -> void:
	var pace := _b.tempo()
	_time += delta * pace
	_tick_stars(delta)
	if _transition > 0:
		_tick_transition(delta)
	elif not _hit:
		if _time < current.hit_time - current.lock * pace:
			_b.face_target(TURN * pace, delta)
			_follow()
		if current.id == &"throw" and _time >= THROW_GRAB:
			if not hazards.boulder().visible:
				_b.fx.impact(_b.ground_at(_b.view.bone_point(&"wrist_l")), 0.6)
			hazards.boulder().carry(_b.view.bone_point(&"wrist_l") + Vector3.UP * 0.9)
		elif current.id == &"beam":
			_b.fx.gather(_b.view.heart_point())
		if _time >= current.hit_time:
			_hit = true
			_land()
	elif current.id == &"beam":
		_tick_beam(delta)
	if _time >= _length:
		_end()


func _start(clip: StringName) -> void:
	abort()
	_time = 0.0
	_hit = false
	_length = _b.view.clip_length(clip)
	_b.view.play(clip, 0.16, _b.tempo())


## Dấu báo bám theo hướng xoay cho tới lúc khoá.
func _follow() -> void:
	match current.id:
		&"slam": _marks[0].place(_slam_spot(), _b.rotation.y)
		&"sweep": _marks[0].place(_b.global_position, _b.rotation.y)
		&"stomp": _marks[0].place(_stomp_spot(), _b.rotation.y)
		&"spikes":
			for i in LINES:
				var yaw := _line_yaw(i)
				_marks[i].place(_b.global_position + Vector3.FORWARD.rotated(Vector3.UP, yaw) * LINE_LENGTH * 0.5, yaw)
		&"beam": _marks[0].place(_b.global_position + _b.forward() * BEAM_LENGTH * 0.5, _b.rotation.y)


func _land() -> void:
	var fx := _b.fx
	match current.id:
		&"slam":
			var at := _slam_spot()
			fx.impact(at, 1.25)
			fx.cluster(at, 1.0, 1.5)
			_jolt(0.95)
			hazards.strike(at, current.radius, current, _b.global_position)
			if _b.phase == 3: # nhát cuối của mùa đông toé thành sóng ngắn
				hazards.wave(at, 7.5, _find(&"stomp"))
			_combo = _b.phase == 3 and randf() < COMBO_CHANCE
		&"spikes":
			fx.impact(_slam_spot(), 1.25)
			_jolt(0.95)
			hazards.strike(_slam_spot(), 2.0, current, _b.global_position)
			for i in LINES:
				hazards.spike_line(_b.global_position + _heading(i) * 1.6, _heading(i), LINE_LENGTH - 1.6, 0.05, current)
		&"sweep":
			fx.vfx.burst(BossFx._mist, 14, _b.global_position + _b.forward() * 3.0, _b.global_basis.x * -7.0, 3.0, 1.6)
			fx.vfx.burst(BossFx._flake, 26, _b.global_position + _b.forward() * 3.0 + Vector3.UP, _b.global_basis.x * -10.0, 3.0, 1.6)
			_jolt(0.45)
			var ahead := Vector2(_b.forward().x, _b.forward().z)
			hazards.strike_if(_b.global_position, current.radius + BossHazards.BODY, current, _b.global_position, 1.0, false,
				func(_who: Node3D, flat: Vector2) -> bool: return absf(ahead.angle_to(flat)) < SWEEP_HALF)
		&"stomp":
			var at := _stomp_spot()
			fx.impact(at, 1.1)
			_jolt(0.8)
			hazards.strike(at, 2.0, current, _b.global_position)
			hazards.wave(at, 15.0, current)
		&"throw":
			var to := _lead()
			var time := clampf(_b.global_position.distance_to(to) / THROW_SPEED, 0.55, 1.25)
			fx.mark().circle(to, current.radius, time)
			hazards.boulder().launch(to, time, current)
			_jolt(0.25)
		&"stars":
			_stars_left = STAR_COUNT
			_star_wait = 0.0
			fx.roar(_b.view.bone_point(&"head"), _b.global_position)
			_jolt(0.6)
		&"beam":
			_beam_wait = 0.0
			_jolt(0.4)


func _tick_beam(delta: float) -> void:
	var fx := _b.fx
	if _time > BEAM.y:
		fx.beam.stop()
		return
	_b.face_target(BEAM_TURN, delta)
	var from := _b.view.heart_point()
	var floor_y := _b.global_position.y
	var gap := clampf(_b.distance_to_target(), 5.0, BEAM_LENGTH)
	# Cắm chéo xuống ngang ngực người chơi rồi lết tiếp trên băng.
	var to := _b.ground_at(_b.global_position + _b.forward() * (gap + 2.0)) + Vector3.UP * 0.25
	fx.beam.aim(from, to, smoothstep(BEAM.x, BEAM.x + 0.25, _time) * smoothstep(BEAM.y, BEAM.y - 0.2, _time))
	_b.target.shake(0.10)
	_beam_wait -= delta
	if _beam_wait > 0.0:
		return
	_beam_wait += BEAM_STEP
	fx.spike(Vector3(to.x, floor_y, to.z), randf_range(0.4, 0.75), 1.2)
	var ahead := Vector2(_b.forward().x, _b.forward().z)
	hazards.strike_if(_b.global_position, gap + 2.6, current, _b.global_position, 1.0, true, func(_who: Node3D, flat: Vector2) -> bool:
		return flat.dot(ahead) > 1.2 and absf(flat.cross(ahead)) < current.radius + BossHazards.BODY)


func _tick_stars(delta: float) -> void:
	if _stars_left <= 0:
		return
	_star_wait -= delta
	if _star_wait > 0.0:
		return
	_star_wait += STAR_GAP
	_stars_left -= 1
	# Một phần ba nhắm thẳng chỗ người chơi sắp tới, còn lại rải quanh để chặn đường.
	var at := _lead() if _stars_left % 3 == 0 else _b.target.global_position + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(2.5, 7.0)
	hazards.star(_inside(at), 1.15, current)


func _tick_transition(delta: float) -> void:
	_b.face_target(TURN * 0.6, delta)
	if _hit:
		return
	_b.fx.gather(_b.global_position + Vector3.UP * 2.5)
	if _time < (ROAR_AT if _transition == 2 else SUMMON_AT):
		return
	_hit = true
	_b.fx.roar(_b.view.bone_point(&"head"), _b.global_position)
	_jolt(1.1)
	if on_storm.is_valid():
		on_storm.call(_transition)
	if _transition == 3:
		_b.view.set_heart_open(true)
		_b.fx.vfx.burst(BossFx._chunk, 26, _b.view.heart_point(), _b.forward() * 6.0, 4.0, 0.4)
		if minions.is_valid():
			minions.call(2 + int(randf() < 0.4))
		hazards.wave(_b.global_position, 16.0, _find(&"stomp"))


func _end() -> void:
	var was := current
	var phase := _transition
	var chained := _combo
	_combo = false
	abort()
	if chained:
		var next := _find(&"sweep")
		if _b.distance_to_target() < next.radius + 2.0:
			begin(next)
			return
	_b.finish_move(0.5 if phase > 0 else was.rest / _b.tempo())


func _find(id: StringName) -> JotunnMove:
	for move in _b.def.moves:
		if move.id == id:
			return move
	return null


func _slam_spot() -> Vector3:
	return _b.ground_at(_b.global_position + _b.forward() * SLAM_AHEAD)


func _stomp_spot() -> Vector3:
	return _b.ground_at(_b.global_position + _b.forward() * STOMP_AHEAD + _b.global_basis.x * STOMP_SIDE)


func _line_yaw(i: int) -> float:
	return _b.rotation.y + (i - (LINES - 1) * 0.5) * LINE_SPREAD


func _heading(i: int) -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, _line_yaw(i))


## Chỗ người chơi sẽ tới sau nửa giây nếu cứ chạy như đang chạy.
func _lead() -> Vector3:
	var run := Vector3(_b.target.velocity.x, 0, _b.target.velocity.z).limit_length(6.0)
	return _inside(_b.target.global_position + run * 0.55)


func _inside(at: Vector3) -> Vector3:
	var out := at - _b.center()
	out.y = 0.0
	return _b.center() + out.limit_length(_b.reach() - 1.0)


func _jolt(strength: float) -> void:
	hazards._shake(_b.global_position, strength, 24.0)
