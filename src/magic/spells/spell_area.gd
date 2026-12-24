class_name SpellArea
## Sát thương trong một vòng tròn trên đất, dùng chung cho các phép diện rộng.

const TALL := 4.5 ## m trên dưới tâm vẫn còn trúng


## Trả về những kẻ vừa trúng. Ở tâm ăn đủ, ra mép còn edge.
static func strike(player: Node3D, spell: SpellDef, at: Vector3, radius: float, edge: float, knockback: float) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var tree := player.get_tree()
	for enemy: Node3D in tree.get_nodes_in_group(Combat.GROUP):
		if not Combat.hostile(enemy.faction, player.faction) or not enemy.is_alive():
			continue
		var gap := enemy.global_position - at
		var flat := Vector2(gap.x, gap.z).length()
		if GiantBody.is_giant(enemy):
			flat = maxf(flat - enemy.body_radius(), 0.0)
		if flat > radius or absf(gap.y) > TALL:
			continue
		var hit := HitInfo.create(player, player.faction, spell.damage.duplicate(), spell.stagger)
		hit.origin = at
		hit.knockback = knockback
		hit.can_parry = false
		hit.is_projectile = true
		hit.status = spell.status
		if enemy.take_hit(hit.scaled(lerpf(1.0, edge, flat / radius))) != HitInfo.Outcome.IGNORED:
			out.append(enemy)
	return out
