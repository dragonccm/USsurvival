class_name RuneShrine
extends Node3D
## Bệ đá giữ một cổ rune giữa trại lính gác: cột sáng gọi từ xa, rune lơ lửng, lấy được khi quanh bệ đã yên.
## Chỉ lo phần nhìn và lời nhắc; luật nằm ở Saga.

signal touched(shrine: RuneShrine)

enum Mode { ASLEEP, GUARDED, OPEN, EMPTY }

const RUNE_AT := Vector3(0, 1.80, 0) ## khớp PLINTH trong tools/blender/shrines.py
const BEAM := 130.0
const VIEW := 190.0
const NEAR := 46.0 ## m, xa hơn thì khỏi nhả hạt
const FLY_TIME := 0.75
const GROUP := &"interactable"
const MARK: Dictionary[StringName, StringName] = {&"rune_fire": &"fire", &"rune_frost": &"frost", &"rune_storm": &"storm"}
const TAU_STEP := 0.22 ## giây giữa hai lần nhả hạt nền

## Vật rune, model, lính gác và kiểu hạt của từng nơi.
const KINDS: Array[Dictionary] = [
	{"rune": &"rune_fire", "model": "shrine_fire", "guards": [&"draugr", &"draugr", &"draugr"], "place": "Lò rèn của người chết"},
	{"rune": &"rune_frost", "model": "shrine_frost", "guards": [&"skeleton_archer", &"skeleton_archer", &"draugr"], "place": "Nấm mồ băng"},
	{"rune": &"rune_storm", "model": "shrine_storm", "guards": [&"draugr", &"skeleton_archer", &"draugr", &"skeleton_archer"], "place": "Vòng gai của Thor"},
]

var kind: Dictionary
var camp_id := -1
var guards_left := 0
var mode := Mode.ASLEEP: set = _set_mode
var tint := Color.WHITE

var _vfx: Vfx
var _rune := MeshInstance3D.new()
var _beam := MeshInstance3D.new()
var _light := OmniLight3D.new()
var _motes: ParticleStyle
var _star: ParticleStyle
var _glyph: ParticleStyle
var _glow: ParticleStyle
var _age := 0.0
var _wait := 0.0
var _shine := 0.0
var _taker: Node3D
var _fly := 0.0


func build(p_kind: Dictionary, vfx: Vfx) -> void:
	kind = p_kind
	_vfx = vfx
	tint = ItemCatalog.find(kind.rune).color
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var mesh := ScatterLibrary.load_parts("res://assets/models/%s.glb" % kind.model)[0]
	for s in mesh.get_surface_count():
		mesh.surface_set_material(s, ScatterLibrary.convert_material(mesh.surface_get_material(s) as BaseMaterial3D, false, false))
	var view := MeshInstance3D.new()
	view.mesh = mesh
	view.visibility_range_end = VIEW
	add_child(view)
	var body := StaticBody3D.new()
	body.collision_layer = TerrainChunk.COLLISION_LAYERS
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	body.add_child(shape)
	add_child(body)
	_rune.mesh = ScatterLibrary.load_parts("res://assets/models/item_%s.glb" % kind.rune)[0]
	_rune.scale = Vector3.ONE * 2.1
	_rune.position = RUNE_AT
	_rune.visibility_range_end = VIEW
	add_child(_rune)
	_light.light_color = tint
	_light.omni_range = 11.0
	_light.position = Vector3(0, 2.2, -0.9)
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 55.0
	_light.distance_fade_length = 20.0
	add_child(_light)
	_build_beam()
	_star = ParticleStyle.make(ParticleStyle.Tile.STAR, tint, Vector2(0.28, 0.05), Vector2(0.6, 1.4), {"gravity": 1.2, "drag": 1.5, "glow": 1.6})
	_glyph = ParticleStyle.make(ParticleStyle.Tile.RUNE, tint, Vector2(0.42, 0.20), Vector2(0.9, 1.8), {"frames": 8, "gravity": 0.9, "drag": 1.6, "glow": 1.5})
	_glow = ParticleStyle.make(ParticleStyle.Tile.GLOW, tint, Vector2(2.0, 6.0), Vector2(0.24, 0.30), {"gravity": 0.0, "glow": 0.9})
	match kind.rune:
		&"rune_fire":
			_motes = ParticleStyle.make(ParticleStyle.Tile.EMBER, Color(1.0, 0.45, 0.10), Vector2(0.10, 0.02), Vector2(1.6, 3.0), {"gravity": 0.9, "drag": 0.9, "glow": 1.5, "wind": 0.7})
		&"rune_frost":
			_motes = ParticleStyle.make(ParticleStyle.Tile.FLAKE, Color(0.72, 0.93, 1.0), Vector2(0.13, 0.05), Vector2(2.0, 3.6), {"gravity": -0.35, "drag": 1.0, "glow": 1.1, "wind": 0.9})
		_:
			_motes = ParticleStyle.make(ParticleStyle.Tile.STREAK, Color(0.76, 0.62, 1.0), Vector2(0.05, 0.01), Vector2(0.25, 0.6), {"gravity": -5.0, "drag": 1.0, "glow": 1.8, "stretch": 0.05})
	add_to_group(GROUP)
	mode = Mode.ASLEEP


func rune() -> StringName:
	return kind.rune


func interact_prompt() -> String:
	var title := ItemCatalog.name_of(kind.rune)
	match mode:
		Mode.OPEN: return "Nhận %s" % title
		Mode.GUARDED: return "%s, còn %d lính gác" % [title, guards_left]
	return "Chạm vào bệ đá cổ"


func interact(_player: Node3D) -> void:
	touched.emit(self)


## Lính gác cuối cùng vừa ngã: sét giáng xuống bệ, rune sáng bừng.
func unseal() -> void:
	mode = Mode.OPEN
	var top := global_transform * RUNE_AT
	_vfx.bolt(top + Vector3.UP * 34.0, top, tint, 0.42, 2.2, 0.0, 0.5)
	_vfx.bolt(top + Vector3(2, 30, -1), top, tint.lightened(0.4), 0.2, 2.8, 0.08, 0.4)
	_vfx.lights.flash(top, tint, 9.0, 18.0, 1.1, VfxLights.Priority.BLAST)
	_vfx.burst(_star, 34, top, Vector3.UP * 2.0, 4.0, 0.3)
	_vfx.burst(_glow, 1, top)
	_vfx.burst(_glyph, 16, top, Vector3.UP * 0.8, 4.5, 0.4)
	_vfx.ground_circle(global_position + Vector3.UP * 0.5, 3.6, tint, 2.2)
	_vfx.shock(global_position + Vector3.UP * 0.1, 7.5, tint, 0.75, 1.4)
	_vfx.crown(global_position + Vector3.UP * 0.1, 2.0, 4.2, tint, 0.8)
	_vfx.brand(MARK[kind.rune], global_position, Vector3.UP, 4.2)
	# Rune cũ thoát khỏi đá, xoắn quanh bệ bay lên; mỗi nơi thêm chất riêng của nó.
	var foot := global_position
	_vfx.linger(1.8, 0.04, func(share: float) -> void:
		var turn := share * TAU * 3.0
		for half: float in [0.0, PI]:
			var side := Vector3.RIGHT.rotated(Vector3.UP, turn + half)
			_vfx.burst(_motes, 1, foot + side * (0.9 + share) + Vector3.UP * (0.3 + (1.0 - share) * 3.4), side.cross(Vector3.UP) * 2.0 + Vector3.UP, 0.2)
		if randf() < 0.35:
			_vfx.burst(_glyph, 1, foot + Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * 1.7 + Vector3.UP * 0.3, Vector3.UP * 1.8, 0.2))


## Rune bay vào người nhận; túi đồ đã được ghi từ trước nên thoát game giữa chừng không mất.
func give(to: Node3D) -> void:
	mode = Mode.EMPTY
	_rune.visible = true
	_taker = to
	_fly = 0.0
	var top := global_transform * RUNE_AT
	_vfx.burst(_star, 26, top, Vector3.UP * 3.0, 2.6, 0.2)
	_vfx.lights.flash(top, tint, 9.0, 14.0, 0.9, VfxLights.Priority.BLAST)


func warm() -> void:
	_vfx.warm(_beam_sample())


func _set_mode(next: Mode) -> void:
	mode = next
	_rune.visible = next != Mode.EMPTY
	_beam.visible = next == Mode.GUARDED or next == Mode.OPEN
	if next == Mode.EMPTY:
		remove_from_group(GROUP)


func _process(delta: float) -> void:
	_age += delta
	if _taker:
		_fly_to_taker(delta)
	var wanted: float = [0.25, 0.75, 1.0, 0.12][mode]
	_shine = move_toward(_shine, wanted, delta * 0.8)
	_light.light_energy = _shine * (3.4 + 0.5 * sin(_age * 2.3))
	_beam.set_instance_shader_parameter(&"strength", _shine * (1.15 if mode == Mode.OPEN else 1.0))
	if mode != Mode.EMPTY:
		_rune.rotation.y = _age * 0.8
		_rune.position = RUNE_AT + Vector3.UP * sin(_age * 1.6) * 0.07
	_wait -= delta
	var eye := get_viewport().get_camera_3d()
	if _wait > 0.0 or mode == Mode.EMPTY or eye == null or eye.global_position.distance_to(global_position) > NEAR:
		return
	_wait = TAU_STEP
	_drift()


## Tàn lửa bay lên, tuyết rơi quanh, tia lửa điện nhảy giữa các gai.
func _drift() -> void:
	var turn := randf() * TAU
	var rim := global_transform * Vector3(cos(turn) * 1.4, randf_range(0.7, 2.6), sin(turn) * 1.4)
	_vfx.burst(_motes, 2, rim, Vector3.UP * (0.9 if kind.rune == &"rune_fire" else 0.0), 0.5, 0.5)
	if kind.rune == &"rune_storm" and randf() < 0.10:
		_vfx.bolt(rim + Vector3.UP * 0.6, global_transform * _rune.position, tint, 0.05, 0.35, 0.0, 0.22)


func _fly_to_taker(delta: float) -> void:
	_fly += delta / FLY_TIME
	if not is_instance_valid(_taker) or _fly >= 1.0:
		if is_instance_valid(_taker):
			_vfx.burst(_star, 40, _taker.aim_point(), Vector3.UP * 1.4, 4.2, 0.3)
			_vfx.ground_circle(_taker.global_position, 2.4, tint, 1.6)
		_taker = null
		_rune.visible = false
		return
	var from := global_transform * RUNE_AT
	var to: Vector3 = _taker.aim_point()
	var k := _fly * _fly
	_rune.global_position = from.lerp(to, k) + Vector3.UP * sin(_fly * PI) * 0.9
	_rune.rotation.y += delta * 14.0
	_rune.scale = Vector3.ONE * lerpf(2.1, 0.7, k)
	_vfx.burst(_star, 1, _rune.global_position, Vector3.ZERO, 0.8, 0.1)


func _build_beam() -> void:
	_beam.mesh = _beam_mesh()
	_beam.material_override = _beam_material()
	_beam.position.y = BEAM * 0.5 + 1.2
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.extra_cull_margin = 14.0
	_beam.set_instance_shader_parameter(&"tint", tint)
	add_child(_beam)


func _beam_sample() -> MeshInstance3D:
	var sample := MeshInstance3D.new()
	sample.mesh = _beam.mesh
	sample.material_override = _beam.material_override
	add_child(sample)
	return sample


static func _beam_mesh() -> CylinderMesh:
	var tube := CylinderMesh.new()
	tube.top_radius = 1.3
	tube.bottom_radius = 0.8
	tube.height = BEAM
	tube.radial_segments = 14
	tube.rings = 1
	tube.cap_top = false
	tube.cap_bottom = false
	return tube


static func _beam_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/rune_beam.gdshader")
	mat.set_shader_parameter("noise_tex", preload("res://shaders/textures/noise.png"))
	return mat
