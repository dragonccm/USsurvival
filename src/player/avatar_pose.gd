class_name AvatarPose
extends SkeletonModifier3D
## Lớp chuyển động sống phủ lên clip: thở, nghiêng theo đà, đầu nhìn theo tâm ngắm, giật mình khi trúng đòn, áo choàng trễ theo thân.
## Góc viết theo trục của model: X âm = cúi tới trước, Y dương = quay trái, Z âm = nghiêng sang phải.

const HEAD_SHARE := {&"chest": 0.22, &"neck": 0.33, &"head": 0.45}
const LOOK_BEHIND := deg_to_rad(125.0) ## tâm ngắm ở sau lưng thì thôi, không ngoái cổ
const FLINCH_SPRING := 190.0
const FLINCH_DAMPING := 15.0
const CAPE_SPRING := 85.0
const CAPE_DAMPING := 6.5
const HEM_SPRING := 60.0
const HEM_DAMPING := 5.0
const STEADY := 0.85 ## phần hướng hông của đòn đánh được giữ lại khi đôi chân đang đi hướng khác
const TWIST_MAX := deg_to_rad(62.0) ## eo người thật chỉ vặn được chừng này

var lean := Vector2.ZERO ## độ: x = cúi tới, y = nghiêng sang phải
var steady := Quaternion.IDENTITY ## hướng hông mà động tác tay được dựng theo
var steady_weight := 0.0
var exertion := 0.0 ## 0 thở đều, 1 thở dốc
var aim := 0.0 ## radian: ngả cả thân trên theo tầm ngắm lúc giương cung
var life := 1.0 ## 0 = đã gục, ngừng thở

var _feel: MotionFeel
var _bones: Dictionary[StringName, int] = {}
var _look := Vector2.ZERO ## radian: yaw, pitch
var _breath := 0.0
var _flinch := Vector3.ZERO
var _flinch_speed := Vector3.ZERO
var _cape := Vector2.ZERO ## độ: x = bay ra sau, y = dạt ngang
var _cape_speed := Vector2.ZERO
var _hem := Vector2.ZERO
var _hem_speed := Vector2.ZERO


func setup(feel: MotionFeel, skeleton: Skeleton3D) -> void:
	_feel = feel
	for bone: StringName in [&"hips", &"spine", &"chest", &"neck", &"head", &"cape_1", &"cape_2", &"shoulder_l", &"shoulder_r"]:
		_bones[bone] = skeleton.find_bone(bone)


## Gọi mỗi tick vật lý. yaw/pitch = tâm ngắm so với thân; attention = mức chú ý 0..1.
func tick(look: Vector2, attention: float, accel: Vector3, turn_rate: float, delta: float) -> void:
	var target := Vector2.ZERO
	if absf(look.x) < LOOK_BEHIND:
		target.x = clampf(look.x, -deg_to_rad(_feel.look_yaw_max), deg_to_rad(_feel.look_yaw_max))
		target.y = clampf(look.y, -deg_to_rad(_feel.look_pitch_max), deg_to_rad(_feel.look_pitch_max))
	_look = _look.lerp(target * attention, 1.0 - exp(-_feel.look_rate * delta))
	_breath = fmod(_breath + delta * TAU * lerpf(0.24, 0.62, exertion), TAU)

	_flinch_speed += (-_flinch * FLINCH_SPRING - _flinch_speed * FLINCH_DAMPING) * delta
	_flinch += _flinch_speed * delta

	var pull := Vector2(-accel.z * _feel.cape_accel + absf(turn_rate) * 1.5, turn_rate * _feel.cape_turn)
	pull = Vector2(clampf(pull.x, -0.15 * _feel.cape_max, _feel.cape_max), clampf(pull.y, -_feel.cape_max, _feel.cape_max))
	_cape_speed += ((pull - _cape) * CAPE_SPRING - _cape_speed * CAPE_DAMPING) * delta
	_cape += _cape_speed * delta
	# Gấu áo đuổi theo vai áo nên luôn trễ một nhịp.
	_hem_speed += ((_cape - _hem) * HEM_SPRING - _hem_speed * HEM_DAMPING) * delta
	_hem += _hem_speed * delta


## push = hướng bị đẩy theo trục của model, dài 0..1.
func flinch(push: Vector3) -> void:
	_flinch_speed += Vector3(push.z, push.x * 0.6, -push.x) * _feel.flinch_kick


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if steady_weight > 0.01:
		var now := skeleton.get_bone_global_pose(_bones[&"hips"]).basis.get_rotation_quaternion()
		var fix := steady * now.inverse()
		var share := steady_weight * STEADY
		var angle := fix.get_angle() if fix.w >= 0.0 else TAU - fix.get_angle()
		if angle * share > TWIST_MAX:
			share = TWIST_MAX / angle
		fix = Quaternion.IDENTITY.slerp(fix, share)
		var half := Quaternion.IDENTITY.slerp(fix, 0.5)
		_turn(skeleton, &"spine", half)
		_turn(skeleton, &"chest", half)

	if absf(aim) > 0.002:
		for bone: StringName in [&"spine", &"chest"]:
			_turn(skeleton, bone, Quaternion(Vector3.RIGHT, aim * 0.5))

	var breath := sin(_breath) * deg_to_rad(_feel.breath_angle) * lerpf(1.0, _feel.breath_tired, exertion) * life
	var bow := deg_to_rad(-lean.x)
	var tilt := deg_to_rad(-lean.y)
	_turn(skeleton, &"spine", Quaternion.from_euler(Vector3(bow * 0.6 + _flinch.x * 0.5, _flinch.y * 0.5, tilt * 0.6 + _flinch.z * 0.5)))
	_turn(skeleton, &"chest", Quaternion.from_euler(Vector3(bow * 0.4 + _flinch.x * 0.5 + breath, _flinch.y * 0.5, tilt * 0.4 + _flinch.z * 0.5)))
	for side: StringName in [&"shoulder_l", &"shoulder_r"]:
		_turn(skeleton, side, Quaternion(Vector3.FORWARD, breath * (1.0 if side == &"shoulder_l" else -1.0)))
	for bone: StringName in HEAD_SHARE:
		var share: float = HEAD_SHARE[bone]
		# Đầu giữ tầm mắt ngang: bù lại phần lưng vừa cúi và nhịp thở.
		var level := 0.0 if bone == &"chest" else 0.5
		_turn(skeleton, bone, Quaternion(Vector3.UP, _look.x * share)
			* Quaternion.from_euler(Vector3(_look.y * share - (bow + breath) * level, 0.0, -tilt * level)))
	_turn(skeleton, &"cape_1", _swing(_cape))
	_turn(skeleton, &"cape_2", _swing((_hem - _cape) * 1.1))


static func _swing(degrees: Vector2) -> Quaternion:
	return Quaternion.from_euler(Vector3(deg_to_rad(-degrees.x), 0.0, deg_to_rad(degrees.y)))


## Xoay thêm một xương quanh khớp của nó, theo trục của model.
func _turn(skeleton: Skeleton3D, bone: StringName, extra: Quaternion) -> void:
	var index := _bones[bone]
	var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(index)).basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(index, (parent.inverse() * extra * parent * skeleton.get_bone_pose_rotation(index)).normalized())
