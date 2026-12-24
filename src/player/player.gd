class_name Player
extends CharacterBody3D
## Thân vật lý của người chơi: đọc PlayerIntent mỗi tick rồi chạy một máy trạng thái nhỏ.
## Mỗi trạng thái có một hàm _tick_*; mọi lần đổi trạng thái đi qua _enter().
## Luật đánh/đỡ ở PlayerCombat, ăn uống ở PlayerState, Ướt và Nghỉ Ngơi ở Survival, phép ở SpellCaster.

enum Mode { GROUND, AIR, DODGE, SWIM, STAGGER, DEAD }

const SWAP_BUFFER := 1.0 ## giây còn nhớ yêu cầu đổi đồ nghề
const CHOP_GAP := 1.05 ## m từ người tới vỏ cây khi đốn
const STEP_HEIGHT := 0.42
const SNAP_LENGTH := 0.4
const FALL_SPEED_MAX := 38.0
const SHORT_HOP_GRAVITY := 2.2 ## hệ số trọng lực khi nhả phím nhảy sớm
const DODGE_TURN_SPEED := 30.0
const DODGE_EASE_FROM := 0.55 ## từ phần này của cú lộn thì tốc độ giảm dần
const WEDGED_TIME := 0.35 ## kẹt giữa hai dốc đứng lâu hơn mức này thì cho nhảy ra

const FLOAT_DEPTH := 1.35 ## chân cách mặt nước khi nổi
const SWIM_ENTER_DEPTH := 1.3
const SWIM_EXIT_DEPTH := 1.15 ## nhỏ hơn mức vào để không nhấp nháy ở mép nước
const BUOYANCY := 5.0
const BUOYANCY_ACCEL := 16.0
const TIRED_SWIM := 0.55
const HOP_OUT := 0.85 ## lực nhảy khi đang bơi, đủ trèo lên bờ thấp

const BURIED_DEPTH := 0.6 ## sâu dưới đất chừng này thì không phải đang bơi mà đang lọt
const LOST_DEPTH := 2.0 ## thấp hơn mặt đất chừng này là đã lọt xuyên địa hình
const GROUND_STEP := 1.5 ## m giữa hai lần hỏi độ cao đất
const VOID_Y := -80.0

const CHEST_HEIGHT := 1.15
const AIM_RANGE := 60.0
const AIM_MASK := 1 | 4 | 8 ## đất đá, quái, đạo cụ
const AIM_NEAR := 1.5 ## vật sát mặt làm hướng bắn từ tay bị bẻ ngoặt, nên bỏ qua

@export var def: CharacterDef
@export var weapon: WeaponDef
@export var feel: CombatFeel
@export var motion: MotionFeel

var is_local := true ## đặt false trước khi thêm vào cây cho người chơi ở máy khác (co-op)
var state: PlayerState: set = _set_state
var tool_worker: Callable ## (player, weapon) -> bool: việc với đất (đào, đắp); hệ đất đá gán vào
var quiver := Quiver.new() ## tên đang bay và cách bắn cung
var harvest: Harvest ## Main gán; null ở sân tập
var intent_source: Callable ## () -> PlayerIntent
var mode := Mode.AIR
var faction := Combat.PLAYERS
var combat: PlayerCombat
var caster: SpellCaster

var _working := false ## nhát đang vung là để đào, đập đá: đứng yên mà làm, không lao tới
var _tool_wait := 0.0
var _wanted_tool: StringName = &""
var _trunk: PlantSpot ## cây mà nhát đang vung nhắm vào; null nếu là đòn đánh
var _world: Node ## chỉ cần water_height_at / height_at, test dùng bản giả
var _intent := PlayerIntent.new()
var _jump_wait := 0.0
var _dodge_wait := 0.0
var _hands_wait := 0.0 ## giây còn nhớ phím phép hoặc ăn; đứng lại khi khựng đòn
var _cast_slot := -1
var _eat_slot := -1
var _eating_over_guard := false ## ăn lúc đang giữ khiên: phải thả ra bấm lại mới giơ tiếp
var _coyote := 0.0
var _jumping := false
var _wedged := 0.0
var _dodge_time := 0.0
var _dodge_direction := Vector3.FORWARD
var _sprinting := false
var _safe_position := Vector3.ZERO
var _swing_yaw := 0.0
var _yaw_speed := 0.0 ## radian/giây của lò xo xoay thân
var _stagger_left := 0.0
var _shove_left := 0.0 ## đang bị đẩy lùi: điều khiển yếu đi trong chốc lát

@onready var avatar: PlayerAvatar = $Avatar
@onready var camera_rig: CameraRig = $CameraRig
@onready var local_input: LocalInput = $LocalInput
@onready var interactor: Interactor = $Interactor
@onready var survival: Survival = $Survival


func _ready() -> void:
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = SNAP_LENGTH
	floor_constant_speed = true
	add_to_group(Combat.GROUP)
	combat = PlayerCombat.new(self, weapon, feel)
	avatar.setup(def, motion)
	add_child(quiver)
	quiver.setup(self)
	state = PlayerState.new(def)
	caster = $SpellCaster
	caster.setup(self)
	caster.cast_started.connect(_on_cast_started)
	avatar.animation.play(&"fall")
	if is_local:
		local_input.activate(camera_rig)
		if not intent_source.is_valid():
			intent_source = local_input.poll
		camera_rig.follow(self)
		camera_rig.camera.make_current()
	else:
		for part: Node in [local_input, camera_rig]:
			remove_child(part)
			part.queue_free()
		interactor.announces = false
	_safe_position = global_position


func setup(world: Node) -> void:
	_world = world
	survival.setup(self, world)
	quiver.world = world
	_safe_position = global_position


func _set_state(value: PlayerState) -> void:
	if state and state.gear_changed.is_connected(_dress):
		state.gear_changed.disconnect(_dress)
	state = value
	if state and combat: # chưa vào cây thì _ready lo
		state.gear_changed.connect(_dress)
		_dress()


## Tay cầm gì, người mặc gì: theo đúng PlayerState.
func _dress() -> void:
	var wanted := WeaponCatalog.find(state.tool)
	if wanted != weapon or avatar.held != wanted:
		weapon = wanted
		combat.equip(weapon)
		quiver.lower()
		avatar.wield(weapon)
	avatar.wear(state.worn)


## Id của đồ đang cầm: axe, shovel, pickaxe, spear, bow, hand_torch, iron_axe, iron_sword.
func tool_id() -> StringName:
	return weapon.id


## Lưỡi vừa chạm mà không trúng kẻ địch nào: xẻng hỏi đất trước, đồ khác hỏi cây đá trước.
func work() -> bool:
	var digging := weapon.job == &"dig" and tool_worker.is_valid()
	if digging and tool_worker.call(self, weapon):
		return true
	if harvest and harvest.strike(self):
		return true
	return not digging and tool_worker.is_valid() and tool_worker.call(self, weapon)


func is_invulnerable() -> bool:
	return mode == Mode.DODGE and _dodge_time >= def.iframe_start and _dodge_time <= def.iframe_end


func is_alive() -> bool:
	return mode != Mode.DEAD


func is_staggered() -> bool:
	return mode == Mode.STAGGER


func aim_point() -> Vector3:
	return global_position + Vector3.UP * CHEST_HEIGHT


func hand_point() -> Vector3:
	return avatar.left_hand_position()


## Từ tay tới đúng chỗ tâm ngắm đang chỉ. Dựng lại tia camera từ Intent, nên máy khác cũng tính được.
func aim() -> Dictionary:
	var look := _intent.look_basis()
	var forward := -look.z
	var eye := global_position + Vector3.UP * CameraRig.PIVOT_HEIGHT + look.x * CameraRig.SHOULDER
	var query := PhysicsRayQueryParameters3D.create(eye, eye + forward * AIM_RANGE, AIM_MASK, [get_rid()])
	var seen := get_world_3d().direct_space_state.intersect_ray(query)
	var point: Vector3 = seen.position if seen else query.to
	var origin := hand_point()
	var near := eye.distance_to(point) < AIM_NEAR
	return {"origin": origin, "direction": forward if near else origin.direction_to(point)}


func take_hit(hit: HitInfo) -> HitInfo.Outcome:
	return combat.take_hit(hit)


## Đòn của mình bị đỡ chuẩn.
func on_parried(_by: Node3D) -> void:
	stagger(feel.stagger_time)


func on_parry_landed() -> void:
	avatar.act(&"parry")
	shake(feel.block_shake)


func on_blocked(hit: HitInfo) -> void:
	_shove(hit, 0.4)
	_flinch(hit, 0.6)
	shake(feel.block_shake)


func on_hurt(hit: HitInfo) -> void:
	_shove(hit, 1.0)
	_flinch(hit, 1.0)
	shake(feel.hurt_shake)
	if not combat.combo.is_busy() and not caster.is_casting(): # đòn nhẹ không cắt ngang việc đang làm
		avatar.act(&"hurt")


## Đang bơi thì sóng đỡ hết đà, không choáng được.
func stagger(time: float) -> void:
	if mode == Mode.DEAD or mode == Mode.SWIM:
		return
	_stagger_left = time
	_enter(Mode.STAGGER)
	avatar.animation.play_timed(&"guard_break" if time >= feel.guard_break_time else &"stagger", time)
	shake(feel.hurt_shake)


func die(thrown := false) -> void:
	if mode == Mode.DEAD:
		return
	state.health = 0.0
	_enter(Mode.DEAD)
	avatar.animation.play(&"death_back" if thrown else &"death")
	shake(feel.hurt_shake)
	Events.player_died.emit(self)


func respawn(at: Vector3) -> void:
	state.revive()
	combat.reset()
	global_position = at
	velocity = Vector3.ZERO
	_safe_position = at
	_shove_left = 0.0
	_jump_wait = 0.0
	_dodge_wait = 0.0
	_enter(Mode.AIR)
	avatar.wake()
	avatar.settle()
	reset_physics_interpolation()


## Chỉ camera của máy này rung.
func shake(strength: float) -> void:
	if is_local:
		camera_rig.shake(strength)


func is_blocking() -> bool:
	return combat.guard.raised



## Giữ chuột phải: xẻng đắp đất thay vì đào.
func block_held() -> bool:
	return _intent.block

func is_sprinting() -> bool:
	return _sprinting


func ground_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


## Mặt nước tại một điểm; không có thế giới thì coi như không có nước.
func water_level_at(point: Vector3) -> float:
	return _world.water_height_at(point.x, point.z) if _world else -INF


## Điểm đầu tiên trên đoạn thẳng chui xuống đất, INF nếu không có. Xa người chơi địa hình
## không có va chạm nên tia vật lý không thấy đồi.
func ground_between(from: Vector3, to: Vector3) -> Vector3:
	if not _has_ground(): # sân tập không có địa hình
		return Vector3.INF
	var steps := maxi(ceili(from.distance_to(to) / GROUND_STEP), 1)
	for i in range(1, steps + 1):
		var point := from.lerp(to, float(i) / steps)
		if _world.height_at(point.x, point.z) > point.y:
			return point
	return Vector3.INF


func _physics_process(delta: float) -> void:
	if intent_source.is_valid():
		_intent = intent_source.call()
	if mode == Mode.DEAD:
		_intent = PlayerIntent.new()
	_remember_presses(delta)
	_sprinting = false

	var stopped := combat.consume_stop(delta)
	avatar.animation.set_frozen(stopped)
	if not stopped:
		_use_hands(delta)
		_tick_mode(delta)
	state.tick(delta)
	caster.tick(delta)
	survival.tick(delta)
	if state.health <= 0.0: # chết vì cháy hoặc độc, không phải vì một cú đánh
		die()
	var look := Vector2(angle_difference(global_rotation.y, _intent.look_yaw), _intent.look_pitch)
	var tired := 1.0 if state.exhausted else 0.8 * (1.0 - state.stamina / def.max_stamina)
	avatar.tick(velocity, _intent.move != Vector2.ZERO, look, tired, delta)
	interactor.tick(delta)
	if _intent.interact:
		var used := interactor.use(self)
		if used:
			avatar.reach(used)
	_recover_if_lost()


func _remember_presses(delta: float) -> void:
	_jump_wait = def.jump_buffer if _intent.jump else maxf(_jump_wait - delta, 0.0)
	if _intent.dodge:
		_dodge_wait = def.jump_buffer
	elif not combat.combo.is_committed(): # né bấm giữa lúc vung thì đợi tới khi được phép
		_dodge_wait = maxf(_dodge_wait - delta, 0.0)
	if _intent.swap_tool or _intent.tool != &"":
		_wanted_tool = state.last_tool if _intent.swap_tool else _intent.tool
		_tool_wait = SWAP_BUFFER
	if _intent.cast_slot >= 0 or _intent.eat_slot >= 0:
		_cast_slot = _intent.cast_slot
		_eat_slot = _intent.eat_slot
		_hands_wait = def.jump_buffer
	if _intent.attack and weapon.style == WeaponDef.Style.BOW:
		quiver.press()
	elif _intent.attack and mode == Mode.GROUND and not caster.is_casting():
		combat.combo.press()


func _tick_mode(delta: float) -> void:
	var depth := water_level_at(global_position) - global_position.y
	if (mode != Mode.SWIM and mode != Mode.DEAD and depth > SWIM_ENTER_DEPTH and velocity.y <= 0.0
			and _depth_underground() < BURIED_DEPTH):
		_enter(Mode.SWIM)
	match mode:
		Mode.GROUND: _tick_ground(delta)
		Mode.AIR: _tick_air(delta)
		Mode.DODGE: _tick_dodge(delta)
		Mode.SWIM: _tick_swim(depth, delta)
		Mode.STAGGER: _tick_stagger(delta)
		Mode.DEAD: _tick_dead(depth, delta)


## Đôi tay: khiên, phép, thức ăn và nhát rìu đang vung. Chân đi riêng theo mode.
func _use_hands(delta: float) -> void:
	combat.tick(delta)
	_eating_over_guard = _eating_over_guard and _intent.block and avatar.is_eating()
	var can_guard: bool = (mode == Mode.GROUND and not caster.is_casting() and not state.exhausted
		and not combat.combo.is_committed() and not combat.combo.is_queued() and not _eating_over_guard)
	var was_raised := combat.guard.raised
	var archer := weapon.style == WeaponDef.Style.BOW
	combat.guard.tick(_intent.block and can_guard and not archer, delta)
	quiver.tick(archer and _intent.block, archer and can_guard and not avatar.is_eating(), delta)
	_change_tool(delta)
	if combat.guard.raised and not was_raised:
		# Không huỷ chuỗi đòn: huỷ thì vừa mất nhát nối, vừa chém lại nhanh hơn nhịp thật.
		avatar.cancel_actions()
	avatar.animation.set_block(combat.guard.raised or quiver.is_drawing())

	if _hands_wait <= 0.0:
		return
	_hands_wait -= delta
	if (mode != Mode.GROUND and mode != Mode.AIR) or combat.combo.is_busy() or caster.is_casting():
		return
	_hands_wait = 0.0
	if _cast_slot >= 0 and caster.try_cast(_cast_slot):
		combat.interrupt()
	elif _eat_slot >= 0:
		_eat(_eat_slot)


func _eat(slot: int) -> void:
	var id := state.belt[mini(slot, state.belt.size() - 1)]
	var refusal := state.eat_refusal(id)
	if refusal == "":
		state.eat(id)
		combat.guard.lower()
		avatar.eat(FoodCatalog.find(id))
		_eating_over_guard = _intent.block
	elif is_local:
		Events.notice.emit(refusal)


## Đổi đồ cầm tay khi hai tay đã rảnh; bấm sớm giữa nhát vung thì đợi.
func _change_tool(delta: float) -> void:
	if _tool_wait <= 0.0:
		return
	_tool_wait -= delta
	if combat.combo.is_busy() or caster.is_casting() or avatar.is_eating() or mode == Mode.DODGE:
		return
	_tool_wait = 0.0
	if state.hold(_wanted_tool):
		combat.guard.lower()
		avatar.act(&"stow")


func _on_cast_started(_spell: SpellDef) -> void:
	avatar.act(&"cast")


func _tick_ground(delta: float) -> void:
	if _try_dodge():
		return
	if not combat.combo.is_busy() and _try_jump(def.jump_velocity):
		_move(delta)
		return
	var wish := _intent.world_direction()
	if combat.combo.wants_swing() and combat.try_swing():
		var aim_at := wish if wish != Vector3.ZERO else -Basis(Vector3.UP, _intent.look_yaw).z
		_swing_yaw = atan2(-aim_at.x, -aim_at.z)
		avatar.swing(_swing_clip(aim_at), wish == Vector3.ZERO, weapon.chain_time[combat.combo.step])

	var target := wish * _choose_speed(wish, delta)
	if combat.is_lunging() and not _working and not _at_the_trunk():
		target = -global_basis.z * feel.lunge_speed
	var grip := 0.12 if _shove_left > 0.0 else 1.0
	_shove_left -= delta
	var rate := motion.deceleration if target == Vector3.ZERO else def.acceleration
	_accelerate(target, rate * grip * delta)
	_turn_on_ground(wish, delta)
	velocity.y = 0.0
	_move(delta)
	if is_on_floor():
		_safe_position = global_position
	else:
		_enter(Mode.AIR)
		_coyote = def.coyote_time


## Đã đủ gần thân cây đang đốn: không bước tới nữa, kẻo nhát thứ ba thì tay và rìu lọt vào trong gỗ.
func _at_the_trunk() -> bool:
	if _trunk == null:
		return false
	var gap := Vector2(_trunk.position.x - global_position.x, _trunk.position.z - global_position.z).length()
	return gap - HarvestRules.girth(_trunk) < CHOP_GAP


## Trước mặt là thân cây mà không có kẻ địch thì bổ rìu kiểu đốn cây; nhịp và luật vẫn là của nhát đang vung.
func _swing_clip(toward: Vector3) -> StringName:
	var step := combat.combo.step
	_trunk = null
	_working = false
	if (harvest or tool_worker.is_valid()) and Combat.enemies_in_arc(self, faction, toward, weapon.reach + 0.5, weapon.arc_deg).is_empty():
		var spot := harvest.aim(global_position, toward) if harvest else null
		if not weapon.work_clips.is_empty() and (weapon.job == &"dig" or spot):
			_working = true
			return weapon.work_clips[mini(step, weapon.work_clips.size() - 1)]
		if spot and HarvestRules.RULES[spot.id()].kind == HarvestRules.Kind.TREE:
			_trunk = spot
			return PlayerAvatar.CHOPS[step]
	return weapon.combo[step]


func _tick_air(delta: float) -> void:
	_coyote -= delta
	if _coyote > 0.0 and (_try_dodge() or _try_jump(def.jump_velocity)):
		_move(delta)
		return
	var wish := _intent.world_direction()
	# Giữ đà lúc rời đất: trên không chỉ bẻ hướng được một phần.
	var speed := maxf(ground_speed(), def.walk_speed)
	if wish != Vector3.ZERO:
		_accelerate(wish * speed, def.acceleration * def.air_control * delta)
	_face(wish, def.turn_speed * def.air_control, delta)

	var held := _intent.jump or _intent.jump_held
	_fall(SHORT_HOP_GRAVITY if _jumping and velocity.y > 0.0 and not held else 1.0, delta)
	if velocity.y < 0.0 and _coyote <= 0.0 and avatar.animation.pose != &"fall" and not avatar.is_waking():
		avatar.animation.play(&"fall")
	var impact := velocity
	_move(delta)
	if is_on_floor():
		_enter(Mode.GROUND)
		# Va chạm với đất dốc có thể nuốt mất tốc độ ngang; trả lại để chạy tiếp mượt.
		velocity = Vector3(impact.x, 0.0, impact.z)
		if avatar.animation.pose != &"ground": # hụt chân một chút thì không cần tư thế tiếp đất
			avatar.land(ground_speed())
			if is_local:
				camera_rig.dip(-impact.y)
		return
	_wedged = _wedged + delta if get_real_velocity().length() < 0.3 else 0.0
	if _wedged > WEDGED_TIME:
		_coyote = def.coyote_time


func _tick_dodge(delta: float) -> void:
	_dodge_time += delta
	var ease_out := smoothstep(DODGE_EASE_FROM, 1.0, _dodge_time / def.dodge_time)
	var push := _dodge_direction * lerpf(def.dodge_speed, def.walk_speed, ease_out)
	velocity.x = push.x
	velocity.z = push.z
	_face(_dodge_direction, DODGE_TURN_SPEED, delta)
	if is_on_floor():
		velocity.y = 0.0
	else:
		_fall(1.0, delta)
	_move(delta)
	if _dodge_time >= def.dodge_time:
		if is_on_floor():
			_enter(Mode.GROUND)
			avatar.animation.play(&"ground")
		else:
			_enter(Mode.AIR)


func _tick_swim(depth: float, delta: float) -> void:
	if is_on_floor() and depth < SWIM_EXIT_DEPTH:
		_enter(Mode.GROUND)
		avatar.animation.play(&"ground")
		return
	if depth < FLOAT_DEPTH + 0.35 and _try_jump(def.jump_velocity * HOP_OUT):
		_move(delta)
		return
	var wish := _intent.world_direction()
	if wish != Vector3.ZERO:
		state.drain_stamina(def.swim_cost * delta)
	var speed := def.swim_speed * (TIRED_SWIM if state.exhausted else 1.0)
	_accelerate(wish * speed, def.acceleration * 0.3 * delta)
	_face(wish, def.turn_speed * 0.4, delta)
	var rise := clampf((depth - FLOAT_DEPTH) * BUOYANCY, -3.0, 3.5)
	velocity.y = move_toward(velocity.y, rise, BUOYANCY_ACCEL * delta)
	avatar.animation.set_swim_speed(ground_speed() / def.swim_speed)
	_move(delta)


func _tick_stagger(delta: float) -> void:
	_stagger_left -= delta
	_slide_to_rest(delta)
	if _stagger_left <= 0.0:
		_enter(Mode.GROUND if is_on_floor() else Mode.AIR)
		avatar.animation.play(&"ground" if is_on_floor() else &"fall")


func _tick_dead(depth: float, delta: float) -> void:
	if depth > SWIM_EXIT_DEPTH: # nổi trên mặt nước thay vì chìm mất hút
		_accelerate(Vector3.ZERO, def.acceleration * 0.1 * delta)
		velocity.y = move_toward(velocity.y, clampf((depth - 0.3) * BUOYANCY, -1.0, 1.5), BUOYANCY_ACCEL * delta)
		_move(delta)
	else:
		_slide_to_rest(delta)


func _slide_to_rest(delta: float) -> void:
	_accelerate(Vector3.ZERO, def.acceleration * 0.4 * delta)
	if is_on_floor():
		velocity.y = 0.0
	else:
		_fall(1.0, delta)
	_move(delta)


func _shove(hit: HitInfo, share: float) -> void:
	var away := global_position - hit.origin
	away.y = 0.0
	var push := away.normalized() * hit.knockback * share
	velocity.x += push.x
	velocity.z += push.z
	_shove_left = feel.shove_time


## Người chỉ khựng về phía bị đánh; lực đẩy thật nằm ở _shove.
func _flinch(hit: HitInfo, strength: float) -> void:
	var away := global_position - hit.origin
	away.y = 0.0
	avatar.flinch(away.normalized() * strength)


func _enter(next: Mode) -> void:
	mode = next
	_yaw_speed = 0.0
	floor_snap_length = SNAP_LENGTH if next == Mode.GROUND or next == Mode.DODGE else 0.0
	_wedged = 0.0
	if next != Mode.GROUND and next != Mode.AIR:
		combat.interrupt()
		quiver.lower()
		caster.interrupt()
		avatar.cancel_actions()
		_hands_wait = 0.0
	match next:
		Mode.GROUND:
			_jumping = false
		Mode.AIR:
			_coyote = 0.0
		Mode.DODGE:
			_dodge_time = 0.0
			avatar.animation.play(&"dodge")
		Mode.SWIM:
			_jumping = false
			avatar.animation.play(&"swim")


func _try_jump(speed: float) -> bool:
	if _jump_wait <= 0.0 or not state.try_spend_stamina(def.jump_cost):
		return false
	_jump_wait = 0.0
	combat.guard.lower()
	_enter(Mode.AIR)
	_jumping = true
	velocity.y = speed
	avatar.animation.play(&"jump")
	return true


func _try_dodge() -> bool:
	if _dodge_wait <= 0.0 or combat.combo.is_committed() or not state.try_spend_stamina(def.dodge_cost):
		return false
	_dodge_wait = 0.0
	var wish := _intent.world_direction()
	_dodge_direction = wish.normalized() if wish != Vector3.ZERO else -global_basis.z
	_enter(Mode.DODGE)
	return true


func _choose_speed(wish: Vector3, delta: float) -> float:
	if wish == Vector3.ZERO:
		return 0.0
	var chilled := state.modifier(&"move_speed")
	var busy := _busy_factor()
	if _intent.sprint and not state.exhausted and busy == 1.0:
		_sprinting = true
		state.drain_stamina(def.sprint_cost * delta)
		return def.sprint_speed * chilled
	return (def.walk_speed if _intent.walk else def.run_speed) * chilled * busy


## Tay bận thì chân chậm lại.
func _busy_factor() -> float:
	if combat.combo.is_busy():
		return feel.swing_move_factor
	if combat.guard.raised or quiver.is_drawing():
		return feel.block_move_factor
	return feel.cast_move_factor if caster.is_casting() else 1.0


## Vung rìu: khoá hướng ở đầu nhát. Đỡ và niệm: nhìn theo camera. Còn lại: nhìn theo hướng đi.
func _turn_on_ground(wish: Vector3, delta: float) -> void:
	if combat.combo.is_busy():
		if combat.combo.time < feel.swing_turn_time:
			_turn_to(_swing_yaw, feel.swing_turn_speed, delta)
		_yaw_speed = 0.0
	elif combat.guard.raised or caster.is_casting() or quiver.is_drawing():
		_turn_to(_intent.look_yaw, feel.block_turn_speed, delta)
		_yaw_speed = 0.0
	else:
		_steer(wish, delta)


## Xoay thân bằng lò xo tắt dần tới hạn: bắt đầu ngay ở tick đầu, tới nơi êm, càng chạy nhanh càng cua rộng.
func _steer(wish: Vector3, delta: float) -> void:
	var gap := angle_difference(rotation.y, atan2(-wish.x, -wish.z)) if wish != Vector3.ZERO else 0.0
	var speed_share := clampf(inverse_lerp(def.run_speed, def.sprint_speed, ground_speed()), 0.0, 1.0)
	var sharp := lerpf(motion.turn_sharpness, motion.turn_sharpness_sprint, speed_share)
	_yaw_speed += (gap * sharp * sharp - 2.0 * sharp * _yaw_speed) * delta
	_yaw_speed = clampf(_yaw_speed, -motion.turn_rate_max, motion.turn_rate_max)
	rotation.y = wrapf(rotation.y + _yaw_speed * delta, -PI, PI)


func _accelerate(target: Vector3, amount: float) -> void:
	var flat := Vector2(velocity.x, velocity.z).move_toward(Vector2(target.x, target.z), amount)
	velocity.x = flat.x
	velocity.z = flat.y


func _fall(factor: float, delta: float) -> void:
	var pull := get_gravity().y * def.gravity_scale * factor
	velocity.y = maxf(velocity.y + pull * delta, -FALL_SPEED_MAX)


func _face(direction: Vector3, rate: float, delta: float) -> void:
	if direction != Vector3.ZERO:
		_turn_to(atan2(-direction.x, -direction.z), rate, delta)


func _turn_to(yaw: float, rate: float, delta: float) -> void:
	rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-rate * delta))


func _move(delta: float) -> void:
	var grounded := is_on_floor() and mode != Mode.AIR
	var motion := velocity * delta
	var step := StepClimber.find(self, motion, STEP_HEIGHT) if grounded else Vector3.ZERO
	if step != Vector3.ZERO:
		# Đặt thẳng lên bậc thay cho move_and_slide, nếu không mặt bậc sẽ nuốt mất tốc độ.
		global_position += step
		avatar.absorb_step(step - motion)
		return
	var before := global_position
	move_and_slide()
	if grounded and is_on_floor():
		# Phần chênh cao mà độ dốc không giải thích được chính là vừa bước xuống một bậc.
		var moved := global_position - before
		var slope_part := Vector2(moved.x, moved.z).length() * tan(get_floor_angle()) + 0.02
		if absf(moved.y) > slope_part:
			avatar.absorb_step(Vector3.UP * moved.y)


func _has_ground() -> bool:
	return _world != null and _world.has_method(&"height_at")


## Chân thấp hơn bề mặt địa hình bao nhiêu mét; âm nghĩa là đang ở trên mặt đất.
func _depth_underground() -> float:
	return _world.height_at(global_position.x, global_position.z) - global_position.y if _has_ground() else -INF


func _recover_if_lost() -> void:
	if global_position.y >= VOID_Y and _depth_underground() < LOST_DEPTH:
		return
	var target := _safe_position
	if _has_ground():
		target.y = maxf(target.y, _world.height_at(target.x, target.z))
	global_position = target + Vector3.UP * 0.2
	velocity = Vector3.ZERO
	if mode != Mode.DEAD:
		_enter(Mode.AIR)
	reset_physics_interpolation()
	if is_local:
		Events.notice.emit("Các vị thần kéo bạn trở lại mặt đất")
