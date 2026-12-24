class_name CraftStation
extends Node3D
## Phần sống của một trạm chế tạo: bấm E để mở bảng hay lấy đồ đã xong, ánh lửa và khói khi đang chạy.
## Hình gỗ đá nằm trong homestead.glb như mọi mảnh nhà khác.

const GROUP := &"craft_station"
const EMBER := Color(1.0, 0.46, 0.14)
## Chỗ sáng và chỗ bốc khói trong toạ độ của trạm; trạm không có ở đây thì không có lửa.
const FIRE_AT: Dictionary[StringName, Vector3] = {&"forge": Vector3(0, 0.62, -0.42), &"cauldron": Vector3(0, 0.92, 0)}
const SMOKE_AT: Dictionary[StringName, Vector3] = {&"forge": Vector3(0, 1.95, 0.12), &"cauldron": Vector3(0, 1.0, 0)}
const GLOW: Dictionary[StringName, Color] = {&"forge": EMBER, &"cauldron": Color(0.55, 0.95, 0.42)}

var kind: StringName

var _vfx: Vfx
var _light: VfxLight
var _heat := 0.0 ## 0..1
var _wait := 0.0
var _coal: MeshInstance3D
var _coal_paint: StandardMaterial3D
var _smoke := ParticleStyle.make(ParticleStyle.Tile.SMOKE, Color(0.42, 0.40, 0.46), Vector2(0.24, 0.85), Vector2(1.4, 2.6),
		{"frames": 4, "glow": 0.0, "gravity": 0.5, "drag": 0.8, "wind": 0.9})
var _steam := ParticleStyle.make(ParticleStyle.Tile.SMOKE, Color(0.70, 0.86, 0.72), Vector2(0.16, 0.55), Vector2(0.8, 1.5),
		{"frames": 4, "glow": 0.15, "gravity": 0.5, "drag": 1.0, "wind": 0.7})
var _spark := ParticleStyle.make(ParticleStyle.Tile.EMBER, Color(1.0, 0.56, 0.16), Vector2(0.04, 0.008), Vector2(0.5, 1.3),
		{"last": Color(0.9, 0.08, 0.04), "gravity": 0.5, "drag": 1.0, "wind": 0.7, "glow": 1.4})


func _init(p_kind: StringName) -> void:
	kind = p_kind
	add_to_group(GROUP)
	add_to_group(Interactor.GROUP)


func _ready() -> void:
	set_process(FIRE_AT.has(kind))
	if not FIRE_AT.has(kind):
		return
	_vfx = Vfx.of(self)
	_coal = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.26 if kind == &"forge" else 0.33
	disc.bottom_radius = disc.top_radius
	disc.height = 0.03
	disc.radial_segments = 8
	disc.rings = 1
	_coal_paint = StandardMaterial3D.new()
	_coal_paint.albedo_color = Color(0.09, 0.05, 0.05) if kind == &"forge" else Color(0.16, 0.24, 0.10)
	_coal_paint.emission_enabled = true
	_coal_paint.emission = GLOW[kind]
	_coal_paint.emission_energy_multiplier = 0.0
	disc.material = _coal_paint
	_coal.mesh = disc
	_coal.position = FIRE_AT[kind] - Vector3(0, 0.05, 0)
	_coal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_coal)


func _exit_tree() -> void:
	if _light:
		_light.release()
		_light = null


func _craft() -> Crafting:
	return get_tree().get_first_node_in_group(Crafting.GROUP) as Crafting


func interact_prompt() -> String:
	var craft := _craft()
	if craft:
		for id: Variant in craft.done_at(self):
			return "Lấy %s" % RecipeCatalog.output_name(StringName(id)).to_lower()
	return "Dùng %s" % RecipeCatalog.STATION_NAMES[kind].to_lower()


func interact(player: Node3D) -> void:
	var craft := _craft()
	if craft and craft.collect(self):
		return
	if player.get(&"is_local"):
		Events.station_opened.emit(kind)


func _process(delta: float) -> void:
	var craft := _craft()
	var working := craft != null and craft.is_working(self)
	_heat = move_toward(_heat, 1.0 if working else 0.0, delta * (0.9 if working else 0.35))
	if _heat <= 0.0:
		_exit_tree()
		_coal_paint.emission_energy_multiplier = 0.0
		return
	var pulse := 1.0 + 0.14 * sin(_vfx.clock * 7.0) + 0.08 * sin(_vfx.clock * 19.0)
	_coal_paint.emission_energy_multiplier = _heat * pulse * (3.2 if kind == &"forge" else 0.9)
	var at := global_transform * FIRE_AT[kind]
	if _light == null:
		_light = _vfx.lights.hold(at - global_basis.z * 0.35, GLOW[kind], 0.0, 7.0 if kind == &"forge" else 4.0, VfxLights.Priority.HEARTH)
	_light.energy = _heat * pulse * (4.0 if kind == &"forge" else 1.1)
	_wait -= delta
	if _wait > 0.0 or not working:
		return
	_wait = randf_range(0.12, 0.3)
	var top := global_transform * SMOKE_AT[kind]
	if kind == &"forge":
		_vfx.burst(_smoke, 1, top, Vector3.UP * 0.9, 0.25, 0.08)
		_vfx.burst(_spark, 2, at - global_basis.z * 0.1, Vector3.UP * 0.9 - global_basis.z * 0.6, 0.7, 0.14)
	else:
		_vfx.burst(_steam, 2, top, Vector3.UP * 0.6, 0.25, 0.2)
