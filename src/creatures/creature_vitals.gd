class_name CreatureVitals
extends RefCounted
## Máu, thanh choáng và trạng thái của một sinh vật. Thuần dữ liệu: máy chủ co-op tính, không cần scene.

const STAGGER_HOLD := 1.5 ## giây không trúng đòn trước khi thanh choáng bắt đầu tụt

var def: FoeDef
var health := 1.0
var stagger := 0.0
var staggered := 0.0 ## giây choáng còn lại
var status := StatusEffects.new()
var last_amount := 0.0
var _stagger_hold := 0.0
var _flinch_wait := 0.0


func reset(p_def: FoeDef) -> void:
	def = p_def
	health = def.max_health
	stagger = 0.0
	staggered = 0.0
	last_amount = 0.0
	status = StatusEffects.new()
	_stagger_hold = 0.0
	_flinch_wait = 0.0


func is_alive() -> bool:
	return health > 0.0


func health_ratio() -> float:
	return clampf(health / def.max_health, 0.0, 1.0)


## Trừ máu và cộng choáng. Người gọi xem is_alive() và staggered để biết hệ quả.
func receive(hit: HitInfo) -> void:
	last_amount = hit.total(_resist())
	health = maxf(health - last_amount, 0.0)
	if hit.status and is_alive():
		status.apply(hit.status)
	if staggered <= 0.0 and is_alive():
		stagger += hit.stagger
		_stagger_hold = STAGGER_HOLD
		if stagger >= def.stagger_limit:
			begin_stagger()


func begin_stagger() -> void:
	stagger = 0.0
	staggered = def.stagger_time
	_flinch_wait = def.stagger_time + def.flinch_immunity


## Có được phép khựng lúc này không; nếu có thì bắt đầu tính thời gian miễn.
func try_flinch(power: float) -> bool:
	if _flinch_wait > 0.0 or power < def.flinch_threshold:
		return false
	_flinch_wait = def.flinch_immunity
	return true


func heal(ratio: float) -> void:
	health = minf(health + def.max_health * ratio, def.max_health)


func tick(delta: float) -> void:
	staggered = maxf(staggered - delta, 0.0)
	_flinch_wait = maxf(_flinch_wait - delta, 0.0)
	_stagger_hold -= delta
	if _stagger_hold <= 0.0:
		stagger = maxf(stagger - def.stagger_decay * delta, 0.0)
	if status.defs().is_empty():
		return
	var resist := _resist()
	var harm := status.tick(delta)
	for type: StringName in harm:
		health = maxf(health - float(harm[type]) * float(resist.get(type, 1.0)), 0.0)


func _resist() -> Dictionary:
	var out := status.resist()
	for type in def.resist:
		out[type] = float(out.get(type, 1.0)) * def.resist[type]
	return out
