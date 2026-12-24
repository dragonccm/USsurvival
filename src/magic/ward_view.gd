class_name WardView
extends Node3D
## Phần nhìn của Khiên Cổ Ngữ. Chỉ đọc state.ward mỗi khung hình, nên khiên do đồng đội ban
## hay do máy chủ đồng bộ về đều hiện đúng mà không cần thông báo riêng.

const TINT := Color(0.36, 0.78, 1.0)
const RISE_TIME := 0.35
const SHATTER_TIME := 0.55
const FADE_TIME := 0.5
const EXPIRY_MARGIN := 0.15
const CENTER := Vector3(0, 0.98, 0)

var _caster: SpellCaster
var _shell: MeshInstance3D
var _band: MeshInstance3D
var _last := 0.0
var _last_time := 0.0
var _full := 1.0 ## lượng lúc mới dựng, để biết khiên còn mấy phần
var _rise := 0.0
var _leaving := 0.0
var _shattering := false
var _ripple := Vector4(0, 0, -1, 10)


func _init(caster: SpellCaster) -> void:
	_caster = caster
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_shell = _part(VfxMeshes.shell(0.92, 2.25), &"shell")
	_band = _part(VfxMeshes.rune_band(9), &"runes")
	_band.custom_aabb = AABB(Vector3(-4, -2, -4), Vector3(8, 6, 8))
	_shell.extra_cull_margin = 2.0


func _ready() -> void:
	Events.combat_hit.connect(_on_hit)


func _process(delta: float) -> void:
	if not _caster.vfx.is_warm():
		return
	var ward: float = _caster.player.state.ward
	if ward > _last + 0.01:
		_raise(ward)
	elif ward < _last - 0.01 and ward > 0.0:
		_ripple.w = 0.0
	elif ward <= 0.0 and _last > 0.0:
		_leave()
	_last = ward
	_last_time = _caster.player.state.ward_time
	if _shell.visible:
		_animate(delta, ward)


func _raise(ward: float) -> void:
	_full = ward
	_rise = 0.0
	_leaving = 0.0
	_shattering = false
	_ripple = Vector4(0, 1, 0, 0)
	_shell.visible = true
	_band.visible = true
	_shell.set_instance_shader_parameter(&"shatter", 0.0)
	_band.set_instance_shader_parameter(&"burst", 0.0)


## Hết giờ thì mờ đi; khung hình trước còn nhiều giờ mà nay cạn nghĩa là bị đánh vỡ.
func _leave() -> void:
	_shattering = _last_time > EXPIRY_MARGIN
	_leaving = SHATTER_TIME if _shattering else FADE_TIME
	if _shattering:
		SpellFx.ward_broken(_caster.vfx, _caster.player.global_position + CENTER, TINT)


func _animate(delta: float, ward: float) -> void:
	var at := _caster.player.get_global_transform_interpolated().origin
	_rise = minf(_rise + delta / RISE_TIME, 1.0)
	_ripple.w += delta
	var alpha := 1.0
	if _leaving > 0.0:
		_leaving -= delta
		var gone := clampf(1.0 - _leaving / (SHATTER_TIME if _shattering else FADE_TIME), 0.0, 1.0)
		if _shattering:
			_shell.set_instance_shader_parameter(&"shatter", maxf(gone, 0.02))
			_band.set_instance_shader_parameter(&"burst", gone)
		else:
			alpha = 1.0 - gone
		if _leaving <= 0.0:
			_shell.visible = false
			_band.visible = false
			return
	var tint := Color(TINT, alpha * 0.8)
	var grown := 1.0 - pow(1.0 - _rise, 3.0)
	_shell.position = at + CENTER
	_shell.scale = Vector3(1.0, lerpf(0.1, 1.0, grown), 1.0)
	_shell.set_instance_shader_parameter(&"tint", tint)
	_shell.set_instance_shader_parameter(&"strength", clampf(ward / _full, 0.0, 1.0))
	_shell.set_instance_shader_parameter(&"ripple", _ripple)
	_band.position = at
	_band.set_instance_shader_parameter(&"tint", tint)
	_band.set_instance_shader_parameter(&"band", Vector4(1.12, lerpf(0.1, 1.05, grown), 0.125, 0.16))
	# Chữ rune tắt dần theo phần khiên đã mất: nhìn là biết còn đỡ được bao nhiêu.
	_band.set_instance_shader_parameter(&"reveal", grown * clampf(ward / _full, 0.12, 1.0) if not _shattering else 1.0)


func _on_hit(at: Vector3, _outcome: int, _amount: float, target: Node3D) -> void:
	if target != _caster.player or not _shell.visible:
		return
	var toward := at - (_caster.player.global_position + CENTER)
	if toward.length() > 0.05:
		toward = toward.normalized()
		_ripple = Vector4(toward.x, toward.y, toward.z, 0.0)


func _part(mesh: Mesh, id: StringName) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _caster.vfx.material(id)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	add_child(node)
	_caster.vfx.warm(node)
	return node
