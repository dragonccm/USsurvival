class_name SkyController
extends Node3D
## Trời, đèn mặt trời/trăng, sương và tông màu theo giờ và thời tiết.
## Một đèn hướng có bóng (nắng hoặc trăng, đổi vai khi cả hai đều tắt) và một đèn phụ không bóng
## giữ ánh trời phản chiếu: tím ban ngày, hồng lúc hoàng hôn, màu cực quang về đêm.

const SUN_ENERGY := 3.7
const MOON_ENERGY := 1.5
const LOWEST_LIGHT := 0.28 ## sin góc nâng thấp nhất của đèn: nắng sớm và chiều vẫn quét được mặt đất phẳng
const AURORA_CYCLE_SEC := 47.0
const FLASH_FADE := 5.0

var environment := Environment.new()
var blessing := 0.0 ## xem World.blessing
var light := DirectionalLight3D.new()
var fill := DirectionalLight3D.new()

var _material := ShaderMaterial.new()
var _drift := Vector2.ZERO
var _time := 0.0
var _flash := 0.0
var _bolt := Vector4(0, 0, -1, 0)
var _next_strike := 3.0
var _rng := RandomNumberGenerator.new()


func setup() -> void:
	_material.shader = preload("res://shaders/sky.gdshader")
	var noise := preload("res://shaders/textures/noise.png")
	_material.set_shader_parameter("noise_tex", noise)
	_material.set_shader_parameter("smooth_noise", noise)
	_material.set_shader_parameter("tree_a", preload("res://shaders/textures/yggdrasil_a.png"))
	_material.set_shader_parameter("tree_b", preload("res://shaders/textures/yggdrasil_b.png"))
	_material.set_shader_parameter("tree_forward", Vector3(IslandGenerator.TREE_DIR.x, 0, IslandGenerator.TREE_DIR.y).normalized())

	var sky := Sky.new()
	sky.sky_material = _material
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_sky_contribution = 0.45
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_white = 7.0
	environment.tonemap_exposure = 0.95
	environment.adjustment_enabled = true
	environment.adjustment_saturation = 1.14
	environment.adjustment_contrast = 1.04
	environment.glow_enabled = true
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	environment.glow_bloom = 0.03
	environment.set_glow_level(2, 0.6)
	environment.set_glow_level(3, 0.6)
	environment.set_glow_level(4, 0.35)
	environment.ssao_radius = 1.6
	environment.ssao_intensity = 2.4
	environment.ssao_light_affect = 0.12
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	environment.fog_sky_affect = 0.0
	environment.fog_aerial_perspective = 0.35
	environment.volumetric_fog_length = 110.0
	environment.volumetric_fog_detail_spread = 1.6
	environment.volumetric_fog_anisotropy = 0.62
	environment.volumetric_fog_ambient_inject = 0.35

	var world_env := WorldEnvironment.new()
	world_env.environment = environment
	add_child(world_env)

	light.shadow_enabled = true
	light.shadow_blur = 0.35
	light.shadow_normal_bias = 2.0
	light.directional_shadow_blend_splits = false
	light.light_angular_distance = 0.0
	light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	light.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(light)
	fill.light_specular = 0.25
	fill.light_volumetric_fog_energy = 0.0
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	fill.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(fill)
	Graphics.register_environment(environment, light)


func update(delta: float, hour: float, night: float, weather: WeatherBlend, wind: Vector2) -> void:
	_time += delta
	_drift = (_drift - wind * delta * (0.0004 + 0.0022 * weather.wind_strength)).posmod(1.0)
	_update_lightning(delta, weather.lightning)

	var sun := DayPalette.sun_direction(hour)
	var moon := DayPalette.moon_direction(hour)
	var cover := weather.cloud_cover
	var murk := weather.murk()
	var gloom := clampf(maxf((cover - 0.45) / 0.55, murk * 0.6), 0.0, 1.0)
	var zenith := DayPalette.sample(DayPalette.ZENITH, sun.y)
	var horizon := DayPalette.sample(DayPalette.HORIZON, sun.y)
	# Trời xấu: rút màu về xám lạnh cùng độ sáng, thấp hơn một chút.
	horizon = _overcast(horizon, gloom, lerpf(0.62, 0.40, weather.rain), weather.fog_tint)
	zenith = _overcast(zenith.lerp(horizon, gloom * 0.55), gloom, 0.80, weather.fog_tint)
	var shade := 1.0 - weather.dusk * smoothstep(-0.10, 0.10, sun.y) # chỉ cần dìm lúc còn mặt trời
	horizon *= lerpf(0.16, 1.0, shade)
	zenith *= lerpf(0.10, 1.0, shade)
	var glow := DayPalette.sample(DayPalette.GLOW, sun.y) * (1.0 - gloom * 0.92)
	var sun_color := DayPalette.sample(DayPalette.SUN, sun.y) * weather.sun_multiplier

	var by_sun := sun.y > -0.03
	var sun_power := smoothstep(-0.03, 0.10, sun.y)
	var moon_power := smoothstep(-0.05, -0.18, sun.y) * smoothstep(0.02, 0.2, moon.y)
	var direction := sun if by_sun else moon
	var tint := sun_color if by_sun else DayPalette.MOONLIGHT * weather.sun_multiplier
	var power := SUN_ENERGY * sun_power if by_sun else MOON_ENERGY * moon_power
	var lifted := Vector3(direction.x, maxf(direction.y, lerpf(LOWEST_LIGHT, direction.y, smoothstep(0.0, 0.4, direction.y))), direction.z).normalized()
	light.basis = Basis.looking_at(-lifted, Vector3.UP if absf(lifted.y) < 0.98 else Vector3.RIGHT)
	light.light_color = _normalized(tint).linear_to_srgb()
	light.light_energy = power * _peak(tint) + _flash * 1.6
	light.visible = light.light_energy > 0.004
	light.light_volumetric_fog_energy = lerpf(0.45, 1.3, smoothstep(0.15, 0.6, sun.y)) * (1.0 - 0.6 * gloom) if by_sun else 0.9

	var curtain := maxf(weather.aurora, blessing) # được ban phước thì trời xấu cũng không tắt hẳn cực quang
	var aurora := curtain * night * (1.0 - smoothstep(0.6, 1.0, cover) * (1.0 - 0.45 * blessing))
	var shift := 0.5 + 0.5 * sin(_time * TAU / AURORA_CYCLE_SEC)
	var aurora_color := DayPalette.AURORA_GREEN.lerp(DayPalette.AURORA_VIOLET, shift * 0.75) * aurora
	RenderingServer.global_shader_parameter_set(&"aurora_glow", Vector3(aurora_color.r, aurora_color.g, aurora_color.b))
	var bounce := _overcast(DayPalette.sample(DayPalette.FILL, sun.y), gloom * 0.7, 0.8, weather.fog_tint) + aurora_color * 0.22
	fill.basis = Basis.looking_at(-Vector3(-sun.x * 0.6, 0.75, 0.75).normalized())
	fill.light_color = _normalized(bounce).linear_to_srgb()
	# Trưa nắng át hết đèn phụ: tắt hẳn để đỡ một lượt tính sáng trên cỏ.
	fill.light_energy = _peak(bounce) * (1.0 - smoothstep(0.25, 0.45, sun.y))
	fill.visible = fill.light_energy > 0.01

	var ambient := DayPalette.sample(DayPalette.AMBIENT, sun.y)
	ambient = _overcast(ambient, gloom * 0.8, 0.85, weather.fog_tint)
	ambient *= lerpf(0.34, 1.0, shade)
	environment.ambient_light_color = ambient.linear_to_srgb()
	# Đêm quầng sáng rộng cho nấm, rune, đom đóm; ngày siết lại để cảnh không bị phủ sữa.
	environment.glow_intensity = lerpf(0.42, 0.90, night)
	environment.glow_hdr_threshold = lerpf(1.25, 0.85, night)
	environment.ambient_light_energy = lerpf(lerpf(0.82, 1.35, smoothstep(-0.10, 0.08, sun.y)), 1.55, smoothstep(0.08, 0.35, sun.y)) * (1.0 + 0.35 * gloom) + _flash * 2.5
	# Rặng đồi càng xa càng ngả lam của đỉnh trời chứ không bạc trắng.
	environment.fog_light_color = (horizon.lerp(zenith, 0.34 * (1.0 - gloom) * smoothstep(0.05, 0.40, sun.y)) + glow * 0.08).linear_to_srgb()
	environment.fog_sun_scatter = 0.12 * (1.0 - gloom) if by_sun else 0.0
	environment.fog_density = 0.0004 + weather.fog_density * 0.36
	environment.volumetric_fog_density = weather.fog_density * 0.75 + 0.0022 * (1.0 - smoothstep(0.1, 0.6, absf(sun.y)))
	# Trời trong thì chừa bầu trời ra cho cây rõ nét; sương đặc phải phủ cả trời để chân trời liền màu.
	environment.volumetric_fog_sky_affect = lerpf(0.3, 1.0, murk)
	environment.volumetric_fog_albedo = weather.fog_tint

	var lit := (horizon * 0.75 + zenith * 0.35 + sun_color * 0.55 * sun_power) if by_sun else (horizon * 1.6 + DayPalette.MOONLIGHT * 0.05 * moon_power)
	var dark := (zenith * 0.55 + horizon * 0.40) * lerpf(1.0, 0.55, gloom * weather.rain)
	_set_colors({
		"zenith_color": zenith, "horizon_color": horizon, "glow_color": glow,
		"sun_color": sun_color * sun_power, "moon_color": Color(0.80, 0.88, 1.0) * moon_power,
		"cloud_light": lit, "cloud_dark": dark,
		"tree_light": tint * power * 0.62, "tree_ambient": ambient * (1.3 + night) + horizon * 0.4,
	})
	_material.set_shader_parameter("sun_dir", sun)
	_material.set_shader_parameter("moon_dir", moon)
	_material.set_shader_parameter("tree_light_dir", direction)
	_material.set_shader_parameter("night", night)
	_material.set_shader_parameter("cloud_cover", cover)
	_material.set_shader_parameter("murk", murk)
	_material.set_shader_parameter("aurora", curtain * (1.0 + 0.35 * blessing))
	_material.set_shader_parameter("crown", blessing)
	_material.set_shader_parameter("aurora_shift", shift)
	_material.set_shader_parameter("flash", _flash)
	_material.set_shader_parameter("bolt", _bolt)
	_material.set_shader_parameter("sky_time", _time)
	_material.set_shader_parameter("cloud_drift", _drift)


func _set_colors(values: Dictionary) -> void:
	for key: String in values:
		var c: Color = values[key]
		_material.set_shader_parameter(key, Vector3(c.r, c.g, c.b))


func _update_lightning(delta: float, amount: float) -> void:
	_flash = maxf(_flash - delta * FLASH_FADE * (0.4 + _flash), 0.0)
	_bolt.w = maxf(_bolt.w - delta * 3.5, 0.0)
	if amount <= 0.01:
		return
	_next_strike -= delta * amount
	if _next_strike > 0.0:
		return
	# Đôi khi chớp kép: khoảng cách ngắn giữa hai lần đánh.
	_next_strike = 0.12 if _rng.randf() < 0.35 else _rng.randf_range(3.0, 9.0)
	_flash = _rng.randf_range(0.35, 1.0)
	var a := _rng.randf() * TAU
	_bolt = Vector4(cos(a), 0.0, sin(a), 1.0)


static func _overcast(c: Color, amount: float, dim: float, tint: Color) -> Color:
	var grey := (c.r * 0.3 + c.g * 0.55 + c.b * 0.15) * dim
	return c.lerp(Color(grey * tint.r, grey * tint.g, grey * tint.b), amount * 0.72)


static func _peak(c: Color) -> float:
	return maxf(maxf(c.r, c.g), maxf(c.b, 0.0001))


static func _normalized(c: Color) -> Color:
	var p := _peak(c)
	return Color(c.r / p, c.g / p, c.b / p)
