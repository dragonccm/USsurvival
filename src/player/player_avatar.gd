class_name PlayerAvatar
extends Node3D
## Phần nhìn thấy của nhân vật: model, hoạt ảnh, vũ khí. Không quyết định luật chơi.

const STEP_RECOVER_RATE := 13.0
const SPEED_SMOOTHING := 18.0
const ACCEL_SMOOTHING := 11.0
const ACCEL_MAX := 30.0 ## m/s²; hất văng hay dịch chuyển không được bẻ gãy lưng
const LOOPED: Array[StringName] = [&"idle", &"turn_l", &"turn_r", &"fall", &"swim", &"swim_idle", &"block", &"bow_aim"]
## Tư thế mà đầu được tự do nhìn quanh và thân được nghiêng theo đà.
const UPRIGHT: Array[StringName] = [&"ground", &"jump", &"fall", &"land"]
const BUSY_LOOK := 0.35 ## đang vung rìu thì đầu theo đòn là chính
## Gậy dài 2 m quét qua đầu và chân nếu cầm tay lúc chạy, nên đeo chéo sau lưng, luồn dưới áo choàng.
const STAFF_ON_BACK := Vector3(-0.05, 0.07, 0.165)
const STAFF_TILT := Vector3(0.05, 0.0, 0.62)
const MEAL_SCALE := 0.7
const RUNNING := {&"attack_3": &"attack_3_run"} ## nhát cần cả đôi chân thì khi đang chạy dùng bản khác
const CHOPS: Array[StringName] = [&"chop", &"chop_2", &"chop_3"] ## bổ vào thân cây, theo nhịp của từng nhát trong chuỗi
const WHOLE: Array[StringName] = [&"parry", &"gather", &"use", &"dig", &"mine", &"bow_shoot"] ## động tác có cả phần chân khi đứng yên
const REACH_DONE := 0.55 ## giây tay đã chạm tới đồ, sau đó chỉ còn đứng lên
const MOVING_SPEED := 1.0 ## nhanh hơn mức này thì chân phải theo dáng chạy, không theo tiếp đất hay đòn đánh

@export var model: PackedScene
@export var axe: PackedScene
@export var staff: PackedScene
@export var shield: PackedScene

## model -> bước chân đo được; đo mất vài chục ms nên chỉ làm một lần cho mọi người chơi.
static var _strides: Dictionary[String, Dictionary] = {}

var animation: AvatarAnimation
var pose: AvatarPose

var held: WeaponDef ## đồ đang cầm
var bow_draw := 0.0 ## 0..1, Quiver ghi: dây cung căng tới đâu

var _wardrobe := Wardrobe.new() ## model đồ nghề và đồ mặc
var _left_hand: BoneAttachment3D
var _right_hand: BoneAttachment3D
var _meal: Node3D ## món đang cầm ăn, thay chỗ cây rìu
var _meal_left := 0.0
var _meal_length := 0.0

var _feel: MotionFeel
var _velocity := Vector2.ZERO ## cục bộ (phải, trước), đã làm mượt
var _last_velocity := Vector3.ZERO
var _last_yaw := 0.0
var _accel := Vector3.ZERO ## theo trục của thân
var _turn_rate := 0.0
var _still := 0.0
var _exertion := 0.0
var _step_offset := Vector3.ZERO ## theo hướng thế giới
var _land_left := 0.0
var _land_length := 0.0
var _waking := 0.0
var _wake_length := 0.0


func setup(def: CharacterDef, feel: MotionFeel) -> void:
	_feel = feel
	var body := model.instantiate()
	add_child(body)
	var skeleton: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	var anim: AnimationPlayer = body.find_children("*", "AnimationPlayer", true, false)[0]
	for clip in LOOPED + AvatarAnimation.GAITS: # glTF không lưu được cờ lặp
		anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_right_hand = _hold(skeleton, "hand_r", axe)
	_left_hand = _hold(skeleton, "hand_l", shield)
	_hold(skeleton, "chest", staff, Transform3D(Basis.from_euler(STAFF_TILT), STAFF_ON_BACK))
	add_child(_wardrobe)
	_wardrobe.setup(skeleton, _right_hand, _left_hand)

	var feet := _bones_named(skeleton, "foot")
	if not _strides.has(model.resource_path):
		var measured: Dictionary[StringName, Vector2] = {}
		for gait in AvatarAnimation.GAITS:
			measured[gait] = GaitMeter.ground_velocity(anim, skeleton, gait, feet, Vector2(0, def.walk_speed))
		_strides[model.resource_path] = measured
	var strides: Dictionary[StringName, Vector2] = _strides[model.resource_path]
	_meal_length = anim.get_animation(&"eat").length
	_land_length = anim.get_animation(&"land").length
	_wake_length = anim.get_animation(&"wake").length

	var upper: Array[NodePath] = []
	var lower: Array[NodePath] = []
	_split_tracks(anim.get_animation(&"attack"), skeleton, feet, upper, lower)
	var hips := NodePath("%s:hips" % anim.get_node(anim.root_node).get_path_to(skeleton))
	animation = AvatarAnimation.new(anim, upper, lower, hips, strides, def.dodge_time)
	pose = AvatarPose.new()
	pose.name = "Pose"
	skeleton.add_child(pose)
	pose.setup(feel, skeleton)


## Gọi mỗi tick vật lý: vị trí được nội suy cùng thân, sửa trong _process sẽ bị giật.
## look = tâm ngắm so với hướng thân (yaw, pitch); tired = 0..1.
func tick(velocity: Vector3, wants_move: bool, look: Vector2, tired: float, delta: float) -> void:
	var body := get_parent_node_3d()
	var to_local := body.global_basis.inverse()
	_step_offset *= exp(-STEP_RECOVER_RATE * delta)
	position = to_local * _step_offset
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var ground_speed := flat.length()
	var local := to_local * flat
	_velocity = _velocity.lerp(Vector2(local.x, -local.z), 1.0 - exp(-SPEED_SMOOTHING * delta))
	_feel_motion(flat, body.global_rotation.y, to_local, delta)
	animation.set_ground_velocity(_velocity, _turn_rate, _feel.pivot_rate, delta)
	_live(ground_speed, wants_move, look, tired, delta)
	animation.tick(delta, not wants_move)
	if wants_move and ground_speed > MOVING_SPEED: # bước lao tới của nhát chém không tính là đang đi
		animation.release_legs()
		animation.release_arms()
	if is_waking():
		_waking -= delta
		if _waking <= 0.0 or wants_move or animation.is_acting() or animation.is_guarding():
			_waking = 0.0
			animation.play(&"ground")
	_meal_left -= delta
	if _meal_left <= 0.0 or is_down():
		_drop_meal()
	if animation.pose == &"land":
		_land_left -= delta
		if _land_left <= 0.0 or ground_speed > MOVING_SPEED:
			animation.play(&"ground")


func _feel_motion(flat: Vector3, yaw: float, to_local: Basis, delta: float) -> void:
	var rush := (to_local * ((flat - _last_velocity) / delta)).limit_length(ACCEL_MAX)
	_accel = _accel.lerp(rush, 1.0 - exp(-ACCEL_SMOOTHING * delta))
	_turn_rate = lerpf(_turn_rate, angle_difference(_last_yaw, yaw) / delta, 1.0 - exp(-ACCEL_SMOOTHING * 1.5 * delta))
	_last_velocity = flat
	_last_yaw = yaw


## Nghiêng theo đà, đầu theo tâm ngắm, thở, và đứng lâu thì cựa mình.
func _live(ground_speed: float, wants_move: bool, look: Vector2, tired: float, delta: float) -> void:
	var upright := UPRIGHT.has(animation.pose)
	var want := Vector2(-_accel.z, _accel.x) * _feel.lean_per_accel if upright else Vector2.ZERO
	pose.lean = pose.lean.lerp(want.limit_length(_feel.lean_max) * (1.0 - _feel.lean_whole_body), 1.0 - exp(-_feel.lean_rate * delta))
	var whole := pose.lean * _feel.lean_whole_body / (1.0 - _feel.lean_whole_body)
	rotation = Vector3(deg_to_rad(-whole.x), 0.0, deg_to_rad(-whole.y))

	var acting := animation.is_acting()
	var attention := (BUSY_LOOK if acting else 1.0) if upright and not is_eating() else 0.0
	_exertion = lerpf(_exertion, tired, 1.0 - exp(-1.5 * delta))
	pose.exertion = _exertion
	pose.life = move_toward(pose.life, 0.0 if is_down() else 1.0, delta * 1.5)
	var heading := animation.upper_heading()
	pose.steady = heading[0]
	pose.steady_weight = heading[1] if upright else 0.0
	var aiming := animation.is_guarding() and held != null and held.style == WeaponDef.Style.BOW
	pose.aim = lerpf(pose.aim, clampf(look.y, -0.9, 0.8) if aiming else 0.0, 1.0 - exp(-14.0 * delta))
	if aiming:
		look.y = 0.0 # cả lưng đã ngả theo, đầu khỏi ngẩng thêm
	pose.tick(look, attention, _accel, _turn_rate, delta)

	var resting := (animation.pose == &"ground" and not wants_move and ground_speed < 0.1 and not acting
		and not is_eating() and not animation.is_guarding() and absf(_turn_rate) < 0.2)
	_still = _still + delta if resting else 0.0
	if _still > _feel.fidget_after:
		_still = 0.0
		animation.fidget()
	elif not resting:
		animation.stop_fidget()


func wield(weapon: WeaponDef) -> void:
	held = weapon
	_drop_meal()
	_wardrobe.wield(weapon)
	animation.set_guard_clip(&"bow_aim" if weapon.style == WeaponDef.Style.BOW else &"block")


func wear(worn: Dictionary[StringName, StringName]) -> void:
	_wardrobe.wear(worn)


## push = hướng bị đẩy trong thế giới, dài 0..1.
func flinch(push: Vector3) -> void:
	pose.flinch(global_basis.inverse() * push)


## Vừa được đặt sang chỗ khác: quên đà cũ.
func settle() -> void:
	_last_velocity = Vector3.ZERO
	_last_yaw = get_parent_node_3d().global_rotation.y


## settle = giây mà luật chơi cho làm việc khác; từ đó về sau chỉ còn thu thế.
func swing(clip: StringName, standing: bool, settle := INF) -> void:
	_drop_meal()
	animation.act(clip if standing else RUNNING.get(clip, clip), standing, settle)


## Đỡ chuẩn, trúng đòn, niệm phép...: thân trên, thêm đôi chân nếu đang đứng và clip có diễn chân.
func act(clip: StringName, settle := INF) -> void:
	_drop_meal()
	animation.act(clip, WHOLE.has(clip) and animation.pose == &"ground" and _velocity.length() < MOVING_SPEED, settle)


## Vừa dùng một vật: nhặt đồ thì cúi vơ, còn lại thì với tay chạm. Tay đang bận thì thôi, việc vẫn xong.
func reach(thing: Node3D) -> void:
	if animation.pose == &"ground" and not animation.is_acting() and not animation.is_guarding():
		act(&"gather" if thing is Pickup else &"use", REACH_DONE)


func is_down() -> bool:
	return animation.pose == &"death" or animation.pose == &"death_back"


## Sống lại bên bếp: nằm rồi ngồi dậy. Không khoá điều khiển, bấm đi là đứng lên ngay.
func wake() -> void:
	_waking = _wake_length
	animation.play(&"wake")


func is_waking() -> bool:
	return _waking > 0.0 and animation.pose == &"wake" # dáng khác đã thế chỗ thì thôi thức dậy


func eat(food: FoodDef) -> void:
	act(&"eat")
	_wardrobe.lay_down(true)
	_meal_left = _meal_length
	_meal = (load(Pickup.model_path(food.id)) as PackedScene).instantiate()
	_meal.scale = Vector3.ONE * MEAL_SCALE
	_right_hand.add_child(_meal)


func is_eating() -> bool:
	return _meal != null


## Bỏ dở động tác tay, kể cả món đang cầm.
func cancel_actions() -> void:
	_drop_meal()
	animation.cancel_actions()


func _drop_meal() -> void:
	if _meal:
		_meal.queue_free()
		_meal = null
		_wardrobe.lay_down(false)


func left_hand_position() -> Vector3:
	return _left_hand.global_position


func land(ground_speed: float) -> void:
	if is_waking():
		return
	_land_left = _land_length
	animation.play(&"ground" if ground_speed > MOVING_SPEED else &"land")


## Thân vật lý vừa nhảy sang một bậc: giữ hình ở chỗ cũ rồi trượt theo.
func absorb_step(jump: Vector3) -> void:
	_step_offset = (_step_offset - jump).limit_length(0.5)


func _hold(skeleton: Skeleton3D, bone: String, item: PackedScene, offset := Transform3D.IDENTITY) -> BoneAttachment3D:
	var grip := BoneAttachment3D.new()
	grip.name = "Grip_" + bone
	skeleton.add_child(grip)
	grip.bone_name = bone
	var held: Node3D = item.instantiate()
	held.transform = offset
	grip.add_child(held)
	return grip


static func _bones_named(skeleton: Skeleton3D, part: String) -> Array[int]:
	var found: Array[int] = []
	for i in skeleton.get_bone_count():
		if skeleton.get_bone_name(i).to_lower().contains(part):
			found.append(i)
	return found


## Thân dưới = bàn chân, ngón chân và mọi xương tổ tiên của chúng (kể cả hông); còn lại là thân trên.
static func _split_tracks(clip: Animation, skeleton: Skeleton3D, feet: Array[int],
		upper: Array[NodePath], lower: Array[NodePath]) -> void:
	var legs := {}
	for foot in feet:
		for toe in skeleton.get_bone_children(foot):
			legs[toe] = true
		var bone := foot
		while bone >= 0:
			legs[bone] = true
			bone = skeleton.get_bone_parent(bone)
	for bone in _bones_named(skeleton, "skirt"): # vạt áo phải đi theo đùi, nếu không vừa chạy vừa chém sẽ bị xuyên
		legs[bone] = true
	for i in clip.get_track_count():
		var path := clip.track_get_path(i)
		var list := lower if legs.has(skeleton.find_bone(path.get_concatenated_subnames())) else upper
		if not list.has(path):
			list.append(path)
