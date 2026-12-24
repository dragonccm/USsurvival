class_name ScorchMark
extends Decal
## Dấu in trên đất: phần sáng nguội trong vài giây, vệt tan chậm hơn. Mỗi kiểu một bộ ảnh; ảnh gán sẵn từ lúc nạp
## vì đổi ảnh giữa chừng bắt engine ghép lại cả tấm decal chung.

class Look:
	var albedo: Texture2D
	var glow: Texture2D
	var energy := 3.0
	var life := 14.0
	var ember := 3.5 ## giây phần sáng nguội
	var fade := 4.0 ## giây vệt tan
	var tone := Color.WHITE

	func _init(p_albedo: Texture2D, p_glow: Texture2D, p_energy: float, p_life: float, p_ember: float, p_fade: float, p_tone := Color.WHITE) -> void:
		albedo = p_albedo
		glow = p_glow
		energy = p_energy
		life = p_life
		ember = p_ember
		fade = p_fade
		tone = p_tone


static var LOOKS: Dictionary[StringName, Look] = {
	&"fire": Look.new(preload("res://shaders/vfx_scorch.png"), preload("res://shaders/vfx_scorch_glow.png"), 3.4, 14.0, 4.0, 4.0),
	&"gold": Look.new(preload("res://assets/textures/vfx/brand_gold.png"), preload("res://assets/textures/vfx/brand_gold_glow.png"), 4.0, 11.0, 7.0, 3.0),
	&"frost": Look.new(preload("res://assets/textures/vfx/brand_frost.png"), preload("res://assets/textures/vfx/brand_frost_glow.png"), 0.55, 8.0, 7.0, 2.5, Color(0.30, 0.68, 0.84)),
	&"storm": Look.new(preload("res://assets/textures/vfx/brand_storm.png"), preload("res://assets/textures/vfx/brand_storm_glow.png"), 2.2, 5.0, 1.6, 2.5, Color(0.50, 0.62, 1.0)),
}
const GROW := 0.18 ## giây dấu loang ra

var left := 0.0

var _look: Look
var _reach := 1.0


func _init(kind := &"fire") -> void:
	_look = LOOKS[kind]
	texture_albedo = _look.albedo
	texture_emission = _look.glow
	upper_fade = 0.25
	lower_fade = 0.25
	normal_fade = 0.6 # chỉ bám mặt nằm, không vẽ lên chân người
	distance_fade_enabled = true
	distance_fade_begin = 50.0
	distance_fade_length = 15.0
	visible = false


func start(at: Vector3, normal: Vector3, radius: float) -> void:
	left = _look.life
	_reach = radius * 2.0
	var up := normal.normalized() if normal.length() > 0.1 else Vector3.UP
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	basis = Basis(side, up, side.cross(up)).rotated(up, randf() * TAU)
	position = at
	visible = true
	_show()


func update(delta: float) -> void:
	if left <= 0.0:
		return
	left -= delta
	visible = left > 0.0
	_show()


func _show() -> void:
	var age := _look.life - left
	var spread := lerpf(0.35, 1.0, 1.0 - pow(1.0 - clampf(age / GROW, 0.0, 1.0), 2.0))
	size = Vector3(_reach * spread, maxf(1.1, _reach * 0.22), _reach * spread)
	emission_energy = _look.energy * pow(clampf(1.0 - age / _look.ember, 0.0, 1.0), 1.6)
	albedo_mix = clampf(left / _look.fade, 0.0, 1.0)
	modulate = Color(_look.tone, albedo_mix)
