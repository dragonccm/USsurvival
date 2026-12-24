class_name MagicAir
extends Node3D
## Không khí huyền ảo: phấn vàng ban ngày, đom đóm và ma trơi ban đêm, lá Yggdrasil rơi, tàn rune ở đền, sương là đà.
## Không có đèn thật; hạt bám theo tâm nhìn, lượng theo giờ, thời tiết và mức đồ hoạ.

const MIST_SIZE := Vector3(120, 30, 120)
const MIST_DENSITY := 0.085
const RUIN_SIGHT := 95.0
const WARM_FRAMES := 8

var _pollen: GPUParticles3D
var _fireflies: GPUParticles3D
var _wisps: GPUParticles3D
var _leaves: GPUParticles3D
var _embers: GPUParticles3D
var _mist := FogVolume.new()
var _mist_material := ShaderMaterial.new()
var _drift := Vector2.ZERO
var _warm_left := WARM_FRAMES


func setup(waves: OceanWaves, ruin: Vector3) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_pollen = _emitter(280, 9.0, Vector3(14, 3.2, 14), 0.10, {"halo": 0.35})
	_fireflies = _emitter(170, 8.0, Vector3(16, 1.5, 16), 0.26, {"halo": 0.45, "blink": 1.0})
	_wisps = _emitter(9, 12.0, Vector3(26, 1.4, 26), 0.85, {"halo": 0.45, "blink": 0.5})
	_leaves = _emitter(70, 15.0, Vector3(26, 5, 26), 0.17, {"leaf": 1.0})
	_embers = _emitter(80, 7.0, Vector3(13, 0.5, 13), 0.11, {"halo": 0.40, "blink": 0.4})
	_move(_pollen, Vector3(0, 0.05, 0), 0.35)
	_move(_fireflies, Vector3(0, 0.05, 0), 0.8)
	_move(_wisps, Vector3(0, 0.08, 0), 0.5)
	_move(_leaves, Vector3(0, -0.75, 0), 0.45)
	_move(_embers, Vector3(0, 0.45, 0), 0.25)
	_embers.position = ruin + Vector3.UP * 0.6

	_mist_material.shader = preload("res://shaders/ground_mist.gdshader")
	_mist_material.set_shader_parameter("height_map", waves.depth_texture())
	_mist_material.set_shader_parameter("map_extent", OceanWaves.MAP_EXTENT)
	_mist_material.set_shader_parameter("noise_tex", preload("res://shaders/textures/noise.png"))
	_mist.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	_mist.size = MIST_SIZE
	_mist.material = _mist_material
	add_child(_mist)


func update(delta: float, center: Vector3, sun_height: float, night: float, weather: WeatherBlend, wind: Vector2, air: Color) -> void:
	_warm_left = maxi(_warm_left - 1, 0)
	var calm := (1.0 - weather.rain) * (1.0 - weather.snow)
	var push := Vector3(wind.x, 0, wind.y) * weather.wind_strength
	_drive(_pollen, center + Vector3.UP * 1.8, (1.0 - night) * calm, Vector3(1.0, 0.72, 0.26) * 2.6, push * 1.2)
	_drive(_fireflies, center + Vector3.UP * 0.9, night * calm, Vector3(0.95, 0.90, 0.22) * 4.5, push * 0.4)
	_drive(_wisps, center + Vector3.UP * 1.2, night * calm, Vector3(0.22, 0.85, 1.0) * 1.3, push * 0.4)
	_drive(_leaves, center + Vector3.UP * 7.0, calm, Vector3(1.0, 0.72, 0.20).lerp(Vector3(0.20, 0.95, 0.80), night) * lerpf(0.75, 1.1, night), push * 2.5)
	var near_ruin := center.distance_to(_embers.position) < RUIN_SIGHT
	_drive(_embers, _embers.position, lerpf(0.35, 1.0, night) * calm if near_ruin else 0.0, Vector3(0.22, 0.80, 1.0) * lerpf(1.2, 2.4, night), push * 0.3)

	# Sương dày lúc rạng đông, chạng vạng và đêm; trưa gần như tan.
	var amount := lerpf(0.03, 1.0, 1.0 - smoothstep(0.08, 0.50, sun_height)) * lerpf(1.0, 0.36, night) * (1.0 - weather.wind_strength * 0.75)
	_mist.visible = Graphics.value("fog_volume") and amount > 0.06 # gần trưa sương tan hẳn, khỏi tốn GPU
	if not _mist.visible:
		return
	_drift = (_drift + wind * delta * 0.0035).posmod(1.0)
	_mist.global_position = center
	_mist_material.set_shader_parameter("amount", amount * MIST_DENSITY)
	_mist_material.set_shader_parameter("drift", _drift)
	_mist_material.set_shader_parameter("tint", Vector3(1.0, 0.92, 0.86).lerp(Vector3(0.82, 0.92, 1.0), smoothstep(0.1, 0.4, sun_height) + night))
	_mist_material.set_shader_parameter("glow", Vector3(air.r, air.g, air.b) * 0.3)


func _drive(p: GPUParticles3D, at: Vector3, amount: float, glow: Vector3, push: Vector3) -> void:
	amount *= Graphics.value("motes")
	# Chỉ ẩn hiện, không tắt emitting: bật lại là chạy bù 8-12 giây hạt trong một khung, khựng chừng 20 ms lúc trời vừa tối.
	# Hạt đang ẩn không được mô phỏng. Mấy khung đầu hiện hết để lần chạy bù duy nhất nằm trong lúc nạp.
	p.visible = amount > 0.03 or _warm_left > 0
	if not p.visible:
		return
	p.amount_ratio = clampf(amount, 0.05, 1.0)
	p.global_position = at
	var process := p.process_material as ParticleProcessMaterial
	process.gravity = push * 0.25
	(p.draw_pass_1.surface_get_material(0) as ShaderMaterial).set_shader_parameter("glow", glow)


func _move(p: GPUParticles3D, velocity: Vector3, swirl: float) -> void:
	var process := p.process_material as ParticleProcessMaterial
	process.direction = velocity.normalized()
	process.spread = 25.0
	process.initial_velocity_min = velocity.length() * 0.7
	process.initial_velocity_max = velocity.length() * 1.3
	process.turbulence_enabled = true
	process.turbulence_noise_strength = swirl
	process.turbulence_noise_scale = 2.2
	process.turbulence_influence_min = 0.04
	process.turbulence_influence_max = 0.12


func _emitter(amount: int, lifetime: float, area: Vector3, size: float, look: Dictionary) -> GPUParticles3D:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = area
	process.scale_min = 0.5
	process.scale_max = 1.3
	var fade := Gradient.new()
	fade.offsets = [0.0, 0.18, 0.8, 1.0]
	fade.colors = [Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)]
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	ramp.width = 32
	process.color_ramp = ramp
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/motes.gdshader")
	for key: String in look:
		mat.set_shader_parameter(key, look[key])
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = mat
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.preprocess = lifetime
	p.local_coords = false
	p.process_material = process
	p.draw_pass_1 = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3.ONE * -40, Vector3.ONE * 80)
	p.visible = false
	add_child(p)
	return p
