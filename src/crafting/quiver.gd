class_name Quiver
extends Node3D
## Bắn cung: giương, buông, và những mũi tên người chơi đã bắn. Tên cắm lại thì tới gần là rút về được.

signal loosed(power: float)

const POOL := 12
const QUICK := 0.55 ## bấm chuột trái mà không ngắm: tự giương tới mức này rồi buông
const LEAST := 0.3 ## căng ít hơn thì chưa buông được
const HOLD_COST := 5.0 ## thể lực mỗi giây khi giữ dây căng hết cỡ
const REST := 0.32 ## giây giữa hai phát
const SPREAD := 0.035 ## radian lệch khi căng nửa vời
const DAMAGE_FLOOR := 0.35

var world: Node
var drawn := 0.0 ## 0..1

var _player: Player
var _arrows: Array[HuntingArrow] = []
var _ground: GroundMap
var _rest := 0.0
var _snap := false ## đang giương cho phát bắn nhanh
var _press := false
var _raised := false


func setup(player: Player) -> void:
	_player = player
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func press() -> void:
	_press = true


func is_drawing() -> bool:
	return _raised


func lower() -> void:
	_raised = false
	_snap = false
	_press = false
	drawn = 0.0
	_player.avatar.bow_draw = 0.0


## want = đang giữ chuột phải; able = tay chân rảnh để giương.
func tick(want: bool, able: bool, delta: float) -> void:
	_rest = maxf(_rest - delta, 0.0)
	if _press and able and not want and not _snap:
		_snap = _has_arrow()
	if not able or not (want or _snap):
		if _raised or drawn > 0.0:
			lower()
		_press = false
		return
	_raised = true
	if _rest <= 0.0 and _player.state.count_of(_player.weapon.ammo) > 0:
		drawn = minf(drawn + delta / _player.weapon.draw_time, 1.0)
	if drawn >= 1.0 and not _player.state.drain_stamina(HOLD_COST * delta):
		_loose() # mỏi tay thì dây tự tuột
	elif _snap and drawn >= QUICK:
		_snap = false
		_loose()
	elif _press and want and _rest <= 0.0 and not (drawn > 0.0 and drawn < LEAST):
		_press = false
		if drawn >= LEAST:
			_loose()
		else:
			_has_arrow()
	_player.avatar.bow_draw = drawn


func _has_arrow() -> bool:
	if _player.state.count_of(_player.weapon.ammo) > 0:
		return true
	_press = false
	if _player.is_local:
		Events.notice.emit("Hết tên. Bấm C để vót thêm: 3 gỗ, 2 đá, 2 sợi cây")
	return false


func _loose() -> void:
	var bow := _player.weapon
	var power := drawn
	drawn = 0.0
	_press = false
	_rest = REST
	var cost: Dictionary[StringName, int] = {bow.ammo: 1}
	if not _player.state.try_pay(cost):
		return
	_player.state.try_spend_stamina(minf(bow.stamina_cost, _player.state.stamina))
	var from := _player.hand_point()
	var hit := HitInfo.create(_player, _player.faction, bow.damage.duplicate(), bow.stagger * power)
	hit.scaled(lerpf(DAMAGE_FLOOR, 1.0, power))
	hit.origin = from
	hit.knockback = bow.knockback
	hit.is_projectile = true
	var arrow := _acquire()
	arrow.launch(from, _velocity(from, bow.arrow_speed * lerpf(0.55, 1.0, power), power), hit)
	_player.avatar.act(&"bow_shoot")
	_player.shake(0.10 + 0.12 * power)
	loosed.emit(power)


## Bay trúng chỗ tâm ngắm chỉ vào, đã bù độ rơi; căng chưa tới thì tay run.
func _velocity(from: Vector3, speed: float, power: float) -> Vector3:
	var aim := _player.aim()
	var point := from + (aim.direction as Vector3) * Player.AIM_RANGE
	var query := PhysicsRayQueryParameters3D.create(from, point, Player.AIM_MASK, [_player.get_rid()])
	var seen := get_world_3d().direct_space_state.intersect_ray(query)
	if seen:
		point = seen.position
	var time := from.distance_to(point) / speed
	var way := from.direction_to(point + Vector3.UP * 0.5 * Arrow.GRAVITY * time * time)
	var shake := SPREAD * (1.0 - power)
	return way.rotated(Vector3.UP, randf_range(-shake, shake)) * speed


func _acquire() -> HuntingArrow:
	for arrow in _arrows:
		if arrow.phase == Arrow.Phase.IDLE:
			return arrow
	if _arrows.size() < POOL:
		var made := HuntingArrow.new()
		add_child(made)
		_arrows.append(made)
		return made
	var oldest: HuntingArrow = _arrows.pop_front()
	_arrows.append(oldest)
	return oldest


func _physics_process(delta: float) -> void:
	if world == null:
		return
	for arrow in _arrows:
		if arrow.phase == Arrow.Phase.IDLE:
			continue
		if _ground == null:
			_ground = GroundMap.new(world)
		arrow.tick(delta, Vector3.ZERO, _ground)
		if arrow.can_be_taken(_player):
			arrow.retire()
			_player.state.add_to_satchel(_player.weapon.ammo if _player.weapon.ammo != &"" else &"arrow")
			if _player.is_local:
				Events.item_gained.emit(&"arrow", 1)
