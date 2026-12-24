class_name PieceBed
extends ComfortProp
## Giường: vừa là đồ tiện nghi vừa là chỗ thức dậy sau khi ngã xuống.

signal claimed(piece: Piece)

const SIDE := 1.05 ## m, chỗ đứng cạnh giường
const FLOOR_PROBE := 1.2
const BODY_RADIUS := 0.36
const BODY_HEIGHT := 1.7

var piece: Piece


func _init(p_piece: Piece) -> void:
	super(p_piece.def.comfort_kind, p_piece.def.comfort_points)
	piece = p_piece
	add_to_group(Interactor.GROUP)


func is_claimed() -> bool:
	return bool(piece.data.get("home", false))


func interact_prompt() -> String:
	return "Chỗ thức dậy của bạn" if is_claimed() else "Nhận giường này"


func interact(player: Node3D) -> void:
	if is_claimed():
		return
	claimed.emit(piece)
	if player.get(&"is_local"):
		Events.notice.emit("Nếu ngã xuống, bạn sẽ thức dậy ở đây")


## Chỗ trống đầu tiên quanh giường, có sàn đỡ và không vướng tường; chật quá thì đứng ngay trên giường.
func standing_spot() -> Vector3:
	var space := get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.radius = BODY_RADIUS
	shape.height = BODY_HEIGHT
	for side: Vector3 in [Vector3(SIDE, 0, 0.2), Vector3(-SIDE, 0, 0.2), Vector3(SIDE, 0, 0.8), Vector3(-SIDE, 0, 0.8), Vector3(0, 0, 1.5), Vector3(0, 0, -1.5)]:
		# Có vách chắn giữa giường và chỗ đó thì nó ở ngoài nhà.
		var chest := side + Vector3.UP
		var way := PhysicsRayQueryParameters3D.create(global_transform * Vector3(0, 1, clampf(side.z, -0.6, 0.6)), global_transform * chest, Combat.WORLD_MASK)
		way.hit_from_inside = true
		if piece.body:
			way.exclude = [piece.body.get_rid()]
		if not space.intersect_ray(way).is_empty():
			continue
		var above := global_transform * (side + Vector3.UP * 0.5)
		var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(above, above + Vector3.DOWN * FLOOR_PROBE, Combat.WORLD_MASK))
		if floor_hit.is_empty():
			continue
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape
		query.transform.origin = floor_hit.position + Vector3.UP * (BODY_HEIGHT * 0.5 + 0.12)
		query.collision_mask = Combat.WORLD_MASK
		if space.intersect_shape(query, 1).is_empty():
			return floor_hit.position + Vector3.UP * 0.05
	return global_transform * Vector3(0, 0.62, 0)
