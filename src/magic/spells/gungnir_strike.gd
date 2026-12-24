class_name GungnirStrike
extends Node3D
## Một lần Gungnir rơi: mây rune xoay mở trên trời, cột sáng khép lại, giáo lao xuống, sóng xung kích, rồi giáo cắm đó
## giữa những chữ rune bay và tan dần trên nền đất nung.

const WARN := 0.60 ## giây vòng rune báo trước
const FALL := 0.13
const LINGER := 1.5
const HEIGHT := 46.0
const LENGTH := 5.2
const GATE := 7.0 ## m, cao độ vòng rune trên trời: còn nằm trong khung hình khi ngắm xa
const GOLD := Color(1.0, 0.62, 0.16)
const AMBER := Color(1.0, 0.36, 0.05)
const SKY := Color(0.26, 0.55, 1.0)
const EDGE := 0.55
const KNOCKBACK := 7.0

static var _mesh: ArrayMesh
static var _material: ShaderMaterial
static var _spark := ParticleStyle.make(ParticleStyle.Tile.STREAK, GOLD, Vector2(0.11, 0.02), Vector2(0.35, 0.95), {"last": AMBER, "stretch": 0.055, "gravity": -13.0, "drag": 1.4, "glow": 1.6})
static var _mote := ParticleStyle.make(ParticleStyle.Tile.EMBER, GOLD, Vector2(0.12, 0.02), Vector2(0.8, 1.9), {"last": AMBER, "gravity": 1.8, "drag": 1.5, "glow": 1.5})
static var _fall := ParticleStyle.make(ParticleStyle.Tile.STREAK, Color(0.45, 0.70, 1.0), Vector2(0.09, 0.03), Vector2(0.18, 0.30), {"last": GOLD, "stretch": 0.05, "gravity": -30.0, "drag": 0.1, "glow": 1.4})
static var _rune := ParticleStyle.make(ParticleStyle.Tile.RUNE, GOLD, Vector2(0.46, 0.24), Vector2(1.0, 2.0), {"last": AMBER, "frames": 8, "gravity": 0.7, "drag": 1.3, "glow": 1.4})
static var _flash := ParticleStyle.make(ParticleStyle.Tile.GLOW, Color(1.0, 0.50, 0.10), Vector2(4.0, 9.5), Vector2(0.24, 0.30), {"gravity": 0.0, "glow": 1.0})
static var _star := ParticleStyle.make(ParticleStyle.Tile.STAR, Color(1.0, 0.62, 0.20), Vector2(5.0, 1.0), Vector2(0.16, 0.20), {"gravity": 0.0, "glow": 1.7})
static var _dust := ParticleStyle.make(ParticleStyle.Tile.SMOKE, Color(0.66, 0.34, 0.14), Vector2(0.5, 1.35), Vector2(0.5, 1.1), {"last": Color(0.24, 0.10, 0.36), "frames": 4, "gravity": 0.6, "drag": 3.0, "glow": 0.25, "wind": 0.6})
static var _rock := ParticleStyle.make(ParticleStyle.Tile.DIRT, Color(0.36, 0.23, 0.14), Vector2(0.26, 0.14), Vector2(0.7, 1.3), {"gravity": -15.0, "drag": 0.4, "glow": 0.0})

var _vfx: Vfx
var _spear := MeshInstance3D.new()
var _halo := MeshInstance3D.new()
var _gate := MeshInstance3D.new() ## vòng rune trên trời
var _band := MeshInstance3D.new() ## chữ rune xoay quanh giáo đã cắm
var _player: Node3D
var _spell: SpellDef
var _at := Vector3.ZERO
var _age := 0.0
var _landed := false


func _init(vfx: Vfx) -> void:
	_vfx = vfx
	if _mesh == null:
		_mesh = _build_spear()
		_material = ShaderMaterial.new()
		_material.shader = preload("res://shaders/vfx_spear.gdshader")
		_material.set_shader_parameter("noise_tex", preload("res://shaders/textures/noise.png"))
		_material.set_shader_parameter("field", preload("res://assets/textures/vfx/noise.png"))
	var beam := CylinderMesh.new()
	beam.top_radius = 1.0
	beam.bottom_radius = 0.55
	beam.height = HEIGHT
	beam.radial_segments = 12
	beam.rings = 1
	beam.cap_top = false
	beam.cap_bottom = false
	_spear.mesh = _mesh
	_spear.basis = Basis(Vector3.RIGHT, 0.13) * Basis(Vector3.BACK, 0.10) # cắm hơi nghiêng: vừa được ném chứ không phải trồng
	_halo.mesh = beam
	_halo.position.y = HEIGHT * 0.5
	_halo.set_instance_shader_parameter(&"halo", 1.0)
	for part: MeshInstance3D in [_spear, _halo]:
		part.material_override = _material
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.extra_cull_margin = 4.0
		add_child(part)
	_gate.mesh = TimedEffect.ground_plane()
	_gate.material_override = vfx.material(&"circle")
	_gate.position.y = GATE
	_gate.set_instance_shader_parameter(&"tint", GOLD)
	_band.mesh = VfxMeshes.rune_band(12)
	_band.material_override = vfx.material(&"runes")
	_band.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 7, 8))
	_band.set_instance_shader_parameter(&"tint", GOLD)
	for part: MeshInstance3D in [_gate, _band]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)
	visible = false


func _ready() -> void:
	set_physics_process(false)


func call_down(player: Node3D, spell: SpellDef, at: Vector3) -> void:
	_player = player
	_spell = spell
	_at = at
	_age = 0.0
	_landed = false
	transform = Transform3D(Basis.IDENTITY, at)
	visible = true
	_spear.visible = false
	_halo.visible = true
	_gate.visible = true
	_band.visible = false
	_fade(_halo, 0.0)
	_fade(_spear, 0.0)
	_gate.set_instance_shader_parameter(&"fade", 0.0)
	_vfx.ground_circle(at, spell.power, GOLD, WARN + 1.1)
	_vfx.ground_circle(at + Vector3.UP * 0.05, spell.power * 0.5, SKY, WARN + 0.8)
	_vfx.lights.flash(at + Vector3.UP * 1.5, GOLD, 5.0, spell.power * 2.2, WARN + 0.1, VfxLights.Priority.CAST)
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	_age += delta
	if not _landed:
		_charge()
		return
	var out := (_age - WARN) / LINGER
	_fade(_spear, clampf((out - 0.45) / 0.55, 0.0, 1.0))
	var sink := clampf(1.0 - out * 3.4, 0.0, 1.0)
	_halo.scale = Vector3(1.7 * sink + 0.05, 1.0, 1.7 * sink + 0.05)
	_fade(_halo, 1.0 - sink)
	_halo.visible = sink > 0.0
	_gate.visible = out < 0.25
	_gate.set_instance_shader_parameter(&"fade", clampf(out * 4.0, 0.0, 1.0))
	_band.set_instance_shader_parameter(&"band", Vector4(1.0 + out * 0.8, 1.2 + out * 1.6, 0.30, 0.22))
	_band.set_instance_shader_parameter(&"reveal", clampf(2.4 - out * 2.4, 0.0, 1.0))
	if out >= 1.0:
		visible = false
		set_physics_process(false)


## Cột sáng khép lại dần: đếm ngược bằng mắt. Trên trời vòng rune mở ra, sáng rơi xuống như mưa.
func _charge() -> void:
	var k := clampf(_age / WARN, 0.0, 1.0)
	var wide := lerpf(2.6, 0.30, k * k)
	_halo.scale = Vector3(wide, 1.0, wide)
	var open := _spell.power * lerpf(0.4, 1.15, 1.0 - pow(1.0 - k, 3.0))
	_gate.transform = Transform3D(Basis(Vector3.UP, _age * 2.4).scaled(Vector3(open, 1.0, open)), Vector3.UP * GATE)
	_gate.set_instance_shader_parameter(&"reveal", minf(k * 1.8, 1.0))
	_vfx.burst(_mote, 2, _at + Vector3.UP * 0.3, Vector3.UP * 3.0, 1.5, _spell.power * 0.7)
	_vfx.burst(_fall, 2, _at + Vector3.UP * GATE, Vector3.DOWN * 22.0, 1.5, _spell.power * 0.8)
	if _age >= WARN - FALL:
		_spear.visible = true
		_spear.position.y = HEIGHT * pow(clampf((WARN - _age) / FALL, 0.0, 1.0), 1.4)
	if _age >= WARN:
		_land()


func _land() -> void:
	_landed = true
	_spear.position.y = 0.0
	_band.visible = true
	var reach := _spell.power
	_vfx.brand(&"gold", _at, Vector3.UP, reach * 1.05)
	_vfx.burst(_flash, 1, _at + Vector3.UP * 1.2)
	_vfx.burst(_star, 1, _at + Vector3.UP * 1.4)
	_vfx.shock(_at, reach * 1.9, GOLD, 0.60, 1.6)
	_vfx.shock(_at, reach * 1.1, SKY, 0.42)
	_vfx.crown(_at, reach * 0.62, 4.6, AMBER, 0.50)
	_vfx.crown(_at, reach * 0.34, 7.0, GOLD, 0.38)
	_vfx.burst(_spark, 56, _at + Vector3.UP * 0.4, Vector3.UP * 6.5, 12.0, 0.4)
	_vfx.burst(_mote, 34, _at + Vector3.UP * 0.6, Vector3.UP * 2.5, 5.0, reach * 0.4)
	_vfx.burst(_rock, 18, _at + Vector3.UP * 0.2, Vector3.UP * 7.0, 5.5, 0.5)
	_vfx.burst(_dust, 9, _at, Vector3.UP * 0.8, reach * 1.7, 0.8)
	_vfx.burst(_rune, 12, _at + Vector3.UP * 0.4, Vector3.UP * 1.2, 3.6, reach * 0.4)
	for i in 8:
		var a := i * TAU / 8.0 + randf() * 0.5
		var foot := _at + Vector3(cos(a), 0.05, sin(a)) * reach * randf_range(0.7, 1.15)
		_vfx.bolt(_at + Vector3.UP * randf_range(1.5, 6.0), foot, GOLD if i % 2 == 0 else SKY, 0.15, 0.8, i * 0.025, 0.36)
	_vfx.lights.flash(_at + Vector3.UP * 2.5, GOLD, 13.0, reach * 5.0, 0.9, VfxLights.Priority.BLAST)
	# Chữ rune bốc lên từ vết nứt khi đất nguội.
	var at := _at
	var vfx := _vfx
	_vfx.linger(3.2, 0.11, func(left: float) -> void:
		var spot := Vector2.from_angle(randf() * TAU) * reach * lerpf(0.25, 0.85, randf())
		vfx.burst(_rune if randf() < 0.45 * left + 0.1 else _mote, 1, at + Vector3(spot.x, 0.25, spot.y), Vector3.UP * 0.9, 0.2))
	if not is_instance_valid(_player):
		return
	if _player.has_method(&"shake"):
		_player.shake(0.85 * clampf(1.3 - _player.global_position.distance_to(_at) / 30.0, 0.2, 1.0))
	SpellArea.strike(_player, _spell, _at, _spell.power, EDGE, KNOCKBACK)


static func _fade(part: MeshInstance3D, amount: float) -> void:
	part.set_instance_shader_parameter(&"fade", amount)


## Mũi giáo ở gốc toạ độ, cán dựng lên trên. Lá giáo dẹt, có hai ngạnh.
static func _build_spear() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array[Vector3] = [Vector3(-0.35, 0.0, 0.0), Vector3(0.55, 0.40, 0.13), Vector3(1.05, 0.52, 0.16), Vector3(1.30, 0.20, 0.12), Vector3(1.42, 0.42, 0.10), Vector3(1.60, 0.13, 0.13), Vector3(LENGTH, 0.10, 0.10), Vector3(LENGTH + 0.5, 0.0, 0.0)]
	const SIDES := 6
	for r in rows.size() - 1:
		for s in SIDES:
			var a := s * TAU / SIDES
			var b := (s + 1) * TAU / SIDES
			var low := rows[r]
			var high := rows[r + 1]
			var q: Array[Vector3] = [Vector3(cos(a) * low.y, low.x, sin(a) * low.z), Vector3(cos(b) * low.y, low.x, sin(b) * low.z),
				Vector3(cos(b) * high.y, high.x, sin(b) * high.z), Vector3(cos(a) * high.y, high.x, sin(a) * high.z)]
			for i: int in [0, 2, 1, 0, 3, 2]:
				tool.add_vertex(q[i])
	tool.generate_normals()
	return tool.commit()
