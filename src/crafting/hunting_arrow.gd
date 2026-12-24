class_name HuntingArrow
extends Arrow
## Tên của người chơi: trúng được cả thú và khổng lồ, cắm lại lâu để còn quay lại nhặt.

const WAIT := 150.0 ## giây nằm chờ người bắn
const TAKE := 1.9 ## m
const SURVIVES := 0.55 ## phần tên còn nguyên sau khi trúng mục tiêu

var _landed := 0.0


func tick(delta: float, wind: Vector3, ground: GroundMap) -> void:
	var before := phase
	super(delta, wind, ground)
	if phase == Phase.STUCK or phase == Phase.SPENT:
		if before == Phase.FLYING:
			_left = WAIT
			_landed = 0.0
		_landed += delta


func can_be_taken(player: Node3D) -> bool:
	return phase in [Phase.STUCK, Phase.SPENT] and _landed > 0.4 and player.is_alive() and global_position.distance_to(player.global_position + Vector3.UP) < TAKE


func _first_victim(from: Vector3, to: Vector3) -> Node3D:
	var best: Node3D
	var best_distance := INF
	for node: Node3D in get_tree().get_nodes_in_group(Combat.GROUP):
		if not Combat.hostile(node.faction, _hit.faction) or node in _ignored or not node.is_alive():
			continue
		var middle: Vector3 = node.aim_point()
		var radius := 0.5
		var low := node.global_position + Vector3.UP * 0.2
		var high := middle + Vector3.UP * maxf((middle.y - node.global_position.y) * 0.7, 0.2)
		if node.has_method(&"body_axis"):
			var axis: PackedVector3Array = node.body_axis()
			low = axis[0]
			high = axis[1]
			radius = node.body_radius()
		else:
			var def: Variant = node.get(&"def")
			if def is Resource and def.get(&"body_radius") != null:
				radius = maxf(float(def.get(&"body_radius")), 0.3)
		var pair := Geometry3D.get_closest_points_between_segments(from, to, low, high)
		if pair[0].distance_to(pair[1]) > radius + HIT_RADIUS:
			continue
		var distance := from.distance_squared_to(pair[0])
		if distance < best_distance:
			best = node
			best_distance = distance
	return best


func _strike(victim: Node3D) -> void:
	var foot := victim.global_position
	super(victim)
	if phase == Phase.IDLE and randf() < SURVIVES:
		Pickup.drop.call_deferred(get_tree().current_scene if get_tree().current_scene else get_tree().root, &"arrow", foot + Vector3.UP * 0.4)
