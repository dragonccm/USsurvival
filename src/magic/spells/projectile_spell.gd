class_name ProjectileSpell
extends SpellBehavior
## Cầu Lửa Muspel: lấy một quả cầu trong kho riêng của người niệm rồi phóng đi.

const POOL := 3 ## hồi chiêu dài hơn 1/3 thời gian bay nên không bao giờ thiếu

var _pool: Array[Fireball] = []


func setup(p_caster: SpellCaster, p_spell: SpellDef) -> void:
	super(p_caster, p_spell)
	for i in POOL:
		var ball := Fireball.new(caster.vfx)
		caster.add_child(ball)
		_pool.append(ball)


func release() -> bool:
	var ball := _pool[0]
	for candidate in _pool:
		if not candidate.is_flying():
			ball = candidate
			break
	ball.launch(caster.player, spell as ProjectileSpellDef)
	return true
