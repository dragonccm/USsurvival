class_name CreatureView
extends Node3D
## Model, hoạt ảnh, ánh màu trạng thái và thanh máu. Không quyết định luật chơi.

const LOOPED: Array[StringName] = [&"idle", &"walk", &"run", &"aim"]
const STAND_SPEED := 0.15
const VISIBLE_RANGE := 95.0
const SMOOTH_RATE := 16.0
const LAG_LIMIT := 0.4 ## lệch hơn mức này là đang đứng trên vật thể, không kéo hình xuống đất
const FLASH_TIME := 0.13
const FADE_IN := 0.8
const FLASH_COLOR := Color(0.95, 0.9, 0.78, 0.4)
const FROST_COLOR := Color(0.42, 0.72, 1.0, 0.2)
const FIRE_COLOR := Color(1.0, 0.36, 0.08, 0.18)

static var _gaits: Dictionary[StringName, Dictionary] = {} ## id sinh vật -> tốc độ tự nhiên của walk/run

var bar := CreatureHealthBar.new()

var _def: FoeDef
var _anim: AnimationPlayer
var _skeleton: Skeleton3D
var _meshes: Array[MeshInstance3D] = []
var _tint := StandardMaterial3D.new()
var _moving := false
var _pace := 1.0
var _speed := 0.0
var _flash := 0.0
var _fade := 1.0
var _fading_in := false
var _sink := 0.0
var _settle := false
var _creature: Creature
var _nocked: Node3D
var _dirt: DirtBurst


func build(def: FoeDef) -> void:
	_def = def
	_creature = get_parent() as Creature
	add_child(bar)
	bar.position.y = def.bar_height
	if def.spawn_clip == &"rise":
		_dirt = DirtBurst.new()
		_creature.add_child(_dirt)
	# Nhận ánh sáng như thân quái, chỉ tự sáng chút ít; nếu không ban đêm sẽ thành khối màu phẳng.
	_tint.roughness = 1.0
	_tint.emission_enabled = true
	_tint.emission_energy_multiplier = 0.10
	_tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var scene := load(def.model_path) as PackedScene if ResourceLoader.exists(def.model_path) else null
	if scene == null:
		push_error("Creatures: thiếu model %s" % def.model_path)
		return
	var model := scene.instantiate()
	add_child(model)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.visibility_range_end = VISIBLE_RANGE
		mesh.visibility_range_end_margin = 10.0
		mesh.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		_meshes.append(mesh)
	_skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	_anim = model.find_children("*", "AnimationPlayer", true, false)[0]
	for clip in LOOPED: # glTF không lưu được cờ lặp
		if _anim.has_animation(clip):
			_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_measure_gaits()
	if def.style == "ranged":
		_add_nocked_arrow()


func reset() -> void:
	bar.reset()
	_flash = 0.0
	_sink = 0.0
	_settle = false
	_moving = false
	_speed = 0.0
	transform = Transform3D.IDENTITY
	_paint(Color.TRANSPARENT)
	nock(false)
	dig(false)
	_fading_in = false
	set_fade(1.0)
	if _def.fades:
		fade_in()
	if _anim:
		_anim.active = true


func stop() -> void:
	if _anim:
		_anim.stop()
		_anim.active = false # con nằm trong pool không tốn CPU


## Phát một clip. fit > 0 thì co giãn cho vừa số giây đó. Trả về thời lượng, 0 nếu model không có clip.
func play(clip: StringName, blend := 0.15, fit := 0.0) -> float:
	_moving = false
	var length := clip_length(clip)
	if length <= 0.0:
		return 0.0
	_pace = length / fit if fit > 0.0 else 1.0
	_anim.stop(true)
	_anim.play(clip, blend)
	return fit if fit > 0.0 else length


func clip_length(clip: StringName) -> float:
	return _anim.get_animation(clip).length if _anim and _anim.has_animation(clip) else 0.0


func dig(on: bool) -> void:
	if _dirt:
		_dirt.emitting = on


## Từ giờ hoạt ảnh theo tốc độ di chuyển: đứng, đi, chạy.
func locomotion() -> void:
	_moving = true


func flash() -> void:
	_flash = FLASH_TIME
	bar.wake()


func fade_in() -> void:
	set_fade(0.0)
	_fading_in = true


func set_fade(amount: float) -> void:
	_fade = clampf(amount, 0.0, 1.0)
	for mesh in _meshes:
		mesh.transparency = 1.0 - _fade


func set_sink(depth: float) -> void:
	_sink = depth


## Xác nằm theo sườn dốc thay vì chọc vào đất.
func settle_on_slope() -> void:
	_settle = true


func nock(on: bool) -> void:
	if _nocked:
		_nocked.visible = on


## Chỗ mũi tên rời cung.
func nock_point() -> Vector3:
	return _creature.eye_point() + _creature.motor.forward() * 0.55 - Vector3.UP * 0.12


func tick(delta: float, focus_distance: float) -> void:
	if _anim == null:
		return
	if _moving:
		_locomote(delta)
	_anim.speed_scale = _pace * (_creature.tempo if not _moving else (0.0 if _creature.tempo == 0.0 else 1.0))
	_follow_ground(delta)
	if _fading_in:
		set_fade(_fade + delta / FADE_IN)
		_fading_in = _fade < 1.0
	if focus_distance < CreatureHealthBar.RANGE:
		bar.tick(_creature.vitals, not _creature.killed, delta)
		_update_tint(delta)


## Tốc độ phát theo tốc độ thật đo trên mặt đất nên bàn chân không trượt.
func _locomote(delta: float) -> void:
	_speed = lerpf(_speed, _creature.motor.ground_speed(), 1.0 - exp(-14.0 * delta))
	var clip := &"idle"
	_pace = 1.0
	if _speed > STAND_SPEED:
		var gait: Dictionary = _gaits[_def.id]
		var split: float = sqrt(gait.walk * gait.run)
		# Vùng trễ quanh ngưỡng để không đổi dáng liên tục.
		var running := _speed > split * (0.88 if _anim.assigned_animation == &"run" else 1.12)
		clip = &"run" if running else &"walk"
		_pace = clampf(_speed / gait[String(clip)], 0.3, 2.2)
	if _anim.assigned_animation != clip:
		_anim.play(clip, 0.2)


## Đáy tròn của capsule làm thân nhấc khỏi mặt dốc vài cm; kéo hình về sát đất và làm mềm bậc thấp.
func _follow_ground(delta: float) -> void:
	var at := _creature.global_position
	var gap := _creature.motor.ground.height(at.x, at.z) - at.y
	var wanted := gap if absf(gap) < LAG_LIMIT else 0.0
	var blend := 1.0 - exp(-SMOOTH_RATE * delta)
	position.y = lerpf(position.y + _sink, wanted, blend) - _sink if _sink <= 0.0 else wanted - _sink
	if _settle:
		var normal := _creature.motor.ground.normal(at.x, at.z)
		var up := (_creature.global_basis.inverse() * normal).normalized()
		basis = basis.slerp(Basis(Quaternion(Vector3.UP, up)), 1.0 - exp(-4.0 * delta))


func _update_tint(delta: float) -> void:
	_flash = maxf(_flash - delta, 0.0)
	var color := Color.TRANSPARENT
	if _flash > 0.0:
		color = Color(FLASH_COLOR, FLASH_COLOR.a * _flash / FLASH_TIME)
	else:
		# Nhận theo tác dụng chứ không theo id, nên hiệu ứng mới tự có màu.
		for effect in _creature.vitals.status.defs():
			if effect.damage_per_second.has(&"fire"):
				color = Color(FIRE_COLOR, FIRE_COLOR.a * (0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.018)))
			elif effect.modifiers.get(&"move_speed", 1.0) < 1.0:
				color = Color(FROST_COLOR, 0.42 if _creature.tempo == 0.0 else FROST_COLOR.a)
	if color != _tint.albedo_color:
		_paint(color)


func _paint(color: Color) -> void:
	_tint.albedo_color = color
	# Chỉ nháy trúng đòn mới tự sáng; cháy và cóng mà tự sáng thì ban đêm thành một khối màu đặc.
	_tint.emission = Color(color, 1.0) if _flash > 0.0 else Color.BLACK
	for mesh in _meshes:
		mesh.material_overlay = _tint if color.a > 0.0 else null


func _measure_gaits() -> void:
	if _gaits.has(_def.id):
		return
	var feet: Array[int] = []
	for i in _skeleton.get_bone_count():
		if _skeleton.get_bone_name(i).to_lower().contains("foot"):
			feet.append(i)
	_gaits[_def.id] = {
		"walk": GaitMeter.ground_speed(_anim, _skeleton, &"walk", feet, _def.walk_speed),
		"run": GaitMeter.ground_speed(_anim, _skeleton, &"run", feet, _def.run_speed),
	}


func _add_nocked_arrow() -> void:
	var bone := "arrow" if _skeleton.find_bone("arrow") >= 0 else "hand_r"
	var grip := BoneAttachment3D.new()
	_skeleton.add_child(grip)
	grip.bone_name = bone
	_nocked = Arrow.model()
	grip.add_child(_nocked)
	_nocked.hide()
