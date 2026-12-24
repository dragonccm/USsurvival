class_name VfxLights
extends Node3D
## Kho đèn không đổ bóng dùng chung cho phép, tia lửa và bếp. Không bao giờ quá CAPACITY đèn cùng sáng.

const CAPACITY := 8
enum Priority { SPARK, TRAIL, CAST, BLAST, HEARTH }

var _lamps: Array[OmniLight3D] = []
var _owners: Array[VfxLight] = []
var _waiting: Array[VfxLight] = [] ## đèn giữ lâu nhưng tạm mất chỗ


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for i in CAPACITY:
		var lamp := OmniLight3D.new()
		lamp.shadow_enabled = false
		lamp.light_specular = 0.35
		lamp.omni_attenuation = 1.25
		lamp.light_volumetric_fog_energy = 0.5
		lamp.visible = false
		add_child(lamp)
		_lamps.append(lamp)
		_owners.append(null)


func flash(at: Vector3, color: Color, energy: float, reach: float, life: float, priority: Priority) -> VfxLight:
	return _submit(at, color, energy, reach, life, priority)


## Đèn giữ lâu: người gọi cập nhật position/energy rồi release() khi xong.
func hold(at: Vector3, color: Color, energy: float, reach: float, priority: Priority) -> VfxLight:
	return _submit(at, color, energy, reach, 0.0, priority)


func _submit(at: Vector3, color: Color, energy: float, reach: float, life: float, priority: Priority) -> VfxLight:
	var light := VfxLight.new()
	light.position = at
	light.color = color
	light.energy = energy
	light.reach = reach
	light.life = life
	light.priority = priority
	if not _seat(light) and life <= 0.0:
		_waiting.append(light)
	return light


func _seat(light: VfxLight) -> bool:
	var pick := _owners.find(null)
	if pick < 0:
		pick = 0
		for i in CAPACITY:
			if _rank(_owners[i]) < _rank(_owners[pick]):
				pick = i
		var loser := _owners[pick]
		if loser.priority > light.priority:
			return false
		loser.slot = -1
		if loser.life <= 0.0:
			_waiting.append(loser)
	_owners[pick] = light
	light.slot = pick
	return true


## Ưu tiên trước, rồi tới đèn còn nhiều đời hơn.
static func _rank(light: VfxLight) -> float:
	return light.priority * 10.0 + (1.0 - light.age / light.life if light.life > 0.0 else 2.0)


func update(delta: float) -> void:
	for i in CAPACITY:
		var light := _owners[i]
		if light:
			light.age += delta
			if light.done or (light.life > 0.0 and light.age >= light.life):
				light.done = true
				light.slot = -1
				_owners[i] = null
				light = null
		var lamp := _lamps[i]
		lamp.visible = light != null
		if light:
			lamp.position = light.position
			lamp.light_color = light.color
			lamp.light_energy = light.power()
			lamp.omni_range = light.reach
	for i in range(_waiting.size() - 1, -1, -1):
		var light := _waiting[i]
		if light.done or (_owners.has(null) and _seat(light)):
			_waiting.remove_at(i)


func active_count() -> int:
	return CAPACITY - _owners.count(null)


func waiting_count() -> int:
	return _waiting.size()
