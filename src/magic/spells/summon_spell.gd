class_name SummonSpell
extends SpellBehavior
## Sói Băng: gọi linh hồn đứng cạnh người niệm. Mỗi người một con; gọi lại thì con cũ tan đi.

const SIDE_STEPS: Array[float] = [0.0, 0.7, -0.7, 1.5, -1.5] ## radian lệch so với hướng ngắm khi chỗ trước mặt bị chặn
const MIN_UP := 0.7 ## dốc hơn khoảng 45 độ thì không đứng được
const BODY_HEIGHT := 0.6

var _spirit: Node3D
var _trailing := false


func refusal() -> String:
	if caster.creatures == null:
		return "Linh hồn không đáp lời gọi"
	return "" if _find_spot().is_finite() else "Không có chỗ cho linh hồn hiện hình"


func release() -> bool:
	var spot := _find_spot() if caster.creatures else Vector3.INF
	if not spot.is_finite():
		return false
	var arrival: Node3D = caster.creatures.spawn(spell.summon_id, spot, caster.player, spell.duration)
	if arrival == null:
		return false
	_dismiss()
	_spirit = arrival
	SpellFx.frost_arrival(caster.vfx, spot, spell.color)
	if not _trailing: # một dòng dư âm theo suốt, đổi sói vẫn dùng tiếp
		_trailing = true
		SpellFx.spirit_trail(caster.vfx, spirit)
	return true


## Sinh vật được dùng lại qua pool, nên phải hỏi nó còn sống và còn thuộc về mình không.
func spirit() -> Node3D:
	return _spirit if is_instance_valid(_spirit) and _spirit.is_alive() and _spirit.summoner == caster.player else null


func _dismiss() -> void:
	var old := spirit()
	if old:
		SpellFx.frost_fade(caster.vfx, old.global_position + Vector3.UP * 0.5)
		old.dismiss()


## Chỗ đứng gần nhất theo hướng ngắm: có đất, không dốc, không ngập nước, không bị tường chắn.
func _find_spot() -> Vector3:
	var player := caster.player
	var toward: Vector3 = player.aim().direction
	toward.y = 0.0
	toward = toward.normalized() if toward.length() > 0.01 else -player.global_basis.z
	var space := player.get_world_3d().direct_space_state
	for turn in SIDE_STEPS:
		var at := player.global_position + toward.rotated(Vector3.UP, turn) * spell.reach
		if not Combat.clear_line(player, player.global_position + Vector3.UP, at + Vector3.UP):
			continue
		var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.5, at + Vector3.DOWN * 2.5, Combat.WORLD_MASK)
		var ground := space.intersect_ray(query)
		if ground.is_empty() or ground.normal.y < MIN_UP:
			continue
		if player.has_method(&"water_level_at") and player.water_level_at(ground.position) > ground.position.y + 0.3:
			continue
		if Combat.clear_line(player, ground.position + Vector3.UP * 0.1, ground.position + Vector3.UP * BODY_HEIGHT):
			return ground.position
	return Vector3.INF
