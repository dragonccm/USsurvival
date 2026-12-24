extends Node
## Mức đồ hoạ. Mặc định "medium" được cân cho GTX 1650 4 GB ở 1080p.
## World/Sky gọi register_*; đổi mức thì mọi thứ đã đăng ký được cập nhật ngay.

signal preset_changed(preset: StringName)

const SAVE_PATH := "user://graphics.cfg"
## SSAO tốn khoảng 2.5 ms trên GTX 1650 (kéo theo cả lượt vẽ pháp tuyến), nên chỉ bật ở mức cao;
## các mức khác dựa vào vệt đất sẫm dưới gốc cây (ChunkBuilder) và lòng tán tối vẽ sẵn trong shader.
const PRESETS := {
	&"low": {
		"scale": 0.67, "msaa": Viewport.MSAA_DISABLED, "ssao": false, "fog_volume": false,
		"shadow_distance": 60.0, "shadow_size": 1024, "splits": 2, "view": 0.7, "grass": 0.4, "motes": 0.4,
	},
	&"medium": {
		"scale": 1.0, "msaa": Viewport.MSAA_2X, "ssao": false, "fog_volume": true,
		"shadow_distance": 90.0, "shadow_size": 2048, "splits": 2, "view": 1.0, "grass": 0.8, "motes": 1.0,
	},
	&"high": {
		"scale": 1.0, "msaa": Viewport.MSAA_4X, "ssao": true, "fog_volume": true,
		"shadow_distance": 140.0, "shadow_size": 4096, "splits": 4, "view": 1.35, "grass": 1.0, "motes": 1.0,
	},
}

var preset: StringName = &"medium"
var _environment: Environment
var _sun: DirectionalLight3D


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		var saved := StringName(cfg.get_value("graphics", "preset", "medium"))
		if PRESETS.has(saved):
			preset = saved
	_apply()


func value(key: String) -> Variant:
	return PRESETS[preset][key]


func set_preset(id: StringName, save := true) -> void:
	if not PRESETS.has(id):
		push_error("Không có mức đồ hoạ: %s" % id)
		return
	preset = id
	_apply()
	if save:
		var cfg := ConfigFile.new()
		cfg.set_value("graphics", "preset", String(id))
		cfg.save(SAVE_PATH)
	preset_changed.emit(id)


func cycle_preset() -> void:
	var ids := PRESETS.keys()
	set_preset(ids[(ids.find(preset) + 1) % ids.size()])


func register_environment(env: Environment, sun: DirectionalLight3D) -> void:
	_environment = env
	_sun = sun
	_apply()


func _apply() -> void:
	var p: Dictionary = PRESETS[preset]
	var vp := get_viewport()
	if vp:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if p.scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = p.scale
		vp.fsr_sharpness = 1.1 # số lớn = dịu hơn; mặc định 0.2 làm cỏ và vỏ cây bị gắt
		vp.msaa_3d = p.msaa
	RenderingServer.directional_shadow_atlas_set_size(p.shadow_size, true)
	RenderingServer.environment_glow_set_use_bicubic_upscale(p.ssao)
	if _environment:
		_environment.ssao_enabled = p.ssao
		_environment.volumetric_fog_enabled = p.fog_volume
	if _sun:
		_sun.directional_shadow_max_distance = p.shadow_distance
		_sun.directional_shadow_mode = (
			DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if p.splits == 4
			else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS)
		# Các mốc phải tăng dần, nếu không một tầng bóng bị bỏ phí.
		_sun.directional_shadow_split_1 = 0.08 if p.splits == 4 else 0.22
		_sun.directional_shadow_split_2 = 0.22
		_sun.directional_shadow_split_3 = 0.5
