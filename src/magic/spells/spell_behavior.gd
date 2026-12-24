@abstract class_name SpellBehavior
extends RefCounted
## Một cách phép hoạt động. SpellCaster lo Aether, hồi chiêu và nhịp niệm; lớp con chỉ lo phần phép bật ra.

var caster: SpellCaster
var spell: SpellDef


func setup(p_caster: SpellCaster, p_spell: SpellDef) -> void:
	caster = p_caster
	spell = p_spell


## Lý do không niệm được lúc này; "" là được.
func refusal() -> String:
	return ""


## Phép bật ra. Trả về false nếu hụt vì hoàn cảnh đã đổi: Aether được hoàn lại.
@abstract func release() -> bool
