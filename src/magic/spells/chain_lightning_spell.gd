class_name ChainLightningSpell
extends SpellBehavior
## Tia Sét Thor: trúng tức thì, nảy sang kẻ địch gần nhất chưa trúng, yếu dần theo lần nảy.

const JUMP_DELAY := 0.05 ## chỉ để mắt kịp đọc đường nảy; sát thương tính ngay
const WET := &"wet"
const RAIN_THRESHOLD := 0.15
const SKY := 14.0 ## m, tầm dò mái che trên đầu mục tiêu


func release() -> bool:
	var player := caster.player
	var def := spell as ChainSpellDef
	var hand: Vector3 = player.hand_point()
	var aim: Dictionary = player.aim()
	var direction: Vector3 = aim.direction
	# Tay thò qua tường thì sét phải bắt đầu từ thân người, không được xuyên sang bên kia.
	var start := hand if Combat.clear_line(player, player.aim_point(), hand) else player.aim_point() as Vector3
	var target := _first_target(start, direction, def)
	if target == null:
		var end := _reach_point(start, direction, def.reach)
		SpellFx.lightning(caster.vfx, hand, end, spell.color, 0.0, true)
		return true

	var struck: Array[Node3D] = []
	var from := hand
	var strength := 1.0
	for hop in def.count + 1:
		var to: Vector3 = _mark(target, start, direction) if hop == 0 else target.aim_point()
		SpellFx.lightning(caster.vfx, from, to, spell.color, hop * JUMP_DELAY, false)
		struck.append(target)
		_strike(target, from, strength, def)
		target = _next_target(to, struck, def.power)
		if target == null:
			break
		from = to
		strength *= def.falloff
	return true


func _strike(target: Node3D, from: Vector3, strength: float, def: ChainSpellDef) -> void:
	var hit := HitInfo.create(caster.player, caster.player.faction, spell.damage.duplicate(), spell.stagger * strength)
	hit.origin = from
	hit.can_parry = false
	hit.status = spell.status
	hit.scaled(strength * (def.wet_bonus if _is_rained_on(target) else 1.0))
	target.take_hit(hit)


## Mục tiêu gần tâm ngắm nhất trong hình nón hẹp, thấy được từ chỗ tung phép.
func _first_target(start: Vector3, direction: Vector3, def: ChainSpellDef) -> Node3D:
	var best: Node3D
	var best_angle := deg_to_rad(def.aim_assist_deg)
	for enemy in Combat.enemies_near(caster.get_tree(), start, def.reach, caster.player.faction):
		var at := _mark(enemy, start, direction)
		var to := at - start
		# Kẻ đứng sát người chiếm góc nhìn rộng hơn nên được cộng thêm phần bề ngang thân.
		var angle := maxf(direction.angle_to(to) - atan2(enemy.body_radius() if GiantBody.is_giant(enemy) else 0.5, to.length()), 0.0)
		if angle < best_angle and _is_clear(start, at):
			best = enemy
			best_angle = angle
	return best


## Chỗ tia sét chạm: giữa thân, riêng thân khổng lồ thì đúng chỗ tâm ngắm đi qua.
func _mark(enemy: Node3D, start: Vector3, direction: Vector3) -> Vector3:
	if not GiantBody.is_giant(enemy):
		return enemy.aim_point()
	var near := GiantBody.nearest(enemy, start, start + direction * spell.reach)
	return near[1] + (near[0] - near[1]).limit_length(enemy.body_radius() * 0.9)


func _next_target(from: Vector3, struck: Array[Node3D], jump: float) -> Node3D:
	for enemy in Combat.enemies_near(caster.get_tree(), from, jump, caster.player.faction):
		if enemy not in struck and _is_clear(from, enemy.aim_point()):
			return enemy
	return null


func _reach_point(start: Vector3, direction: Vector3, reach: float) -> Vector3:
	var end := start + direction * reach
	var query := PhysicsRayQueryParameters3D.create(start, end, Combat.WORLD_MASK)
	var hit := caster.player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit:
		return hit.position
	var ground: Vector3 = caster.player.ground_between(start, end)
	return ground if ground != Vector3.INF else end


func _is_clear(from: Vector3, to: Vector3) -> bool:
	return Combat.clear_line(caster.player, from, to) and caster.player.ground_between(from, to) == Vector3.INF


## Trạng thái Ướt đã tự làm mục tiêu yếu sét (resist_lightning). Quái đứng dưới mưa không mang
## trạng thái đó nên phép tự cộng phần thưởng, và chỉ khi trên đầu nó không có mái.
func _is_rained_on(target: Node3D) -> bool:
	if caster.world == null or caster.world.rain() < RAIN_THRESHOLD:
		return false
	var holder: Object = target.get(&"vitals") if target.get(&"vitals") else target.get(&"state")
	if holder and (holder.status as StatusEffects).has(WET):
		return false
	var head: Vector3 = target.aim_point()
	return Combat.clear_line(caster.player, head, head + Vector3.UP * SKY)
