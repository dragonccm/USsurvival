class_name CreatureMotor
extends RefCounted
## Di chuyển không cần navmesh: hướng muốn đi được bẻ quanh vật cản bằng vài tia, vị trí bám địa hình.
## steer() chạy theo nhịp quyết định, tick() chạy mỗi tick vật lý.

const SOLID_DISTANCE := 45.0 ## xa tâm hơn mức này thì khỏi chạy move_and_slide
const GRAVITY := 18.0
const ACCELERATION := 14.0
const BRAKING := 34.0
const SNAP := 0.5
const PROBE_HEIGHT := 0.6
const MAX_RISE := 1.0 ## tan của dốc tối đa
const MAX_DROP := 1.7 ## m, không tự nhảy vực
const TURNS: Array[float] = [0.0, 0.45, 0.9, 1.4, 2.0, 2.6] ## radian lệch khỏi hướng muốn đi
const SIDE_MEMORY := 1.2 ## giây giữ một phía khi men theo vật cản, để không lắc qua lại
const STUCK_WINDOW := 0.9
const DETOUR_TIME := 0.7

var turn_scale := 1.0
var speed_scale := 1.0
var stuck := 0 ## số lần liên tiếp muốn đi mà không nhích
var ground: GroundMap

var _body: CharacterBody3D
var _def: FoeDef
var _wish := Vector3.ZERO
var _wish_speed := 0.0
var _goal_distance := INF
var _steer := Vector3.ZERO
var _face := Vector3.ZERO
var _push := Vector3.ZERO
var _impulse := Vector3.ZERO
var _side := 1.0
var _side_left := 0.0
var _detour := Vector3.ZERO
var _detour_left := 0.0
var _window := 0.0
var _window_from := Vector3.ZERO
var _expected := 0.0
var _run_up := 0.0 ## tốc độ đáng ra đã đạt; nhờ nó mà lúc lấy đà và quay người không bị tính là kẹt
var _grounded := true
var _ray := PhysicsRayQueryParameters3D.new()


func _init(body: CharacterBody3D) -> void:
	_body = body
	_ray.collision_mask = Combat.WORLD_MASK


func reset(def: FoeDef, p_ground: GroundMap) -> void:
	_def = def
	ground = p_ground
	turn_scale = 1.0
	speed_scale = 1.0
	stuck = 0
	_side = 1.0 if randf() < 0.5 else -1.0
	_side_left = 0.0
	_detour_left = 0.0
	_push = Vector3.ZERO
	_impulse = Vector3.ZERO
	_window = 0.0
	_expected = 0.0
	_run_up = 0.0
	_window_from = _body.global_position
	_grounded = true
	_body.velocity = Vector3.ZERO
	halt()


func halt() -> void:
	_push = Vector3.ZERO # steer() tính lại khi còn sống; xác thì không được trôi nữa
	_wish = Vector3.ZERO
	_steer = Vector3.ZERO
	_wish_speed = 0.0
	_face = Vector3.ZERO


## Đi tới một điểm. Trả về true khi đã tới.
func go_to(point: Vector3, speed: float, stop := 0.4) -> bool:
	var to := _flat(point - _body.global_position)
	if to.length() <= stop:
		halt()
		return true
	_goal_distance = to.length()
	_face = Vector3.ZERO
	_wish_speed = speed
	_wish = to.normalized()
	if _steer == Vector3.ZERO:
		_steer = _wish
	return false


## Quay mặt khi đứng yên.
func face(direction: Vector3) -> void:
	_face = _flat(direction).normalized()


func forward() -> Vector3:
	return -_body.global_basis.z


func facing_error(point: Vector3) -> float:
	var to := _flat(point - _body.global_position)
	return forward().angle_to(to) if to.length() > 0.05 else 0.0


func shove(impulse: Vector3) -> void:
	var next := _flat(impulse).limit_length(9.0)
	# tick() trừ _impulse ra khỏi vận tốc nên phải cộng vào từ đầu; đà đang chạy ngược lại thì mất.
	var stride := _flat(_body.velocity) - _impulse
	var against := minf(stride.dot(next.normalized()), 0.0)
	stride -= next.normalized() * against
	_body.velocity = Vector3(stride.x + next.x, _body.velocity.y, stride.z + next.z)
	_impulse = next


func ground_speed() -> float:
	return Vector2(_body.velocity.x, _body.velocity.z).length()


## Chọn hướng thông thoáng gần hướng muốn đi nhất và cộng lực tách khỏi đồng loại.
func steer(neighbours: Array[Vector3], step: float) -> void:
	_push = _separation(neighbours)
	_side_left -= step
	_detour_left -= step
	if _wish_speed <= 0.0:
		return
	if _detour_left > 0.0:
		_steer = _detour if not _blocked(_detour, 0.9) else _wish
		return
	var reach := minf(1.0 + _wish_speed * 0.28, maxf(_goal_distance, 0.5))
	for turn in TURNS:
		for side: float in [_side, -_side]:
			var direction := _wish.rotated(Vector3.UP, turn * side)
			if not _blocked(direction, reach):
				if turn > 0.0 and (_side_left <= 0.0 or side == _side):
					_side = side
					_side_left = SIDE_MEMORY
				_steer = direction
				return
			if turn == 0.0:
				break
	_steer = Vector3.ZERO


func tick(delta: float, focus_distance: float) -> void:
	_turn(delta)
	var acceleration := maxf(ACCELERATION, _def.run_speed * 2.6)
	var speed := _wish_speed * speed_scale
	var target := Vector3.ZERO
	if _steer != Vector3.ZERO and speed > 0.0:
		# Chưa quay đủ thì đi chậm lại, tránh trượt ngang.
		target = _steer * speed * clampf(forward().dot(_steer), 0.1, 1.0)
	target += _push * speed_scale
	var flat := Vector2(_body.velocity.x, _body.velocity.z) - Vector2(_impulse.x, _impulse.z)
	_impulse *= exp(-5.0 * delta)
	flat = flat.move_toward(Vector2(target.x, target.z), (acceleration if speed > 0.0 else BRAKING) * delta)
	_body.velocity.x = flat.x + _impulse.x
	_body.velocity.z = flat.y + _impulse.z
	_run_up = move_toward(_run_up, target.length(), acceleration * delta) if speed > 0.0 else 0.0
	_watch_progress(_run_up, delta)

	var before := _body.global_position
	var solid := focus_distance < SOLID_DISTANCE
	# Đứng yên trên đất thì khỏi tính; đứng trên đá, sàn nhà thì vẫn phải hỏi vì chỗ đỡ có thể biến mất.
	var resting := _grounded and _body.velocity.x * _body.velocity.x + _body.velocity.z * _body.velocity.z < 0.0004
	if resting and before.y - ground.height(before.x, before.z) < SNAP:
		return
	if solid:
		_slide(delta)
	else:
		_body.velocity.y = 0.0
		_body.global_position += _body.velocity * delta
	_hold_to_ground(before, solid)


## Đặt thẳng tới một chỗ, không để nội suy kéo vệt qua bản đồ.
func teleport(point: Vector3) -> void:
	_body.global_position = Vector3(point.x, maxf(point.y, ground.height(point.x, point.z)), point.z)
	_body.velocity = Vector3.ZERO
	_window_from = _body.global_position
	_grounded = false
	stuck = 0
	_body.reset_physics_interpolation()


func _slide(delta: float) -> void:
	_body.velocity.y = 0.0 if _grounded else _body.velocity.y - GRAVITY * delta
	if _body.is_on_wall() and _wish_speed > 0.0:
		var step := StepClimber.find(_body, _flat(_body.velocity) * delta, 0.4)
		if step != Vector3.ZERO:
			_body.global_position += step
			return
	_body.move_and_slide()


## Ngoài vùng có va chạm đất, chính hàm độ cao là mặt đất; cùng một mặt nên qua lại không bị nảy.
func _hold_to_ground(before: Vector3, solid: bool) -> void:
	var at := _body.global_position
	var h := ground.height(at.x, at.z)
	if h < GroundMap.DEEP - 0.3 and h < ground.height(before.x, before.z):
		_body.global_position = before
		_body.velocity = Vector3.ZERO
		_impulse = Vector3.ZERO
		return
	if not solid: # is_on_floor() còn nhớ lần va chạm cuối: tin nó thì thú đi ngang giữa trời
		_body.global_position.y = h
		_grounded = true
		return
	var on_solid := _body.is_on_floor() and at.y > h
	if on_solid:
		_grounded = true
	elif at.y <= h or (_grounded and at.y - h < SNAP):
		_body.global_position.y = h
		_grounded = true
	else:
		_grounded = false


func _turn(delta: float) -> void:
	var direction := _face if _face != Vector3.ZERO else (_steer if _wish_speed > 0.0 else Vector3.ZERO)
	if direction != Vector3.ZERO:
		var yaw := atan2(-direction.x, -direction.z)
		_body.rotation.y = rotate_toward(_body.rotation.y, yaw, _def.turn_speed * turn_scale * speed_scale * delta)


func _watch_progress(speed: float, delta: float) -> void:
	_window += delta
	_expected += speed * delta
	if _window < STUCK_WINDOW:
		return
	var moved := _flat(_body.global_position - _window_from).length()
	if _expected > 0.5 and moved < _expected * 0.25:
		stuck += 1
		_side = -_side
		_side_left = SIDE_MEMORY
		_detour = _wish.rotated(Vector3.UP, _side * randf_range(1.6, 2.4))
		_detour_left = DETOUR_TIME
	elif moved > 0.5:
		stuck = 0
	_window = 0.0
	_expected = 0.0
	_window_from = _body.global_position


func _blocked(direction: Vector3, reach: float) -> bool:
	var at := _body.global_position
	var here := ground.height(at.x, at.z)
	var ahead := at + direction * reach
	var there := ground.height(ahead.x, ahead.z)
	var close := at + direction * minf(reach, 0.8)
	var near := ground.height(close.x, close.z)
	if (there < GroundMap.DEEP and there < here) or there - here > MAX_RISE * reach or here - there > MAX_DROP \
			or near - here > MAX_RISE * minf(reach, 0.8) + 0.1:
		return true
	# Hai tia song song hai bên vai: khe hẹp hơn thân thì không chui.
	var space := _body.get_world_3d().direct_space_state
	var shoulder := direction.cross(Vector3.UP) * _def.body_radius * 0.9
	var lift := Vector3.UP * PROBE_HEIGHT
	var travel := direction * (reach + _def.body_radius) + Vector3.UP * (there - here)
	for side: float in [1.0, -1.0]:
		_ray.from = at + lift + shoulder * side
		_ray.to = _ray.from + travel
		var hit := space.intersect_ray(_ray)
		if not hit.is_empty() and hit.normal.y < 0.7:
			return true
	return false


func _separation(neighbours: Array[Vector3]) -> Vector3:
	var push := Vector3.ZERO
	var room := _def.body_radius * 2.0 + 0.55
	for other in neighbours:
		var away := _flat(_body.global_position - other)
		var distance := away.length()
		if distance < room:
			var direction := away / distance if distance > 0.02 else Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
			push += direction * (1.0 - distance / room) * 4.0
	return push.limit_length(2.0)


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
