class_name AvatarAnimation
extends RefCounted
## Dựng AnimationTree bằng code và che các đường dẫn tham số khỏi phần còn lại.
##
## ground = đứng (idle, động tác nghỉ, bước xoay) <-> không gian trộn 2D theo vận tốc cục bộ
## (walk|run|sprint|walk_back|strafe cùng pha bước) ; transition chọn tư thế toàn thân ;
## trên đó là thế giơ khiên, rồi hai ô động tác A/B dùng xen kẽ để nhát sau hoà vào nhát trước ;
## chân và thân trên luôn là hai nhánh riêng để vừa chạy vừa vung rìu được.

## Vành đi bộ, xếp theo vòng tròn; RING[i] nằm cạnh RING[i + 1].
const RING: Array[StringName] = [
	&"walk", &"walk_fr", &"strafe_r", &"walk_br", &"walk_back", &"walk_bl", &"strafe_l", &"walk_fl"]
const GAITS: Array[StringName] = RING + [&"run", &"sprint"]
const POSES: Array[StringName] = [
	&"ground", &"jump", &"fall", &"land", &"dodge", &"swim", &"stagger", &"guard_break", &"death", &"death_back", &"wake"]
const XFADE := {
	&"ground": 0.16, &"jump": 0.08, &"fall": 0.22, &"land": 0.06, &"dodge": 0.07, &"swim": 0.28,
	&"stagger": 0.08, &"guard_break": 0.06, &"death": 0.12, &"death_back": 0.08, &"wake": 0.0,
}
const TIMED: Array[StringName] = [&"dodge", &"stagger", &"guard_break", &"swim"] ## clip có nhịp phát chỉnh được
const SLOTS: Array[StringName] = [&"a", &"b"]
const RISE_FADE := 0.08 ## cú lộn kết thúc sẵn ở sải chạy nên nối ngay, chờ lâu sẽ thấy khựng
const WAKE_FADE := 0.4 ## đang nằm mà bấm đi thì chống dậy vội, không bật thẳng thành dáng đứng
const FIDGETS: Array[StringName] = [&"idle_2", &"idle_3"]
## Cú xoay người trên không: chưa đặt chân xuống mà giao chân cho dáng chạy thì eo bị vặn ngược.
const AIRBORNE := {&"attack_3": 0.5}
const IDLE_FADE_SPEED := 1.2 ## m/s; dưới mức này trộn dần về đứng yên
const STEP_IN_RATE := 22.0 ## vào bước chân thì nhanh, thu chân về đứng thì từ tốn
const STEP_OUT_RATE := 13.0
const PIVOT_RATE := 10.0
const BLOCK_FADE := 14.0
const FADE_IN := 0.08
const FADE_LINK := 0.12 ## nối nhát sau vào nhát trước: đôi chân đổi chỗ xa hơn nên hoà lâu hơn
const FADE_OUT := 0.18

var pose := &"ground"

var _anim: AnimationPlayer
var _tree := AnimationTree.new()
var _transition := AnimationNodeTransition.new()
var _clips: Dictionary[StringName, AnimationNodeAnimation] = {} ## nhánh -> clip đang gắn
var _shots: Dictionary[StringName, AnimationNodeOneShot] = {}
var _fidget := AnimationNodeAnimation.new()
var _fidget_turn := 0
var _slot := 0
var _blocking := false
var _block := 0.0
var _guard_clip: StringName = &"block"
var _frozen := false
var _strides: Dictionary[StringName, Vector2] ## vận tốc tự nhiên đo được của từng dáng đi (phải, trước)
var _walking := 0.0
var _pivot := 0.0
var _acts: Dictionary[StringName, Dictionary] = {} ## ô -> {clip, time, fading, rise, settle}
var _hips: NodePath


func _init(anim: AnimationPlayer, upper: Array[NodePath], lower: Array[NodePath], hips: NodePath,
		strides: Dictionary[StringName, Vector2], dodge_time: float) -> void:
	_anim = anim
	_hips = hips
	_strides = strides
	_tree.tree_root = _build(upper, lower)
	anim.get_parent().add_child(_tree)
	_tree.anim_player = _tree.get_path_to(anim)
	_tree.active = true
	_set_length(&"dodge", dodge_time)


func play(next: StringName) -> void:
	_transition.xfade_time = XFADE[next]
	if next == &"ground" and pose == &"dodge":
		_transition.xfade_time = RISE_FADE
	elif pose == &"wake":
		_transition.xfade_time = WAKE_FADE
	pose = next
	_tree["parameters/pose/transition_request"] = String(next)


## Co giãn clip cho khớp thời lượng mà luật chơi quy định.
func play_timed(next: StringName, seconds: float) -> void:
	_set_length(next, seconds)
	play(next)


## velocity = vận tốc cục bộ (phải, trước). Điểm trộn chính là vận tốc tự nhiên của dáng đang trộn,
## nên tốc độ phát = tốc độ thật / độ dài điểm trộn thì bàn chân bám đất ở mọi hướng.
func set_ground_velocity(velocity: Vector2, turn_rate: float, pivot_rate: float, delta: float) -> void:
	var speed := velocity.length()
	var want := smoothstep(0.05, IDLE_FADE_SPEED, speed)
	_walking = lerpf(_walking, want, 1.0 - exp(-(STEP_IN_RATE if want > _walking else STEP_OUT_RATE) * delta))
	_tree["parameters/ground/blend_amount"] = _walking
	if speed > 0.05:
		var point := _blend_point(velocity)
		_tree["parameters/gait/blend_position"] = point
		_tree["parameters/gait_scale/scale"] = clampf(speed / point.length(), 0.35, 1.8)
	else:
		_tree["parameters/gait_scale/scale"] = 0.0
	var turning := signf(turn_rate) if absf(turn_rate) > pivot_rate and _walking < 0.5 else 0.0
	_pivot = lerpf(_pivot, turning, 1.0 - exp(-PIVOT_RATE * delta))
	_tree["parameters/pivot/blend_amount"] = -_pivot


## Đi chậm hơn nhịp đi bộ thì vẫn dùng đúng hướng đó trên vành đi bộ, chỉ phát chậm lại;
## nếu không, đi chậm sẽ trộn nhầm bước sang trái với bước sang phải.
func _blend_point(v: Vector2) -> Vector2:
	for i in RING.size():
		var a := _strides[RING[i]]
		var b := _strides[RING[(i + 1) % RING.size()]]
		var area := a.cross(b)
		var share := Vector2(v.cross(b), a.cross(v)) / area # v = share.x * a + share.y * b
		if share.x >= 0.0 and share.y >= 0.0:
			var ring := share.x + share.y
			# Nhanh hơn đi bộ và đang tiến thì rời vành để trộn sang chạy.
			var pace := _strides[&"walk"].y
			return (v / ring).lerp(v, smoothstep(pace * 1.05, pace * 1.5, v.y) if ring > 1.0 else 0.0)
	return v


## Động tác nghỉ khi đứng lâu.
func fidget() -> void:
	_fidget.animation = FIDGETS[_fidget_turn]
	_fidget_turn = (_fidget_turn + 1) % FIDGETS.size()
	_fire(&"fidget", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func stop_fidget() -> void:
	_fade(&"fidget")


## Hướng hông mà động tác tay đang phát được dựng theo, và mức trộn của nó.
## Khi chân đi hướng khác, AvatarPose dùng nó để giữ quỹ đạo rìu và mặt khiên đúng chỗ.
func upper_heading() -> Array:
	var weight := _block
	var heading := _hips_at(_guard_clip, 0.0)
	for slot in SLOTS:
		var w := _weight(slot)
		if w > 0.0:
			heading = heading.slerp(_hips_at(_acts[slot].clip, _acts[slot].time), w / maxf(w + weight * (1.0 - w), 0.001))
			weight = w + weight * (1.0 - w)
	return [heading, weight]


func _hips_at(clip: StringName, time: float) -> Quaternion:
	var anim := _anim.get_animation(clip)
	return anim.rotation_track_interpolate(anim.find_track(_hips, Animation.TYPE_ROTATION_3D), time)


func _weight(slot: StringName) -> float:
	if not _acts.has(slot):
		return 0.0
	var act: Dictionary = _acts[slot]
	var left: float = minf(act.fading, _anim.get_animation(act.clip).length - act.time)
	return clampf(minf(act.time / act.rise, left / FADE_OUT), 0.0, 1.0)


func set_swim_speed(ratio: float) -> void:
	_tree["parameters/swim_mix/blend_amount"] = smoothstep(0.08, 0.6, ratio)
	_tree["parameters/swim_scale/scale"] = lerpf(0.6, 1.1, ratio)


## Đứng hình vài khung khi đánh trúng. Chỉ cây hoạt ảnh này dừng.
func set_frozen(frozen: bool) -> void:
	_frozen = frozen
	_tree["parameters/freeze/scale"] = 0.0 if frozen else 1.0


func set_block(on: bool) -> void:
	_blocking = on


## Thế giữ khi bấm chuột phải: giơ khiên hoặc giương cung.
func set_guard_clip(clip: StringName) -> void:
	_guard_clip = clip
	for part: StringName in [&"lower", &"upper"]:
		_clips[&"block_" + part].animation = clip


func is_guarding() -> bool:
	return _blocking


func tick(delta: float, standing: bool) -> void:
	if not _frozen:
		for act: Dictionary in _acts.values():
			act.time += delta
			act.fading -= delta
	_block = lerpf(_block, 1.0 if _blocking else 0.0, 1.0 - exp(-BLOCK_FADE * delta))
	_tree["parameters/block_upper/blend_amount"] = _block
	var legs: float = _tree["parameters/block_lower/blend_amount"]
	_tree["parameters/block_lower/blend_amount"] = lerpf(legs, _block if standing else 0.0, 1.0 - exp(-BLOCK_FADE * delta))


## with_legs chỉ khi đứng yên; đang chạy thì đôi chân vẫn theo dáng chạy.
## settle = giây mà phần chính của động tác đã xong, sau đó chỉ còn thu thế: bước đi là bỏ được.
func act(clip: StringName, with_legs: bool, settle := INF) -> void:
	var rise := FADE_LINK if is_acting() else FADE_IN
	_fade_slot(SLOTS[_slot])
	_slot = 1 - _slot
	var slot := SLOTS[_slot]
	for part: StringName in [&"upper_", &"lower_"]:
		_clips[part + slot].animation = clip
		_shots[part + slot].fadein_time = rise
	_acts[slot] = {"clip": clip, "time": 0.0, "fading": INF, "rise": rise, "settle": settle}
	stop_fidget()
	_fire(&"upper_" + slot, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	if with_legs:
		_fire(&"lower_" + slot, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func is_acting() -> bool:
	return SLOTS.any(func(slot: StringName) -> bool: return _tree["parameters/upper_%s/active" % slot])


## Trả đôi chân về cho dáng chạy khi người chơi bắt đầu di chuyển giữa cú vung.
func release_legs() -> void:
	for slot in SLOTS:
		if _acts.has(slot) and _acts[slot].time > AIRBORNE.get(_acts[slot].clip, 0.0):
			_fade(&"lower_" + slot)


## Đang thu thế mà bước đi thì buông luôn đôi tay, khỏi vừa chạy vừa diễn nốt.
func release_arms() -> void:
	for slot in SLOTS:
		if _acts.has(slot) and _acts[slot].time > _acts[slot].settle and _acts[slot].fading > FADE_OUT:
			_fade_slot(slot)


func cancel_actions() -> void:
	for slot in SLOTS:
		_fade_slot(slot)


func _fade_slot(slot: StringName) -> void:
	if _acts.has(slot):
		_acts[slot].fading = minf(_acts[slot].fading, FADE_OUT)
	_fade(&"upper_" + slot)
	_fade(&"lower_" + slot)


func _fade(shot: StringName) -> void:
	if _tree["parameters/%s/active" % shot]:
		_fire(shot, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)


func _fire(shot: StringName, request: AnimationNodeOneShot.OneShotRequest) -> void:
	_tree["parameters/%s/request" % shot] = request


func _set_length(clip: StringName, seconds: float) -> void:
	_tree["parameters/%s_scale/scale" % clip] = _anim.get_animation(clip).length / seconds


func _build(upper: Array[NodePath], lower: Array[NodePath]) -> AnimationNodeBlendTree:
	var root := AnimationNodeBlendTree.new()
	var gait := AnimationNodeBlendSpace2D.new()
	gait.min_space = Vector2(-8.0, -8.0)
	gait.max_space = Vector2(8.0, 8.0)
	# Đồng pha theo chu kỳ: chân trái của walk trộn với chân trái của run dù clip dài ngắn khác nhau.
	gait.sync_mode = AnimationNodeBlendSpace2D.SYNC_MODE_CYCLIC_MUTABLE
	for id in GAITS:
		gait.add_blend_point(_clip(id), _strides[id], -1, id)
	root.add_node(&"gait", gait)
	root.add_node(&"gait_scale", AnimationNodeTimeScale.new())
	root.connect_node(&"gait_scale", 0, &"gait")

	root.add_node(&"idle", _clip(&"idle"))
	_fidget.animation = FIDGETS[0]
	root.add_node(&"fidget_clip", _fidget)
	var fidget_shot := AnimationNodeOneShot.new()
	fidget_shot.fadein_time = 0.5
	fidget_shot.fadeout_time = 0.35
	root.add_node(&"fidget", fidget_shot)
	root.connect_node(&"fidget", 0, &"idle")
	root.connect_node(&"fidget", 1, &"fidget_clip")
	root.add_node(&"turn_l", _clip(&"turn_l"))
	root.add_node(&"turn_r", _clip(&"turn_r"))
	root.add_node(&"pivot", AnimationNodeBlend3.new())
	root.connect_node(&"pivot", 0, &"turn_l")
	root.connect_node(&"pivot", 1, &"fidget")
	root.connect_node(&"pivot", 2, &"turn_r")
	root.add_node(&"ground", AnimationNodeBlend2.new())
	root.connect_node(&"ground", 0, &"pivot")
	root.connect_node(&"ground", 1, &"gait_scale")

	for name in POSES:
		if name != &"ground":
			root.add_node(name, _clip(name))
	for name in TIMED:
		root.add_node(name + &"_scale", AnimationNodeTimeScale.new())
		if name != &"swim":
			root.connect_node(name + &"_scale", 0, name)
	root.add_node(&"swim_idle", _clip(&"swim_idle"))
	root.add_node(&"swim_mix", AnimationNodeBlend2.new())
	root.connect_node(&"swim_mix", 0, &"swim_idle")
	root.connect_node(&"swim_mix", 1, &"swim")
	root.connect_node(&"swim_scale", 0, &"swim_mix")

	_transition.input_count = POSES.size()
	root.add_node(&"pose", _transition)
	for i in POSES.size():
		_transition.set_input_name(i, POSES[i])
		root.connect_node(&"pose", i, POSES[i] + &"_scale" if TIMED.has(POSES[i]) else POSES[i])
	_transition.set_input_reset(0, false) # giữ pha bước chân khi vừa nhảy xong

	var last := &"pose"
	for part: Array in [[&"lower", lower], [&"upper", upper]]:
		var paths: Array[NodePath] = part[1]
		last = _add_block(root, &"block_" + part[0], last, paths)
		for slot in SLOTS:
			last = _add_shot(root, part[0] + &"_" + slot, last, paths)
	root.add_node(&"freeze", AnimationNodeTimeScale.new())
	root.connect_node(&"freeze", 0, last)
	root.connect_node(&"output", 0, &"freeze")
	return root


func _add_block(root: AnimationNodeBlendTree, id: StringName, source: StringName,
		paths: Array[NodePath]) -> StringName:
	var blend := AnimationNodeBlend2.new()
	_filter(blend, paths)
	_clips[id] = _clip(&"block")
	root.add_node(id + &"_clip", _clips[id])
	root.add_node(id, blend)
	root.connect_node(id, 0, source)
	root.connect_node(id, 1, id + &"_clip")
	return id


func _add_shot(root: AnimationNodeBlendTree, id: StringName, source: StringName,
		paths: Array[NodePath]) -> StringName:
	var shot := AnimationNodeOneShot.new()
	shot.fadein_time = FADE_IN
	shot.fadeout_time = FADE_OUT
	_filter(shot, paths)
	_shots[id] = shot
	_clips[id] = _clip(&"attack")
	root.add_node(id + &"_clip", _clips[id])
	root.add_node(id, shot)
	root.connect_node(id, 0, source)
	root.connect_node(id, 1, id + &"_clip")
	return id


static func _filter(node: AnimationNode, paths: Array[NodePath]) -> void:
	node.filter_enabled = true
	for path in paths:
		node.set_filter_path(path, true)


static func _clip(id: StringName) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = id
	return node
