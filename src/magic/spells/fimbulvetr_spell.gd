class_name FimbulvetrSpell
extends SpellBehavior
## Hơi Thở Fimbulvetr: một vòng băng bung ra quanh người niệm. Kẻ địch đông cứng rồi tê cóng, đất phủ băng lấp lánh.

const CHILL := preload("res://data/effects/chilled.tres")
const EDGE := 0.65
const KNOCKBACK := 4.0

var _nova: FrostNova


func setup(p_caster: SpellCaster, p_spell: SpellDef) -> void:
	super(p_caster, p_spell)
	_nova = FrostNova.new(caster.vfx)
	caster.vfx.add_child(_nova)
	caster.vfx.warm(_nova)


func release() -> bool:
	var player := caster.player
	var at := player.global_position
	_nova.bloom(at, spell.power, spell.duration, caster.world)
	for enemy in SpellArea.strike(player, spell, at, spell.power, EDGE, KNOCKBACK):
		var vitals: Object = enemy.get(&"vitals")
		if vitals and enemy.is_alive():
			(vitals.status as StatusEffects).apply(CHILL, spell.duration)
		_nova.encase(enemy)
	if player.has_method(&"shake"):
		player.shake(0.5)
	return true
