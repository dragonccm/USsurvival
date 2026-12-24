class_name IceStar
extends MeshInstance3D
## Sao băng: một mũi tinh thể lao xuống, kéo đuôi hoa tuyết. Trúng đất thì BossHazards lo.

static var _mesh: ArrayMesh

var _fx: BossFx
var _to := Vector3.ZERO
var _height := 0.0
var _life := 1.0
var _age := 0.0


func _init(fx: BossFx) -> void:
	_fx = fx
	if _mesh == null:
		_mesh = BossFx.spike_mesh(77)
	mesh = _mesh
	material_override = fx.materials[&"icespike"]
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false
	set_instance_shader_parameter(&"progress", 0.4)


func _ready() -> void:
	set_process(false)


func fall(to: Vector3, height: float, time: float) -> void:
	_to = to
	_height = height
	_life = time
	_age = 0.0
	visible = true
	set_process(true)
	_process(0.0)


func _process(delta: float) -> void:
	_age += delta
	if _age >= _life:
		visible = false
		set_process(false)
		return
	var k := _age / _life
	var at := _to + Vector3(-0.22, 1.0, 0.12) * _height * (1.0 - k * k)
	# Mũi nhọn chúi xuống: lưới gốc mọc lên theo +Y nên lật ngược.
	transform = Transform3D(Basis(Vector3.RIGHT, PI) * Basis.from_scale(Vector3(1.4, 2.4, 1.4)), at)
	_fx.vfx.burst(BossFx._flake, 3, at, Vector3.UP * 2.0, 0.8, 0.3)
	_fx.vfx.burst(BossFx._streak, 1, at, Vector3.UP * 6.0, 0.6, 0.2)
