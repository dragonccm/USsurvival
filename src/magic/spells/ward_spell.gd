class_name WardSpell
extends SpellBehavior
## Khiên Cổ Ngữ: đặt lớp hấp thụ lên người niệm và đồng đội quanh đó. Phần nhìn do WardView đọc từ state.


func release() -> bool:
	var player := caster.player
	for node: Node3D in player.get_tree().get_nodes_in_group(Combat.GROUP):
		var state := node.get(&"state") as PlayerState
		if state == null or Combat.hostile(node.faction, player.faction) or not node.is_alive():
			continue
		if node == player or node.global_position.distance_to(player.global_position) <= spell.reach:
			_protect(state)
	# Người niệm có thể chưa vào nhóm (vừa sinh ra) nhưng vẫn phải được bảo vệ.
	if not player.is_in_group(Combat.GROUP):
		_protect(player.state)
	SpellFx.ward_raised(caster.vfx, player.global_position, spell.color)
	return true


## Thay khiên cũ chứ không cộng dồn.
func _protect(state: PlayerState) -> void:
	state.ward = spell.power
	state.ward_time = spell.duration
