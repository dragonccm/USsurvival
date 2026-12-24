class_name CameraRig
extends Node3D
## Camera góc nhìn thứ ba. Đặt top_level nên không xoay theo thân nhân vật.
## Chạy trong _process và đọc vị trí đã nội suy, nên mượt dù vật lý chỉ 60 tick.

const PIVOT_HEIGHT := 1.55
const PITCH_MIN := deg_to_rad(-68.0) ## nhìn xuống
const PITCH_MAX := deg_to_rad(38.0) ## nhìn lên
const SHOULDER := 0.50
const DISTANCE_MIN := 1.8
const DISTANCE_MAX := 7.0
const ZOOM_STEP := 0.45
const PROBE_RADIUS := 0.18
const HIDE_DISTANCE := 0.75 ## gần hơn mức này thì camera lọt vào đầu nhân vật
const WATER_CLEARANCE := 0.3
const FOV_BASE := 64.0
const FOV_SPRINT := 70.0
const FOV_AIM := 50.0
const AIM_PULL := -1.6 ## m, ghé sát vai khi giương cung
const FOLLOW_RATE_Y := 9.0 ## chậm hơn để bậc thềm và địa hình gồ ghề không làm rung hình
const TELEPORT := 8.0
const DIP_SPRING := 130.0
const DIP_DAMPING := 17.0
const DIP_MAX := 0.16
const BANK_MAX := deg_to_rad(1.1)
const SHAKE_ANGLE := deg_to_rad(1.1) ## góc lệch lớn nhất khi rung hết cỡ
const SHAKE_DECAY := 2.6
const SHAKE_SPEED := 26.0

var yaw := 0.0
var pitch := deg_to_rad(-13.0) ## chân trời nằm ở một phần ba trên khung hình

var _player: Player
var _pivot := Vector3.ZERO
var _wanted_distance := 4.4
var _zoom_distance := 4.4
var _distance := 4.4
var _shake := 0.0
var _shake_time := 0.0
var _dip := 0.0 ## m, camera trĩu xuống khi chạm đất
var _dip_speed := 0.0
var _bank := 0.0
var _side_speed := 0.0
var _noise := FastNoiseLite.new()
var _query := PhysicsShapeQueryParameters3D.new()

@onready var camera: Camera3D = $Camera


func _ready() -> void:
	var probe := SphereShape3D.new()
	probe.radius = PROBE_RADIUS
	_query.shape = probe
	_query.collision_mask = 1
	_noise.frequency = 0.35


func follow(player: Player) -> void:
	_player = player
	_pivot = _wanted_pivot()


func orbit(radians: Vector2) -> void:
	yaw = wrapf(yaw - radians.x, -PI, PI)
	pitch = clampf(pitch - radians.y, PITCH_MIN, PITCH_MAX)


func zoom(steps: float) -> void:
	_wanted_distance = clampf(_wanted_distance + steps * ZOOM_STEP, DISTANCE_MIN, DISTANCE_MAX)


## strength 0..1. Lấy mức lớn nhất thay vì cộng dồn để đánh trúng cả bầy cũng không loạn hình.
func shake(strength: float) -> void:
	_shake = maxf(_shake, strength * LocalInput.camera_shake)


## Trĩu xuống theo lực chạm đất. Tắt cùng với rung camera.
func dip(fall_speed: float) -> void:
	_dip_speed -= clampf(fall_speed * _player.motion.camera_land_dip, 0.0, DIP_MAX) * 22.0 * LocalInput.camera_shake


func _process(delta: float) -> void:
	delta = minf(delta, 0.05) # khựng hình một nhịp thì lò xo không được nổ
	_follow_pivot(delta)
	var facing := Basis.from_euler(Vector3(pitch, yaw, 0.0))
	var aiming := _player.quiver.is_drawing()
	var pull := AIM_PULL if aiming else (_player.motion.camera_sprint_pull if _player.is_sprinting() else 0.0)
	_zoom_distance = lerpf(_zoom_distance, maxf(_wanted_distance + pull, DISTANCE_MIN), _blend(6.0, delta))
	var pivot := _pivot + Vector3.UP * _dip
	var offset := facing * Vector3(SHOULDER, 0.0, _zoom_distance)
	var reach := _free_distance(offset)
	# Co lại tức thì để không nhìn xuyên tường, giãn ra từ từ để không giật.
	_distance = reach if reach < _distance else lerpf(_distance, reach, _blend(6.0, delta))
	var eye := pivot + offset.normalized() * _distance
	eye.y = maxf(eye.y, _player.water_level_at(eye) + WATER_CLEARANCE)
	global_transform = Transform3D(facing * Basis(Vector3.BACK, _lean_into_turn(facing, delta)) * _shake_basis(delta), eye)

	_player.avatar.visible = _distance > HIDE_DISTANCE
	var fov := FOV_AIM if aiming else (FOV_SPRINT if _player.is_sprinting() else FOV_BASE)
	camera.fov = lerpf(camera.fov, fov, _blend(5.0, delta))


## Nghiêng rất nhẹ theo gia tốc ngang so với khung hình.
func _lean_into_turn(facing: Basis, delta: float) -> float:
	var side := _player.velocity.dot(facing.x)
	var rush := clampf((side - _side_speed) * 6.0, -30.0, 30.0) # chênh với bản trễ của chính nó: êm hơn đạo hàm
	_side_speed = lerpf(_side_speed, side, _blend(6.0, delta))
	var wanted := clampf(-deg_to_rad(rush * _player.motion.camera_bank), -BANK_MAX, BANK_MAX) * LocalInput.camera_shake
	_bank = lerpf(_bank, wanted, _blend(5.0, delta))
	return _bank


## Chỉ xoay rất nhẹ, không dời mắt camera: vừa đỡ chóng mặt vừa không lọt vào tường.
func _shake_basis(delta: float) -> Basis:
	if _shake <= 0.0:
		return Basis.IDENTITY
	_shake = maxf(_shake - SHAKE_DECAY * _shake * delta - 0.05 * delta, 0.0)
	_shake_time += delta * SHAKE_SPEED
	var swing := SHAKE_ANGLE * _shake
	return Basis.from_euler(Vector3(
		_noise.get_noise_2d(_shake_time, 0.0), _noise.get_noise_2d(_shake_time, 50.0),
		_noise.get_noise_2d(_shake_time, 100.0) * 0.7) * swing)


func _follow_pivot(delta: float) -> void:
	var wanted := _wanted_pivot()
	if _pivot.distance_to(wanted) > TELEPORT:
		_pivot = wanted
		return
	var rate := _player.motion.camera_follow
	_pivot.x = lerpf(_pivot.x, wanted.x, _blend(rate, delta))
	_pivot.z = lerpf(_pivot.z, wanted.z, _blend(rate, delta))
	_dip_speed += (-_dip * DIP_SPRING - _dip_speed * DIP_DAMPING) * delta
	_dip = clampf(_dip + _dip_speed * delta, -DIP_MAX, DIP_MAX)
	_pivot.y = lerpf(_pivot.y, wanted.y, _blend(FOLLOW_RATE_Y, delta))


func _wanted_pivot() -> Vector3:
	return _player.get_global_transform_interpolated().origin + Vector3.UP * PIVOT_HEIGHT


func _free_distance(offset: Vector3) -> float:
	_query.transform = Transform3D(Basis.IDENTITY, _pivot)
	_query.motion = offset
	return offset.length() * get_world_3d().direct_space_state.cast_motion(_query)[0]


## Hệ số nội suy không phụ thuộc FPS.
static func _blend(rate: float, delta: float) -> float:
	return 1.0 - exp(-rate * delta)
