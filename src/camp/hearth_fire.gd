class_name HearthFire
extends Node3D
## Lửa, khói, tàn và ánh sáng của bếp. Đọc Hearth.is_lit(), không giữ luật chơi.

const WARM := Color(1.0, 0.63, 0.33)
const REACH := 15.0
const ENERGY := 5.0
const LIGHT_RANGE := 70.0 ## xa hơn thì trả đèn lại cho kho
const KINDLE_TIME := 1.4
const DIE_TIME := 0.7
const FLARE_FADE := 1.6
const SMOKE := 16
const EMBERS := 18
## Các lưỡi lửa: vị trí trong bếp, bề ngang, bề cao.
const TONGUES: Array[Array] = [
	[Vector3(0, 0.10, 0), 1.05, 1.30], [Vector3(0.20, 0.08, 0.10), 0.70, 0.85], [Vector3(-0.19, 0.08, 0.06), 0.72, 0.95],
	[Vector3(0.04, 0.08, -0.20), 0.66, 0.72], [Vector3(-0.05, 0.08, 0.23), 0.6, 0.62],
]

var _hearth: Hearth
var _vfx: Vfx
var _heat := 1.0
var _flare := 0.0
var _flicker := FastNoiseLite.new()
var _flame: ShaderMaterial
var _coals: StandardMaterial3D
var _rising: MultiMeshInstance3D
var _light: VfxLight
var _crackle_wait := 1.0
var _pop := ParticleStyle.make(ParticleStyle.Tile.EMBER, Color(1.0, 0.5, 0.14), Vector2(0.045, 0.012), Vector2(0.7, 1.6),
		{"gravity": -1.6, "drag": 1.4, "wind": 1.0, "glow": 1.3})
var _steam := ParticleStyle.make(ParticleStyle.Tile.SMOKE, Color(0.42, 0.50, 0.70), Vector2(0.22, 0.75), Vector2(0.8, 1.5),
		{"last": Color(0.30, 0.24, 0.46), "frames": 4, "gravity": 0.7, "drag": 1.4, "glow": 0.0, "wind": 1.0})


func _init(hearth: Hearth) -> void:
	_hearth = hearth


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_vfx = Vfx.of(self)
	_flicker.frequency = 1.0
	_heat = 1.0 if _hearth.is_lit() else 0.0
	_flame = _vfx.material(&"flame").duplicate() # mỗi bếp một độ cháy
	add_child(_build_flames())
	add_child(_build_coals())
	_rising = _build_rising()
	add_child(_rising)
	_hearth.changed.connect(_on_changed)


func _exit_tree() -> void:
	_drop_light()


## Vừa thêm củi: lửa bùng lên một nhịp.
func flare() -> void:
	_flare = 1.0
	_vfx.burst(_pop, 24, global_position + Vector3.UP * 0.4, Vector3.UP * 3.0, 1.1, 0.25)


func _on_changed(lit: bool) -> void:
	if lit:
		flare()
	else:
		_vfx.burst(_steam, 14, global_position + Vector3.UP * 0.3, Vector3.UP * 1.4, 0.9, 0.35)


func _process(delta: float) -> void:
	var lit := _hearth.is_lit()
	_heat = move_toward(_heat, 1.0 if lit else 0.0, delta / (KINDLE_TIME if lit else DIE_TIME))
	_flare = maxf(_flare - delta / FLARE_FADE, 0.0)
	_flame.set_shader_parameter("clock", _vfx.clock)
	_flame.set_shader_parameter("heat", _heat * (1.0 + _flare * 0.55))
	_rising.visible = _heat > 0.5
	var beat := _flicker.get_noise_1d(_vfx.clock * 5.0) * 0.30 + _flicker.get_noise_1d(_vfx.clock * 14.0 + 80.0) * 0.16
	_coals.emission_energy_multiplier = _heat * (2.6 + beat * 2.0) + _flare * 1.5
	_update_light(beat)
	_crackle_wait -= delta
	if _crackle_wait <= 0.0 and lit:
		_crackle_wait = randf_range(0.8, 3.2)
		_vfx.burst(_pop, randi_range(3, 7), global_position + Vector3.UP * 0.3, Vector3.UP * 1.8, 0.9, 0.2)


func _update_light(beat: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var wanted := _heat > 0.02 and camera != null and camera.global_position.distance_to(global_position) < LIGHT_RANGE
	if not wanted:
		_drop_light()
		return
	if _light == null:
		_light = _vfx.lights.hold(global_position, WARM, 0.0, REACH, VfxLights.Priority.HEARTH)
	_light.energy = ENERGY * _heat * (1.0 + beat + _flare * 0.6)
	# Nguồn sáng chao nhẹ thì bóng khối trên vách mới sống động dù đèn không đổ bóng.
	_light.position = global_position + Vector3(beat * 0.25, 0.95 + beat * 0.3, -beat * 0.2)


func _drop_light() -> void:
	if _light:
		_light.release()
		_light = null


func _build_flames() -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var card := QuadMesh.new()
	card.size = Vector2.ONE
	card.center_offset = Vector3(0, 0.5, 0) # gốc thẻ ở chân lửa
	card.material = _flame
	mm.mesh = card
	mm.instance_count = TONGUES.size()
	for i in TONGUES.size():
		mm.set_instance_transform(i, Transform3D(Basis(), TONGUES[i][0]))
		mm.set_instance_custom_data(i, Color(i * 0.37 + 0.11, TONGUES[i][1], TONGUES[i][2], 0))
	var view := _instance(mm)
	view.custom_aabb = AABB(Vector3(-1.5, 0, -1.5), Vector3(3, 3, 3))
	return view


## Khói và tàn bay liên tục: hạt tự lặp trong shader nên không tốn CPU.
func _build_rising() -> MultiMeshInstance3D:
	var smoke := ParticleStyle.make(ParticleStyle.Tile.SMOKE, Color(0.40, 0.21, 0.15), Vector2(0.18, 0.95), Vector2(3.8, 5.2),
			{"last": Color(0.20, 0.17, 0.32), "frames": 4, "gravity": 0.05, "drag": 0.35, "glow": 0.0, "wind": 0.42})
	var ember := ParticleStyle.make(ParticleStyle.Tile.EMBER, Color(1.0, 0.50, 0.12), Vector2(0.045, 0.008), Vector2(1.3, 2.6),
			{"last": Color(0.9, 0.08, 0.04), "gravity": 0.3, "drag": 0.7, "glow": 1.3, "wind": 0.6})
	var mm := VfxParticles.create_buffer(SMOKE + EMBERS, _vfx.looping_particles())
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in mm.instance_count:
		var style := smoke if i < SMOKE else ember
		var life := rng.randf_range(style.life.x, style.life.y)
		var side := VfxParticles.random_direction(rng) * 0.16
		var at := global_position + Vector3(side.x, 0.75 if i < SMOKE else 0.25, side.z)
		var rise := Vector3(side.x, rng.randf_range(1.2, 1.7), side.z)
		VfxParticles.write(mm, i, style, at, rise, -life * (i % SMOKE) / float(SMOKE), life)
	var view := _instance(mm)
	# Ma trận từng hạt mang toạ độ thế giới nên node này phải đứng ở gốc.
	view.top_level = true
	view.custom_aabb = AABB(global_position - Vector3(6, 1, 6), Vector3(12, 12, 12))
	return view


func _build_coals() -> MeshInstance3D:
	_coals = StandardMaterial3D.new()
	_coals.albedo_texture = preload("res://shaders/vfx_scorch.png")
	_coals.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_coals.emission_enabled = true
	_coals.emission_texture = preload("res://shaders/vfx_scorch_glow.png")
	_coals.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	_coals.emission = Color.WHITE
	_coals.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 1.25
	plane.material = _coals
	var view := MeshInstance3D.new()
	view.mesh = plane
	view.position.y = 0.09
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return view


func _instance(mm: MultiMesh) -> MultiMeshInstance3D:
	var view := MultiMeshInstance3D.new()
	view.multimesh = mm
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return view
