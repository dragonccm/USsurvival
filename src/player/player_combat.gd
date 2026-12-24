class_name PlayerCombat
extends RefCounted
## Luật đánh, đỡ và nhận đòn của người chơi. Không đụng tới di chuyển: Player hỏi ở đây rồi tự đi.

const THROWN := 5.0 ## lực đẩy của cú kết liễu từ mức này thì ngã văng ngửa ra sau
const LOOK_AHEAD := 0.35 ## đẩy điểm va chạm ra trước ngực cho tia lửa và con số khỏi chìm trong thân

var weapon: WeaponDef
var feel: CombatFeel
var combo: MeleeCombo
var guard: ShieldGuard

var _player: Player
var _poise := 0.0 ## thanh choáng đang tích
var _stop := 0.0


func _init(player: Player, p_weapon: WeaponDef, p_feel: CombatFeel) -> void:
	_player = player
	weapon = p_weapon
	feel = p_feel
	combo = MeleeCombo.new(weapon, feel.combo_grace)
	guard = ShieldGuard.new(weapon.parry_window, feel.parry_rearm)


## Đổi vũ khí: chuỗi đòn và nhịp khiên bắt đầu lại từ đầu.
func equip(p_weapon: WeaponDef) -> void:
	guard.lower()
	weapon = p_weapon
	combo = MeleeCombo.new(weapon, feel.combo_grace)
	guard = ShieldGuard.new(weapon.parry_window, feel.parry_rearm)


func tick(delta: float) -> void:
	_poise = maxf(_poise - feel.stagger_decay * delta, 0.0)
	if combo.tick(delta):
		_strike()


## Khựng đòn: chỉ dừng nhân vật này, thời gian của thế giới vẫn chạy.
func consume_stop(delta: float) -> bool:
	if _stop <= 0.0:
		return false
	_stop -= delta
	return true


## Trả về false nếu không đủ thể lực.
func try_swing() -> bool:
	if not _player.state.try_spend_stamina(weapon.stamina_cost):
		combo.forget_press()
		return false
	guard.lower()
	combo.begin()
	return true


func is_lunging() -> bool:
	var reach_in := weapon.hit_time[combo.step] - combo.time if combo.is_committed() else INF
	return reach_in <= feel.lunge_time


## Dừng mọi việc đôi tay đang làm.
func interrupt() -> void:
	combo.cancel()
	guard.lower()


func reset() -> void:
	interrupt()
	_poise = 0.0
	_stop = 0.0


func take_hit(hit: HitInfo) -> HitInfo.Outcome:
	if not _player.is_alive() or _player.is_invulnerable() or not Combat.hostile(hit.faction, _player.faction):
		return HitInfo.Outcome.IGNORED
	var leak := 1.0 ## phần sát thương lọt qua khiên
	var broken := false
	if guard.raised and Combat.is_in_front(_player, hit.origin):
		if hit.can_parry and guard.can_parry():
			return _parry(hit)
		var total := hit.total()
		var stopped := minf(total, weapon.block_power)
		var cost := stopped * weapon.block_stamina
		if _player.state.stamina <= cost:
			# Còn bao nhiêu sức thì chặn bấy nhiêu, rồi khiên bị đánh bật.
			stopped *= _player.state.stamina / cost if cost > 0.0 else 1.0
			broken = true
		_player.state.drain_stamina(cost)
		leak = (total - stopped) / total if total > 0.0 else 0.0
		if not broken and leak <= 0.0:
			_player.on_blocked(hit)
			return _report(hit, HitInfo.Outcome.BLOCKED, 0.0)
	return _suffer(hit, leak, broken)


func _parry(hit: HitInfo) -> HitInfo.Outcome:
	guard.reward_parry()
	_stop = feel.parry_stop
	_player.on_parry_landed()
	if not hit.is_projectile and is_instance_valid(hit.source):
		hit.source.on_parried(_player)
	return _report(hit, HitInfo.Outcome.PARRIED, 0.0)


func _suffer(hit: HitInfo, leak: float, broken: bool) -> HitInfo.Outcome:
	var state := _player.state
	var damage := hit.total(state.resistances()) * leak
	var ward_held := state.ward > 0.0 and state.ward >= damage
	var lost := state.absorb(damage)
	if state.health <= 0.0:
		_player.die(hit.knockback >= THROWN and Combat.is_in_front(_player, hit.origin))
		return _report(hit, HitInfo.Outcome.KILLED, lost)
	if hit.status and not ward_held:
		state.status.apply(hit.status)

	var blocked := guard.raised and not broken and leak < 1.0
	if not ward_held and not blocked:
		_poise += hit.stagger
	if broken:
		_player.stagger(feel.guard_break_time)
	elif _poise >= feel.stagger_limit:
		_player.stagger(feel.stagger_time)
	elif blocked:
		_player.on_blocked(hit)
	elif not ward_held:
		_player.on_hurt(hit)
	if _player.mode == Player.Mode.STAGGER:
		_poise = 0.0
	return _report(hit, HitInfo.Outcome.BLOCKED if ward_held or blocked else HitInfo.Outcome.HURT, lost)


func _strike() -> void:
	var forward := -_player.global_basis.z
	var landed := false
	for target in Combat.enemies_in_arc(_player, _player.faction, forward, weapon.reach, weapon.arc_deg):
		var hit := HitInfo.create(_player, _player.faction, weapon.damage.duplicate(), weapon.stagger)
		hit.scaled(weapon.combo_damage[combo.step])
		hit.knockback = weapon.knockback
		hit.status = weapon.status
		if target.has_method(&"is_staggered") and target.is_staggered():
			hit.scaled(Combat.PARRY_CRIT)
		landed = target.take_hit(hit) != HitInfo.Outcome.IGNORED or landed
	if not landed:
		landed = _player.work()
	if landed:
		_stop = feel.hit_stop
		_player.shake(feel.hit_shake * weapon.combo_damage[combo.step])


## Nơi duy nhất phát combat_hit cho người chơi, để mỗi cú trúng chỉ báo một lần.
func _report(hit: HitInfo, outcome: HitInfo.Outcome, amount: float) -> HitInfo.Outcome:
	var at := _player.aim_point()
	var toward := hit.origin - _player.global_position
	toward.y = 0.0
	Events.combat_hit.emit(at + toward.normalized() * LOOK_AHEAD, outcome, amount, _player)
	return outcome
