class_name Precipitation
extends Node3D
## Mưa và tuyết: hai hệ hạt GPU bám theo camera, lượng hạt theo thời tiết.

const AREA := Vector3(17, 8, 17)
const RAIN_AMOUNT := 2600
const SNOW_AMOUNT := 5000

const WARM_FRAMES := 8
const SNOW_CARRY := 0.12 ## nhiễu loạn hãm bông tuyết: gió chỉ đưa đi chừng này phần quãng đường tính theo vận tốc đầu

var _warm_left := WARM_FRAMES
var _rain: GPUParticles3D
var _snow: GPUParticles3D


func setup() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rain = _emitter(RAIN_AMOUNT, 0.95, Vector2(0.016, 0.75), 0.0)
	_snow = _emitter(SNOW_AMOUNT, 4.5, Vector2(0.065, 0.065), 1.0)


func update(center: Vector3, wind: Vector2, weather: WeatherBlend, brightness: Color) -> void:
	_warm_left = maxi(_warm_left - 1, 0)
	var push := Vector3(wind.x, 0, wind.y) * weather.wind_strength
	_drive(_rain, center, weather.rain, push * 9.0 + Vector3.DOWN * 19.0, brightness, 1.0)
	_drive(_snow, center, weather.snow, push * 13.0 + Vector3.DOWN * 2.6, brightness + Color(0.22, 0.32, 0.42) * weather.dusk, SNOW_CARRY)


func _drive(p: GPUParticles3D, center: Vector3, amount: float, velocity: Vector3, brightness: Color, carry: float) -> void:
	# Chỉ ẩn hiện chứ không tắt emitting: bật lại là chạy bù cả vòng đời hạt trong một khung, khựng chừng 20 ms.
	# Hạt đang ẩn không được mô phỏng nên không tốn gì. Mấy khung đầu hiện cả hai để biên dịch sẵn shader.
	p.visible = amount > 0.01 or _warm_left > 0
	if not p.visible:
		return
	p.amount_ratio = clampf(amount, 0.05, 1.0)
	# Sinh ngược chiều gió để hạt bay ngang qua người chơi.
	var travel := velocity * p.lifetime * 0.5
	p.global_position = center - Vector3(travel.x, 0, travel.z) * carry + Vector3.UP * (minf(-travel.y, 9.0))
	var process := p.process_material as ParticleProcessMaterial
	process.direction = velocity.normalized()
	process.initial_velocity_min = velocity.length() * 0.85
	process.initial_velocity_max = velocity.length() * 1.15
	(p.draw_pass_1.surface_get_material(0) as ShaderMaterial).set_shader_parameter("light", Vector3(brightness.r, brightness.g, brightness.b))


func _emitter(amount: int, lifetime: float, size: Vector2, flake: float) -> GPUParticles3D:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = AREA
	process.gravity = Vector3.ZERO
	process.spread = 2.0 + flake * 12.0
	process.particle_flag_align_y = flake < 0.5
	if flake > 0.5:
		process.turbulence_enabled = true
		process.turbulence_noise_strength = 1.4
		process.turbulence_noise_scale = 3.0
		process.scale_min = 0.6
		process.scale_max = 1.5
	var quad := QuadMesh.new()
	quad.size = size
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/precipitation.gdshader")
	mat.set_shader_parameter("flake", flake)
	quad.material = mat
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.preprocess = lifetime
	p.local_coords = false
	p.process_material = process
	p.draw_pass_1 = quad
	p.visible = false
	p.fixed_fps = 0
	p.interpolate = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-45, -45, -45), Vector3(90, 90, 90))
	add_child(p)
	return p
