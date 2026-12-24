class_name VfxParticles
extends MultiMeshInstance3D
## Mọi hạt của game trong một MultiMesh vòng tròn: một draw call, không cấp phát khi chơi.
## Đầy thì hạt cũ nhất bị ghi đè.

const CAPACITY := 1024

var _next := 0
var _ends: PackedFloat32Array
var _busy_until := 0.0
var _rng := RandomNumberGenerator.new()


func _init(material: ShaderMaterial) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = Vfx.EVERYWHERE
	multimesh = create_buffer(CAPACITY, material)
	_ends.resize(CAPACITY)
	visible = false


static func create_buffer(count: int, material: ShaderMaterial) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = VfxMeshes.card()
	mm.mesh.material = material
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3(0, -100, 0.01)), Vector3.ZERO))
	return mm


## Bắn count hạt từ một điểm. velocity là hướng chung, spread là phần ngẫu nhiên (m/s), jitter là lệch vị trí (m).
func burst(style: ParticleStyle, count: int, at: Vector3, velocity: Vector3, spread: float, now: float, jitter := 0.0) -> void:
	for i in count:
		var dir := random_direction(_rng)
		var push := velocity * _rng.randf_range(0.55, 1.15) + dir * spread * _rng.randf_range(0.35, 1.0)
		var life := _rng.randf_range(style.life.x, style.life.y)
		write(multimesh, _next, style, at + random_direction(_rng) * jitter * _rng.randf(), push, now, life)
		_ends[_next] = now + life
		_busy_until = maxf(_busy_until, now + life)
		_next = (_next + 1) % CAPACITY


static func write(mm: MultiMesh, index: int, style: ParticleStyle, at: Vector3, velocity: Vector3, born: float, life: float) -> void:
	# Ma trận không phải phép biến hình: các cột chở tham số cho vfx_particle.gdshader.
	mm.set_instance_transform(index, Transform3D(Basis(velocity,
			Vector3(style.gravity, style.drag, style.size.x), Vector3(style.size.y, born, life)), at))
	mm.set_instance_color(index, Color(style.color.r, style.color.g, style.color.b, style.glow))
	mm.set_instance_custom_data(index, Color(style.packed_tile(), style.packed_last(), style.stretch, style.wind))


static func random_direction(rng: RandomNumberGenerator) -> Vector3:
	var z := rng.randf_range(-1.0, 1.0)
	var a := rng.randf() * TAU
	var r := sqrt(1.0 - z * z)
	return Vector3(r * cos(a), z, r * sin(a))


func active_count(now: float) -> int:
	var total := 0
	for end in _ends:
		if end > now:
			total += 1
	return total


func is_idle(now: float) -> bool:
	return now >= _busy_until
