class_name JotunnView
extends Node3D
## Lưới, clip và ánh rune của Hrímnir. Không quyết định luật chơi.

const WALK_PACE := 2.04 ## m/s của clip walk ở tốc độ gốc (0,80 × SCALE trong jotunn.py)
const MACE_HEAD := 2.42 ## m từ nắm tay tới tâm đầu chuỳ
const FLASH_TIME := 0.14
const FLASH := Color(0.80, 0.95, 1.0, 0.42)
const FADE_FAR := 130.0
const GLOW := {&"body": Vector3(1.5, 2.4, 3.6), &"ice": Vector3(0.9, 1.25, 1.8), &"eyes": Vector3(4.0, 6.0, 9.0)}
const HEART_BURN := 7.0

var _boss: Jotunn
var _anim: AnimationPlayer
var _skeleton: Skeleton3D
var _mesh: MeshInstance3D
var _surfaces: Dictionary[StringName, int] = {}
var _mats: Dictionary[StringName, StandardMaterial3D] = {}
var _tint := StandardMaterial3D.new()
var _hidden := ShaderMaterial.new()
var _flash := 0.0
var _walking := false
var _clock := 0.0
var _heart: VfxLight
var _bones: Dictionary[StringName, int] = {}
var _frost_wait := 0.0


func build(def: JotunnDef, boss: Jotunn) -> void:
	_boss = boss
	var model := (load(def.model_path) as PackedScene).instantiate()
	add_child(model)
	_mesh = model.find_children("*", "MeshInstance3D", true, false)[0]
	_skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	_anim = model.find_children("*", "AnimationPlayer", true, false)[0]
	_mesh.visibility_range_end = FADE_FAR
	_mesh.extra_cull_margin = 3.0 # chuỳ vung ra ngoài hộp bao của tư thế gốc
	for clip: StringName in [&"idle", &"walk"]:
		_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	for i in _mesh.mesh.get_surface_count():
		var source := _mesh.mesh.surface_get_material(i) as StandardMaterial3D
		var id := StringName(source.resource_name)
		_surfaces[id] = i
		var own := source.duplicate() as StandardMaterial3D
		_mats[id] = own
		_mesh.set_surface_override_material(i, own)
	_hidden.shader = preload("res://shaders/jotunn_hidden.gdshader")
	_tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for bone: StringName in [&"head", &"hand_r", &"wrist_l", &"foot_l", &"hips", &"chest"]:
		_bones[bone] = _skeleton.find_bone(bone)
	sleep()


## Cho Vfx.warm vẽ thử cả lớp phủ trúng đòn lẫn surface bị giấu.
func prepare_warm() -> void:
	_mesh.material_overlay = _tint
	_mesh.set_surface_override_material(_surfaces[&"plate"], _hidden)


func awaken() -> void:
	transform = Transform3D.IDENTITY
	show()
	_anim.active = true
	_mesh.material_overlay = null
	_flash = 0.0
	_clock = 0.0
	set_heart_open(false)


func sleep() -> void:
	hide()
	_anim.stop()
	_anim.active = false # nằm chờ thì không tốn CPU
	_walking = false
	if _heart:
		_heart.release()
		_heart = null


func play(clip: StringName, blend := 0.18, pace := 1.0) -> void:
	_walking = false
	_anim.stop(true)
	_anim.speed_scale = pace
	_anim.play(clip, blend)


func set_pace(pace: float) -> void:
	_anim.speed_scale = pace


func clip_length(clip: StringName) -> float:
	return _anim.get_animation(clip).length


func stride(speed: float) -> void:
	var clip := &"walk" if speed > 0.3 else &"idle"
	_anim.speed_scale = maxf(speed / WALK_PACE, 0.45) if clip == &"walk" else 1.0
	if not _walking or _anim.assigned_animation != clip:
		_anim.play(clip, 0.28)
	_walking = true


func flash() -> void:
	_flash = FLASH_TIME


func set_heart_open(open: bool) -> void:
	_mesh.set_surface_override_material(_surfaces[&"plate"], _hidden if open else _mats[&"ice"])
	if open and _heart == null:
		_heart = _boss.fx.vfx.lights.hold(bone_point(&"chest"), Color(0.45, 0.85, 1.0), 3.0, 9.0, VfxLights.Priority.CAST)
	elif not open and _heart:
		_heart.release()
		_heart = null


func bone_point(bone: StringName) -> Vector3:
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_bones[bone]).origin


func mace_point() -> Vector3:
	var pose := _skeleton.global_transform * _skeleton.get_bone_global_pose(_bones[&"hand_r"])
	return pose * Vector3(0, MACE_HEAD, 0)


func heart_point() -> Vector3:
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_bones[&"chest"]) * Vector3(0, 0.55, 0) + _boss.forward() * 0.62


## Các chỗ trên thân đang ở vừa tầm rìu.
func low_points(ceiling: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for spot: Vector3 in [mace_point(), bone_point(&"hand_r"), bone_point(&"wrist_l"), bone_point(&"head")]:
		if spot.y < ceiling:
			out.append(spot)
	return out


func tick(delta: float) -> void:
	_clock += delta
	_flash = maxf(_flash - delta, 0.0)
	if _flash > 0.0:
		_tint.albedo_color = Color(FLASH, FLASH.a * _flash / FLASH_TIME)
	_mesh.material_overlay = _tint if _flash > 0.0 else null
	var step := _boss.phase - 1
	# Nhịp tim: hai cú đập liền rồi nghỉ, dồn dập dần theo giai đoạn.
	var beat := fposmod(_clock * lerpf(0.75, 1.5, step * 0.5), 1.0)
	var thump := exp(-beat * 9.0) + 0.7 * exp(-absf(beat - 0.24) * 14.0)
	var anger := 1.6 if _boss.moves.is_winding() else 1.0
	for id: StringName in GLOW:
		_mats[id].emission_energy_multiplier = GLOW[id][step] * (0.75 + 0.45 * thump) * anger
	_mats[&"heart"].emission_energy_multiplier = HEART_BURN * (0.6 + 0.9 * thump) if _heart else 0.5
	if _heart:
		_heart.position = heart_point()
		_heart.energy = 2.2 + 3.0 * thump
	_frost_wait -= delta
	if _frost_wait <= 0.0:
		_frost_wait = 0.16
		_boss.fx.breath(bone_point(&"head") + _boss.forward() * 0.5, _boss.global_position)
