class_name DirtBurst
extends GPUParticles3D
## Đất văng khi draugr chui lên hoặc chìm xuống. Mỗi con giữ sẵn một cái, tắt thì không tốn gì.

const RANGE := 40.0

static var _shared_process: ParticleProcessMaterial
static var _clod: PrismMesh


func _init() -> void:
	if _clod == null:
		_build_shared()
	process_material = _shared_process
	draw_pass_1 = _clod
	amount = 44
	lifetime = 0.9
	emitting = false
	visibility_range_end = RANGE
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_aabb = AABB(Vector3(-1.5, -0.5, -1.5), Vector3(3, 2.5, 3))


static func _build_shared() -> void:
	_shared_process = ParticleProcessMaterial.new()
	_shared_process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	_shared_process.emission_sphere_radius = 0.32
	_shared_process.direction = Vector3.UP
	_shared_process.spread = 38.0
	_shared_process.initial_velocity_min = 1.2
	_shared_process.initial_velocity_max = 3.2
	_shared_process.gravity = Vector3(0, -9.0, 0)
	_shared_process.angular_velocity_min = -320.0
	_shared_process.angular_velocity_max = 320.0
	_shared_process.scale_min = 0.4
	_shared_process.scale_max = 1.5
	var soil := StandardMaterial3D.new()
	soil.albedo_color = Color(0.17, 0.12, 0.08)
	soil.roughness = 1.0
	_clod = PrismMesh.new()
	_clod.size = Vector3(0.045, 0.03, 0.04)
	_clod.material = soil
