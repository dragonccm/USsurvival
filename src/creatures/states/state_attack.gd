class_name StateAttack
extends CreatureState
## Một nhát cận chiến. Càng gần lúc trúng càng khó đổi hướng, nên né sang ngang là thoát.

const TRACK_PART := 0.55 ## phần đầu của cú lấy đà còn xoay theo được
const TRACK_TURN := 0.4
const LOCKED_TURN := 0.06
const LUNGE_TIME := 0.22
const LUNGE_ROOM := 0.95 ## sát hơn mức này thì thôi lao, kẻo xuyên qua mục tiêu

var _attack: AttackDef
var _struck := false


func enter() -> void:
	c.motor.halt()
	_struck = false
	_attack = _pick()
	c.view.play(_attack.clip, 0.12)
	c.motor.turn_scale = TRACK_TURN


func exit() -> void:
	c.manager.slots.release(c)
	c.cooldown = c.def.attack_cooldown * randf_range(0.85, 1.3)


func tick(_delta: float) -> void:
	if time < _attack.hit_time:
		c.motor.turn_scale = TRACK_TURN if time < _attack.hit_time * TRACK_PART else LOCKED_TURN
		var gap := INF
		if c.senses.has_target():
			var to := c.senses.target.global_position - c.global_position
			gap = to.length()
			c.motor.face(to)
		if gap > LUNGE_ROOM and _attack.lunge > 0.0 and time > _attack.hit_time - LUNGE_TIME:
			c.motor.shove(c.motor.forward() * _attack.lunge)
	elif not _struck:
		_struck = true
		c.motor.turn_scale = 0.0
		_strike()
	elif time >= _attack.hit_time + _attack.recover:
		c.brain.go(&"chase")


func _strike() -> void:
	for target in Combat.enemies_in_arc(c, c.faction, c.motor.forward(), _attack.reach, _attack.arc_deg):
		var hit := HitInfo.create(c, c.faction, c.def.damage.duplicate(), _attack.stagger)
		var crit := Combat.PARRY_CRIT if target.has_method(&"is_staggered") and target.is_staggered() else 1.0
		hit.scaled(_attack.damage_scale * crit)
		hit.knockback = c.def.knockback * _attack.knockback_scale
		if target.take_hit(hit) == HitInfo.Outcome.PARRIED:
			c.on_parried(target)
			return


func _pick() -> AttackDef:
	var total := 0.0
	for attack in c.def.attacks:
		total += attack.weight
	var roll := randf() * total
	for attack in c.def.attacks:
		roll -= attack.weight
		if roll <= 0.0:
			return attack
	return c.def.attacks[-1]
