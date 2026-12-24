class_name Sanctuary
## Ánh bếp lửa xua người chết: ai ngồi sát bếp đang cháy thì vong linh bỏ cuộc, trừ khi chính họ đánh nó.
## Nhờ vậy hồi sinh ở trại không bị đánh tiếp, mà vẫn không thể ngồi trong trại bắn quái miễn phí.

const RADIUS := 7.0
const GRUDGE := 12.0 ## giây con quái còn dám xông vào sau khi bị đánh


static func covers(tree: SceneTree, at: Vector3) -> bool:
	for hearth: Node3D in tree.get_nodes_in_group(&"hearth"):
		if hearth.is_lit() and hearth.global_position.distance_to(at) < RADIUS:
			return true
	return false
