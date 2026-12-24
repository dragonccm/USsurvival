class_name VfxBolts
extends MultiMeshInstance3D
## Các tia sét đang chớp, chung một MultiMesh vòng tròn.

const CAPACITY := 24

var _next := 0
var _ends: PackedFloat32Array
var _rng := RandomNumberGenerator.new()


func _init(material: ShaderMaterial) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = Vfx.EVERYWHERE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = VfxMeshes.bolt()
	mm.mesh.surface_set_material(0, material)
	mm.instance_count = CAPACITY
	multimesh = mm
	_ends.resize(CAPACITY)
	forget()
	visible = false


func strike(from: Vector3, to: Vector3, color: Color, width: float, wobble: float, born: float, life: float) -> void:
	multimesh.set_instance_transform(_next, Transform3D(
			Basis(from, to, Vector3(born, life, _rng.randf() * 90.0)), Vector3(width, wobble, 0)))
	multimesh.set_instance_color(_next, color)
	_ends[_next] = born + life
	_next = (_next + 1) % CAPACITY


func active_count(now: float) -> int:
	var total := 0
	for end in _ends:
		if end > now:
			total += 1
	return total


func forget() -> void:
	_ends.fill(0.0)
	for i in CAPACITY:
		multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.ZERO, Vector3.ONE, Vector3(-100, 0.01, 0)), Vector3.ZERO))
