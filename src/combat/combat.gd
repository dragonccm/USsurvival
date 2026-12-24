class_name Combat
## Quy ước chiến đấu chung. Mọi thứ đánh được ở nhóm GROUP và có:
##   var faction: StringName
##   func take_hit(hit: HitInfo) -> HitInfo.Outcome
##   func is_alive() -> bool
##   func aim_point() -> Vector3        # giữa thân, để ngắm
##   func on_parried(by: Node3D) -> void  # đòn cận chiến của mình bị đỡ chuẩn

const GROUP := &"combatant"
const PLAYERS := &"einherjar" ## người chơi và linh hồn đồng minh
const UNDEAD := &"undead"
const PARRY_CRIT := 2.0 ## sát thương nhân khi đánh kẻ đang choáng
const WORLD_MASK := 1


static func hostile(a: StringName, b: StringName) -> bool:
	return a != b


## Kẻ địch còn sống trong bán kính, gần nhất đứng trước.
static func enemies_near(tree: SceneTree, at: Vector3, radius: float, faction: StringName) -> Array[Node3D]:
	var found: Array[Node3D] = []
	for node: Node3D in tree.get_nodes_in_group(GROUP):
		if hostile(node.faction, faction) and node.is_alive() and node.aim_point().distance_to(at) <= radius:
			found.append(node)
	found.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.aim_point().distance_squared_to(at) < b.aim_point().distance_squared_to(at))
	return found


## Kẻ địch trong hình quạt trước mặt, không bị tường che. forward nằm ngang.
static func enemies_in_arc(from: Node3D, faction: StringName, forward: Vector3, reach: float, arc_deg: float) -> Array[Node3D]:
	var eye: Vector3 = from.aim_point()
	var hits: Array[Node3D] = []
	for node in enemies_near(from.get_tree(), eye, reach + 0.6, faction):
		var to: Vector3 = node.aim_point() - eye
		var flat := Vector3(to.x, 0.0, to.z)
		# Sát người thì góc không còn ý nghĩa.
		if flat.length() > 0.7 and rad_to_deg(forward.angle_to(flat)) > arc_deg * 0.5:
			continue
		if clear_line(from, eye, node.aim_point()):
			hits.append(node)
	return hits


static func clear_line(from: Node3D, a: Vector3, b: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(a, b, WORLD_MASK)
	return from.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Cú đánh có tới từ phía trước mặt (đỡ được) không.
static func is_in_front(defender: Node3D, origin: Vector3, arc_deg := 150.0) -> bool:
	var to := origin - defender.global_position
	to.y = 0.0
	return to.length() < 0.05 or rad_to_deg((-defender.global_basis.z).angle_to(to)) <= arc_deg * 0.5
