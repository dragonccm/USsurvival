class_name AnimalView
extends Node3D
## Model thú, hoạt ảnh theo tốc độ thật, nghiêng theo dốc, nháy khi trúng đòn. Không quyết định luật chơi.

const VISIBLE_RANGE := 95.0
const LAG_LIMIT := 0.5
const TILT_RANGE := 60.0
const SLOW_ANIMATION := 32.0 ## xa hơn thì hoạt ảnh chỉ tính 20 lần mỗi giây
const SLOW_STEP := 0.05

static var _gaits: Dictionary[StringName, Dictionary] = {} ## id -> tốc độ tự nhiên của walk/run

var bar := CreatureHealthBar.new()

var _animal: Animal
var _def: AnimalDef
var _anim: AnimationPlayer
var _meshes: Array[MeshInstance3D] = []
var _tint := StandardMaterial3D.new()
var _moving := false
var _rest: StringName = &"idle" ## clip khi đứng yên
var _pace := 1.0
var _speed := 0.0
var _flash := 0.0
var _sink := 0.0
var _slow := false
var _owed := 0.0 ## thời gian hoạt ảnh chưa tính khi chạy chậm


func build(def: AnimalDef) -> void:
	_def = def
	_animal = get_parent() as Animal
	add_child(bar)
	bar.position.y = def.bar_height
	_tint.roughness = 1.0
	_tint.emission_enabled = true
	_tint.emission_energy_multiplier = 0.10
	_tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var model := (load(def.model_path) as PackedScene).instantiate()
	add_child(model)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.visibility_range_end = VISIBLE_RANGE
		mesh.visibility_range_end_margin = 10.0
		mesh.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		_meshes.append(mesh)
	_anim = model.find_children("*", "AnimationPlayer", true, false)[0]
	_measure_gaits(model.find_children("*", "Skeleton3D", true, false)[0])


func reset() -> void:
	bar.reset()
	_flash = 0.0
	_sink = 0.0
	_speed = 0.0
	_owed = 0.0
	transform = Transform3D.IDENTITY
	_paint(Color.TRANSPARENT)
	_anim.active = true
	locomotion()
	_anim.play(&"idle")
	_anim.seek(randf() * 3.0, true) # cả đàn không thở cùng nhịp


func stop() -> void:
	_anim.stop()
	_anim.active = false


## Phát một clip một lần. Trả về thời lượng, 0 nếu model không có.
func play(clip: StringName, blend := 0.15, from := 0.0) -> float:
	if not _anim.has_animation(clip):
		return 0.0
	_moving = false
	_pace = 1.0
	_anim.stop(true)
	_anim.play(clip, blend)
	if from > 0.0:
		_anim.seek(from, false)
	return _anim.get_animation(clip).length - from


## Từ giờ hoạt ảnh theo tốc độ di chuyển; đứng yên thì phát rest.
func locomotion(rest: StringName = &"idle") -> void:
	_moving = true
	_rest = rest


## Vật liệu dùng chung giữa mọi con cùng loài: chỉnh một lần là đủ.
func glowing_materials() -> Array[BaseMaterial3D]:
	var out: Array[BaseMaterial3D] = []
	for mesh in _meshes:
		for i in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(i) as BaseMaterial3D
			if material and material.emission_enabled:
				out.append(material)
	return out


func flash() -> void:
	_flash = CreatureView.FLASH_TIME
	bar.wake()


func set_sink(depth: float) -> void:
	_sink = depth


func tick(delta: float, focus_distance: float) -> void:
	if _moving:
		_locomote(delta)
	_anim.speed_scale = _pace * (_animal.tempo if not _moving else (0.0 if _animal.tempo == 0.0 else 1.0))
	_animate_slowly(delta, focus_distance)
	_follow_ground(delta, focus_distance)
	if focus_distance < CreatureHealthBar.RANGE:
		bar.tick(_animal.vitals, not _animal.killed, delta)
		_update_tint(delta)


## Bộ xương là phần đắt nhất của thú ở xa: tự đẩy hoạt ảnh thưa hơn.
func _animate_slowly(delta: float, focus_distance: float) -> void:
	var slow := focus_distance > SLOW_ANIMATION
	if slow != _slow:
		_slow = slow
		_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL if slow \
				else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	if not slow:
		return
	_owed += delta
	if _owed >= SLOW_STEP:
		_anim.advance(_owed)
		_owed = 0.0


func _locomote(delta: float) -> void:
	_speed = lerpf(_speed, _animal.motor.ground_speed(), 1.0 - exp(-14.0 * delta))
	var clip := _rest
	_pace = 1.0
	if _speed > CreatureView.STAND_SPEED:
		var gait: Dictionary = _gaits[_def.id]
		var split: float = sqrt(gait.walk * gait.run)
		var running := _speed > split * (0.88 if _anim.assigned_animation == &"run" else 1.12)
		clip = &"run" if running else &"walk"
		_pace = clampf(_speed / gait[String(clip)], 0.4, 2.1)
	if _anim.assigned_animation != clip:
		# Cúi xuống ăn thì từ tốn, giật mình ngẩng lên thì nhanh.
		_anim.play(clip, 0.7 if clip == &"eat" or clip == &"low" else 0.22)
		if clip == _rest:
			_anim.seek(randf() * 2.0, false)


func _follow_ground(delta: float, focus_distance: float) -> void:
	var at := _animal.global_position
	var ground := _animal.motor.ground
	var gap := ground.height(at.x, at.z) - at.y
	var wanted := gap if absf(gap) < LAG_LIMIT else 0.0
	position.y = lerpf(position.y + _sink, wanted, 1.0 - exp(-16.0 * delta)) - _sink
	if focus_distance > TILT_RANGE:
		return
	# Thân dài nên phải chúc hoặc ngóc theo sườn, nếu không hai chân sẽ lơ lửng.
	var half := _animal.motor.forward() * _def.body_length * 0.5
	var rise := ground.height(at.x + half.x, at.z + half.z) - ground.height(at.x - half.x, at.z - half.z)
	rotation.x = lerp_angle(rotation.x, clampf(atan2(rise, _def.body_length), -0.6, 0.6), 1.0 - exp(-7.0 * delta))


func _update_tint(delta: float) -> void:
	_flash = maxf(_flash - delta, 0.0)
	var color := Color.TRANSPARENT
	if _flash > 0.0:
		color = Color(CreatureView.FLASH_COLOR, CreatureView.FLASH_COLOR.a * _flash / CreatureView.FLASH_TIME)
	else:
		for effect in _animal.vitals.status.defs():
			if effect.damage_per_second.has(&"fire"):
				color = CreatureView.FIRE_COLOR
			elif effect.modifiers.get(&"move_speed", 1.0) < 1.0:
				color = Color(CreatureView.FROST_COLOR, 0.42 if _animal.tempo == 0.0 else CreatureView.FROST_COLOR.a)
	if color != _tint.albedo_color:
		_paint(color)


func _paint(color: Color) -> void:
	_tint.albedo_color = color
	_tint.emission = Color(color, 1.0) if _flash > 0.0 else Color.BLACK
	for mesh in _meshes:
		mesh.material_overlay = _tint if color.a > 0.0 else null


func _measure_gaits(skeleton: Skeleton3D) -> void:
	if _gaits.has(_def.id):
		return
	var feet: Array[int] = []
	for i in skeleton.get_bone_count():
		if skeleton.get_bone_name(i).contains("foot"):
			feet.append(i)
	_gaits[_def.id] = {
		"walk": GaitMeter.ground_speed(_anim, skeleton, &"walk", feet, _def.walk_speed),
		"run": GaitMeter.ground_speed(_anim, skeleton, &"run", feet, _def.run_speed),
	}
