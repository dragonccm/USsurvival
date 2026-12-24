class_name CastView
extends Node3D
## Phần nhìn lúc niệm: vòng nghi lễ dưới chân, chữ rune dâng quanh người, sức mạnh tụ về bàn tay.
## Mỗi phép tụ một kiểu để nhìn tay là biết sắp tung gì: lửa liếm, điện nhảy, rune dâng, sương cuốn.

const FADE_OUT := 0.45
const GATHER_INTERVAL := 0.03

var _caster: SpellCaster
var _ring: MeshInstance3D
var _band: MeshInstance3D
var _light: VfxLight
var _tint := Color.WHITE
var _fading := 0.0
var _gather_wait := 0.0
var _interrupted := false
var _rng := RandomNumberGenerator.new()
var _kind := &""
var _mote := ParticleStyle.make(ParticleStyle.Tile.EMBER, Color.WHITE, Vector2(0.035, 0.06), Vector2(0.18, 0.26), {"gravity": 0.0, "drag": 0.01, "glow": 1.4})
var _orb := ParticleStyle.make(ParticleStyle.Tile.GLOW, Color.WHITE, Vector2(0.4, 0.5), Vector2(0.06, 0.09), {"gravity": 0.0, "glow": 1.0})
var _flame := ParticleStyle.make(ParticleStyle.Tile.FLAME, Color(1.0, 0.40, 0.06), Vector2(0.30, 0.14), Vector2(0.20, 0.34),
		{"last": Color(0.62, 0.03, 0.04), "frames": 4, "gravity": 2.0, "drag": 2.0, "glow": 1.1})
var _arc := ParticleStyle.make(ParticleStyle.Tile.ARC, Color(0.42, 0.72, 1.0), Vector2(0.30, 0.50), Vector2(0.05, 0.11),
		{"last": SpellFx.VIOLET, "frames": 4, "gravity": 0.0, "glow": 1.6})
var _rune := ParticleStyle.make(ParticleStyle.Tile.RUNE, Color.WHITE, Vector2(0.24, 0.14), Vector2(0.5, 0.9), {"frames": 8, "gravity": 1.5, "drag": 1.0, "glow": 1.3})
var _flake := ParticleStyle.make(ParticleStyle.Tile.FLAKE, Color(0.45, 0.88, 1.0), Vector2(0.08, 0.13), Vector2(0.25, 0.34),
		{"last": SpellFx.VIOLET, "gravity": 0.0, "drag": 0.01, "glow": 1.2})
var _wisp := ParticleStyle.make(ParticleStyle.Tile.WISP, Color(0.20, 0.78, 0.92), Vector2(0.45, 0.85), Vector2(0.35, 0.6),
		{"last": SpellFx.VIOLET, "frames": 4, "gravity": 1.6, "drag": 1.5, "glow": 0.8})
var _fizzle := ParticleStyle.make(ParticleStyle.Tile.SMOKE, Color(0.30, 0.24, 0.62), Vector2(0.1, 0.32), Vector2(0.4, 0.7),
		{"frames": 4, "gravity": 0.8, "drag": 2.0, "glow": 0.2, "wind": 1.0})


func _init(caster: SpellCaster) -> void:
	_caster = caster
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ring = _part(TimedEffect.ground_plane(), &"circle")
	_band = _part(VfxMeshes.rune_band(12), &"runes")
	_band.custom_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 5, 6))


## Godot bật lại _process khi node vào cây nên phải tắt ở đây chứ không phải trong _init.
func _ready() -> void:
	set_process(false)


func begin(spell: SpellDef) -> void:
	_tint = spell.color
	_kind = spell.id
	for style: ParticleStyle in [_mote, _orb, _rune]:
		style.color = spell.color
	_fading = 0.0
	_interrupted = false
	_gather_wait = 0.0
	_ring.set_instance_shader_parameter(&"tint", _tint)
	_ring.set_instance_shader_parameter(&"fade", 0.0)
	_band.set_instance_shader_parameter(&"burst", 0.0)
	_band.visible = true
	_ring.visible = true
	if _light:
		_light.release()
	_light = _caster.vfx.lights.hold(_caster.player.hand_point(), _tint, 0.0, 5.0, VfxLights.Priority.CAST)
	set_process(true)
	_process(0.0)


func finish(released: bool) -> void:
	if not is_processing() or _fading > 0.0:
		return
	_fading = FADE_OUT
	_interrupted = not released
	_light.release()
	_light = null
	if _interrupted:
		_caster.vfx.burst(_fizzle, 5, _caster.player.hand_point(), Vector3.UP * 0.4, 0.8)


func _exit_tree() -> void:
	if _light:
		_light.release()
		_light = null


func _process(delta: float) -> void:
	var player := _caster.player
	var at := player.get_global_transform_interpolated().origin
	var body := player as CharacterBody3D
	var up := body.get_floor_normal() if body and body.is_on_floor() else Vector3.UP
	_ring.transform = Transform3D(Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, _caster.vfx.clock * 0.7) * Basis.from_scale(Vector3.ONE * 1.45),
			at + up * 0.14)
	_band.position = at
	if _fading > 0.0:
		_fading -= delta
		var gone := clampf(1.0 - _fading / FADE_OUT, 0.0, 1.0)
		_ring.set_instance_shader_parameter(&"fade", gone)
		_band.set_instance_shader_parameter(&"burst", gone if not _interrupted else 0.0)
		_band.set_instance_shader_parameter(&"reveal", 1.0 - gone)
		if _fading <= 0.0:
			_ring.visible = false
			_band.visible = false
			set_process(false)
		return
	var k := _caster.cast_progress()
	_ring.set_instance_shader_parameter(&"reveal", minf(k * 1.5, 1.0))
	_band.set_instance_shader_parameter(&"reveal", k * 1.3)
	_band.set_instance_shader_parameter(&"tint", _tint)
	_band.set_instance_shader_parameter(&"band", Vector4(0.85 - k * 0.1, 0.35 + k * 0.85, 0.17, 0.55))
	var hand: Vector3 = player.hand_point()
	_light.position = hand
	_light.energy = 2.6 * k * randf_range(0.85, 1.1)
	_orb.size = Vector2(0.35, 0.45) * (0.4 + k * 1.3)
	_gather_wait -= delta
	if _gather_wait <= 0.0:
		_gather_wait = GATHER_INTERVAL
		_gather(k, at, hand)


func _gather(k: float, feet: Vector3, hand: Vector3) -> void:
	var vfx := _caster.vfx
	var offset := VfxParticles.random_direction(_rng) * 0.55
	# Xoáy vào chứ không đâm thẳng: có thêm vận tốc ngang.
	vfx.burst(_mote, 1, hand + offset, -offset / 0.22 + offset.cross(Vector3.UP) * 3.0, 0.0)
	vfx.burst(_orb, 1, hand)
	var turn := randf() * TAU
	var side := Vector3(sin(turn), 0, cos(turn))
	match _kind:
		&"fireball":
			_flame.size = Vector2(0.22, 0.12) * (1.0 + k * 1.8)
			vfx.burst(_flame, 1, hand, Vector3.UP * 0.4, 0.4, 0.06)
			vfx.burst(_mote, 1, feet + side * 0.9 + Vector3.UP * 0.1, (hand - feet - side * 0.9) * 3.4, 0.2)
		&"chain_lightning":
			vfx.burst(_arc, 1, hand, Vector3.ZERO, 0.2, 0.12)
			if randf() < 0.30 + k * 0.4:
				vfx.bolt(feet + side * randf_range(0.6, 1.3) + Vector3.UP * randf_range(0.0, 2.6), hand, _tint, 0.035, 0.16, 0.0, 0.09)
		&"ward":
			if randf() < 0.5:
				vfx.burst(_rune, 1, feet + side * 0.95 + Vector3.UP * 0.1, Vector3.UP * 1.4, 0.1)
		&"summon_wolf":
			vfx.burst(_flake, 1, feet + side * 1.5 + Vector3.UP * 0.2, side.cross(Vector3.UP) * 3.5 - side * 2.0 + Vector3.UP, 0.2)
			if randf() < 0.4:
				vfx.burst(_wisp, 1, feet + side * 0.9 + Vector3.UP * 0.3, Vector3.UP * 0.8, 0.2)
		&"gungnir":
			if randf() < 0.7:
				vfx.burst(_rune, 1, feet + side * randf_range(0.5, 1.4) + Vector3.UP * 0.1, Vector3.UP * (1.5 + k * 3.0), 0.1)
		&"fimbulvetr": # hơi lạnh bị hút từ ngoài vào trước khi bung ra
			for i in 3:
				var out := side.rotated(Vector3.UP, i * 2.1)
				vfx.burst(_flake, 1, feet + out * 3.2 + Vector3.UP * randf_range(0.1, 1.6), -out * 9.0 + out.cross(Vector3.UP) * 3.0, 0.2)


func _part(mesh: Mesh, id: StringName) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _caster.vfx.material(id)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	add_child(node)
	_caster.vfx.warm(node)
	return node
