class_name GungnirSpell
extends SpellBehavior
## Ngọn Giáo Gungnir: vòng rune hiện trên đất chỗ đang ngắm, nửa giây sau giáo ánh sáng của Odin cắm xuống.

const SNAP := 2.6 ## ngắm gần một kẻ địch chừng này thì giáo rơi đúng chỗ nó đứng
const LEAD := 0.45 ## phần bù chuyển động của kẻ địch

var _strikes: Array[GungnirStrike] = []


func setup(p_caster: SpellCaster, p_spell: SpellDef) -> void:
	super(p_caster, p_spell)
	for i in 2:
		var strike := GungnirStrike.new(caster.vfx)
		caster.vfx.add_child(strike)
		_strikes.append(strike)
	caster.vfx.warm(_strikes[0])


func release() -> bool:
	var pick := _strikes[0] if not _strikes[0].visible else _strikes[1]
	pick.call_down(caster.player, spell, _spot())
	return true


func _spot() -> Vector3:
	var player := caster.player
	var aim: Dictionary = player.aim()
	var from: Vector3 = aim.origin
	var to: Vector3 = from + (aim.direction as Vector3) * spell.reach
	var ray := PhysicsRayQueryParameters3D.create(from, to, 1 | 4 | 8)
	var seen := player.get_world_3d().direct_space_state.intersect_ray(ray)
	if seen:
		to = seen.position
	if player.has_method(&"ground_between"):
		var ground: Vector3 = player.ground_between(from, to)
		if ground != Vector3.INF:
			to = ground
	var best := SNAP
	for enemy: Node3D in player.get_tree().get_nodes_in_group(Combat.GROUP):
		if not Combat.hostile(enemy.faction, player.faction) or not enemy.is_alive():
			continue
		var gap := Vector2(enemy.global_position.x - to.x, enemy.global_position.z - to.z).length()
		if gap < best:
			best = gap
			var drift: Vector3 = enemy.get(&"velocity") if enemy.get(&"velocity") is Vector3 else Vector3.ZERO
			to = enemy.global_position + Vector3(drift.x, 0, drift.z) * LEAD
	if caster.world and caster.world.has_method(&"height_at"):
		to.y = maxf(caster.world.height_at(to.x, to.z), 0.0)
	return to
