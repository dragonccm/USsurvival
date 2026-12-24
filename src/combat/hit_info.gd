class_name HitInfo
extends RefCounted
## Một cú đánh đang bay tới mục tiêu. Người đánh tạo, mục tiêu tự quyết nhận bao nhiêu.

enum Outcome { IGNORED, BLOCKED, PARRIED, HURT, KILLED }

## Loại: slash, pierce, blunt | fire, frost, lightning, poison, spirit
var damage: Dictionary = {} ## StringName -> float
var source: Node3D ## có thể đã bị giải phóng: dùng is_instance_valid
var faction: StringName
var origin := Vector3.ZERO ## nơi cú đánh xuất phát, để xét đỡ đòn phía trước
var knockback := 0.0 ## m/s
var stagger := 0.0 ## cộng vào thanh choáng của mục tiêu
var can_parry := true
var is_projectile := false
var status: EffectDef ## hiệu ứng kèm theo khi trúng (đóng băng, cháy...)


static func create(p_source: Node3D, p_faction: StringName, p_damage: Dictionary, p_stagger := 0.0) -> HitInfo:
	var hit := HitInfo.new()
	hit.source = p_source
	hit.faction = p_faction
	hit.damage = p_damage
	hit.stagger = p_stagger
	if p_source:
		hit.origin = p_source.global_position
	return hit


func total(resist: Dictionary = {}) -> float:
	var sum := 0.0
	for type: StringName in damage:
		sum += float(damage[type]) * float(resist.get(type, 1.0))
	return sum


func scaled(factor: float) -> HitInfo:
	for type: StringName in damage:
		damage[type] = float(damage[type]) * factor
	return self
