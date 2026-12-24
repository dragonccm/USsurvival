class_name Jotunn
extends CharacterBody3D
## Hrímnir, Kẻ Gác Mùa Đông. Thân, máu và nhịp trận; đòn đánh ở JotunnMoves, hình ở JotunnView.
## Theo quy ước Combat. Đấu trường phẳng nên đi lại chỉ là dời chỗ trong vòng tròn, không cần dò đường.

signal phase_changed(phase: int)
signal roared ## phần nhìn của trận: rung máy ảnh, trời đổi
signal fallen ## vừa hết máu
signal shattered ## xác đã vỡ xong

enum Mode { HIDDEN, RISE, HUNT, MOVE, STAGGER, DEAD }

const GIANTS := &"giant" ## thân quá to để coi là một điểm: phép đọc body_axis() và body_radius()
const LAYER := 4
const LEG_REACH := 0.95 ## điểm đánh được trên thân lệch khỏi tâm chừng này về phía người đánh
const NEAR := 7.0 ## ngoài tầm này thì ngắm vào ngực
const RISE_ROAR := 4.1
const SHATTER_AT := 3.75
const EDGE := 3.2 ## giữ thân cách vách băng

var def: JotunnDef
var faction := Combat.UNDEAD
var phase := 1
var mode := Mode.HIDDEN
var vitals := CreatureVitals.new()
var moves: JotunnMoves
var view: JotunnView
var target: Player
var fx: BossFx
var age := 0.0 ## giây từ lúc trồi lên, dùng cho hồi đòn

var _center := Vector3.ZERO
var _reach := 20.0
var _time := 0.0
var _speed := 0.0
var _rest := 0.0
var _parried_at := -1000
var _pending_phase := 0
var _shape := CollisionShape3D.new()
var _roared := false


func build(p_def: JotunnDef, p_fx: BossFx) -> void:
	def = p_def
	fx = p_fx
	name = "Hrimnir"
	collision_layer = 0
	collision_mask = 0
	var capsule := CapsuleShape3D.new()
	capsule.radius = def.body_radius
	capsule.height = def.body_height
	_shape.shape = capsule
	_shape.position.y = def.body_height * 0.5
	add_child(_shape)
	view = JotunnView.new()
	add_child(view)
	view.build(def, self)
	moves = JotunnMoves.new(self)
	vitals.reset(def)


## Đứng trong vòng tròn này; at là chỗ trồi lên.
func rise(p_target: Player, center: Vector3, reach: float, yaw: float) -> void:
	target = p_target
	_center = center
	_reach = reach
	vitals.reset(def)
	phase = 1
	_pending_phase = 0
	_roared = false
	_rest = 0.0
	_speed = 0.0
	age = 0.0
	moves.reset()
	global_position = center
	rotation = Vector3(0, yaw, 0)
	reset_physics_interpolation()
	view.awaken()
	view.play(&"rise", 0.0)
	_go(Mode.RISE)


## Rút về lòng băng, không ai thắng.
func banish() -> void:
	_leave()
	view.sleep()
	_go(Mode.HIDDEN)


func is_fighting() -> bool:
	return mode in [Mode.HUNT, Mode.MOVE, Mode.STAGGER]


# --- HUD đọc ---

func display_title() -> String:
	return def.title


func health_ratio() -> float:
	return vitals.health_ratio()


func stagger_ratio() -> float:
	return 1.0 if vitals.staggered > 0.0 else clampf(vitals.stagger / def.stagger_limit, 0.0, 1.0)


func phase_marks() -> Vector2:
	return def.phase_at


# --- Quy ước Combat ---

func is_alive() -> bool:
	return is_fighting() and vitals.is_alive()


func is_staggered() -> bool:
	return mode == Mode.STAGGER and vitals.staggered > 0.0


## Thân cao gấp ba người nên "giữa thân" không ai với tới: trả về chỗ gần người chơi nhất
## (ống chân, bàn tay và chuỳ đang ghì đất, hoặc đầu khi quỵ xuống).
func aim_point() -> Vector3:
	if target == null or not is_instance_valid(target):
		return global_position + Vector3.UP * def.body_height * 0.6
	var eye := target.aim_point()
	var flat := Vector3(eye.x - global_position.x, 0, eye.z - global_position.z)
	if flat.length() > NEAR:
		return global_position + Vector3.UP * def.body_height * (0.6 if not is_staggered() else 0.4)
	var best := global_position + flat.limit_length(LEG_REACH)
	best.y = clampf(eye.y + 0.15, global_position.y + 0.8, global_position.y + 2.2)
	for spot in view.low_points(global_position.y + 2.3):
		if spot.distance_squared_to(eye) < best.distance_squared_to(eye):
			best = spot
	return best


func body_axis() -> PackedVector3Array:
	var tall := def.body_height * (0.55 if is_staggered() else 1.0)
	return [global_position + Vector3.UP * 0.6, global_position + Vector3.UP * (tall - 0.6)]


func body_radius() -> float:
	return def.body_radius


func take_hit(hit: HitInfo) -> HitInfo.Outcome:
	if not is_alive() or not Combat.hostile(hit.faction, faction):
		return HitInfo.Outcome.IGNORED
	if phase == 3:
		hit.scaled(def.heart_bonus)
	if moves.is_transition():
		hit.scaled(def.guard_factor)
	var was := vitals.staggered
	if moves.is_transition():
		hit.stagger = 0.0
	vitals.receive(hit)
	view.flash()
	var at := aim_point()
	fx.chips(at, hit.origin)
	var outcome := HitInfo.Outcome.HURT if vitals.is_alive() else HitInfo.Outcome.KILLED
	if outcome == HitInfo.Outcome.KILLED:
		_fall()
	elif vitals.staggered > 0.0 and was <= 0.0:
		_kneel()
	else:
		_check_phase()
	Events.combat_hit.emit(at, outcome, vitals.last_amount, self)
	return outcome


## Đỡ chuẩn một cú quét không quật ngã được gã khổng lồ, nhưng làm gã mất thăng bằng nhiều.
func on_parried(_by: Node3D) -> void:
	var now := Engine.get_physics_frames()
	if not is_alive() or is_staggered() or now - _parried_at < 10:
		return
	_parried_at = now
	vitals.stagger += def.parry_stagger
	fx.chips(view.mace_point(), target.global_position)
	if vitals.stagger >= def.stagger_limit:
		vitals.begin_stagger()
		_kneel()
	else:
		moves.cut_short()


# --- Nhịp trận ---

func _physics_process(delta: float) -> void:
	if mode == Mode.HIDDEN:
		return
	_time += delta
	age += delta
	match mode:
		Mode.RISE: _tick_rise()
		Mode.DEAD: _tick_dead()
		_: _tick_fight(delta)
	view.tick(delta)


func tempo() -> float:
	# Tê cóng chỉ làm gã chậm đi một chút: chính gã là mùa đông.
	return def.tempo[phase - 1] * lerpf(1.0, clampf(vitals.status.multiplier(&"move_speed"), 0.0, 1.0), 0.25)


func distance_to_target() -> float:
	return Vector2(target.global_position.x - global_position.x, target.global_position.z - global_position.z).length()


func forward() -> Vector3:
	return -global_basis.z


## Quay về phía người chơi; trả về góc còn lệch (rad).
func face_target(rate: float, delta: float) -> float:
	var to := target.global_position - global_position
	var wanted := atan2(-to.x, -to.z)
	rotation.y = rotate_toward(rotation.y, wanted, rate * delta)
	return absf(angle_difference(rotation.y, wanted))


func ground_at(point: Vector3) -> Vector3:
	return Vector3(point.x, _center.y, point.z)


func center() -> Vector3:
	return _center


func reach() -> float:
	return _reach


func finish_move(rest: float) -> void:
	_rest = rest
	_go(Mode.HUNT)


func speed() -> float:
	return _speed


func _go(next: Mode) -> void:
	mode = next
	_time = 0.0


func _tick_rise() -> void:
	if _time >= RISE_ROAR and not _roared:
		_roared = true
		roared.emit()
	if _time >= view.clip_length(&"rise"):
		_enter_fight()


func _enter_fight() -> void:
	collision_layer = LAYER
	add_to_group(Combat.GROUP)
	add_to_group(GIANTS)
	_rest = 0.4
	_go(Mode.HUNT)


func _tick_fight(delta: float) -> void:
	vitals.tick(delta)
	if not vitals.is_alive():
		_fall()
		return
	_check_phase()
	match mode:
		Mode.HUNT: _hunt(delta)
		Mode.MOVE: moves.tick(delta)
		Mode.STAGGER:
			if _time >= view.clip_length(&"stagger"):
				vitals.staggered = 0.0
				finish_move(0.15)


## Đi vòng tới gần, giữ khoảng cách vừa tầm chuỳ, thở xong thì ra đòn.
func _hunt(delta: float) -> void:
	_rest -= delta * tempo()
	var off := face_target(lerpf(1.7, 2.6, (phase - 1) * 0.5), delta)
	if _pending_phase > phase:
		_begin_phase(_pending_phase)
		return
	var gap := distance_to_target() - def.stand_off
	var wanted: float = def.pace[phase - 1] * clampf(gap / 1.5, 0.0, 1.0) * (0.55 if _rest > 0.35 else 1.0)
	if off > 1.1:
		wanted = 0.0
	_speed = move_toward(_speed, wanted, 5.0 * delta)
	_step(forward() * _speed * delta)
	view.stride(_speed)
	if _rest <= 0.0 and off < 0.6:
		var pick := moves.choose(distance_to_target())
		if pick:
			_speed = 0.0
			moves.begin(pick)
			_go(Mode.MOVE)


func _step(by: Vector3) -> void:
	var to := global_position + by - _center
	to.y = 0.0
	global_position = _center + to.limit_length(_reach - EDGE)


func step_forward(meters: float) -> void:
	_step(forward() * meters)


func _check_phase() -> void:
	var ratio := vitals.health_ratio()
	var wanted := 3 if ratio <= def.phase_at.y else (2 if ratio <= def.phase_at.x else 1)
	if wanted > phase and _pending_phase < wanted:
		_pending_phase = wanted


func _begin_phase(next: int) -> void:
	phase = next
	_speed = 0.0
	moves.begin_transition(next)
	_go(Mode.MOVE)
	phase_changed.emit(next)


func _kneel() -> void:
	moves.abort()
	_speed = 0.0
	view.play(&"stagger", 0.12)
	fx.collapse(global_position)
	_go(Mode.STAGGER)


func _fall() -> void:
	if mode == Mode.DEAD:
		return
	_leave()
	view.play(&"death", 0.2)
	_roared = false
	_go(Mode.DEAD)
	fallen.emit()


func _leave() -> void:
	moves.abort()
	collision_layer = 0
	remove_from_group(Combat.GROUP)
	remove_from_group(GIANTS)


func _tick_dead() -> void:
	if _time >= SHATTER_AT and not _roared:
		_roared = true
		fx.shatter(view.bone_point(&"hips"), view.bone_point(&"head"), _center.y)
		view.sleep()
		shattered.emit()
		_go(Mode.HIDDEN)
