class_name GiantBody
## Kẻ to gấp mấy lần người thì aim_point() không đủ để phép trúng cả thân. Chúng ở thêm nhóm "giant" và có:
##   body_axis() -> PackedVector3Array (hai đầu trục thân), body_radius() -> float

const GROUP := &"giant"


static func is_giant(node: Node3D) -> bool:
	return node.is_in_group(GROUP)


static func all(tree: SceneTree, faction: StringName) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for node: Node3D in tree.get_nodes_in_group(GROUP):
		if Combat.hostile(node.faction, faction) and node.is_alive():
			out.append(node)
	return out


## Cặp điểm gần nhau nhất: [trên đoạn from-to, trên trục thân].
static func nearest(giant: Node3D, from: Vector3, to: Vector3) -> PackedVector3Array:
	var axis: PackedVector3Array = giant.body_axis()
	return Geometry3D.get_closest_points_between_segments(from, to, axis[0], axis[1])


## Khoảng cách từ một điểm tới mặt ngoài của thân; 0 nếu ở trong.
static func gap(giant: Node3D, at: Vector3) -> float:
	var axis: PackedVector3Array = giant.body_axis()
	return maxf(Geometry3D.get_closest_point_to_segment(at, axis[0], axis[1]).distance_to(at) - giant.body_radius(), 0.0)
