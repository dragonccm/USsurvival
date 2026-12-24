class_name PieceBody
extends StaticBody3D
## Va chạm của một mảnh: vài hộp dùng chung hình. Tia ngắm hỏi piece để biết đang chỉ vào mảnh nào.

const PICK_LAYER := 0b100000 ## đồ đi xuyên qua được (cờ, đầu rồng): chỉ tia ngắm khi xây mới thấy

var piece: Piece


func _init(p_piece: Piece, library: PieceLibrary) -> void:
	piece = p_piece
	collision_mask = 0
	transform = piece.at
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var solids := library.shapes(piece.def)
	collision_layer = PICK_LAYER if solids.is_empty() else TerrainChunk.COLLISION_LAYERS
	if solids.is_empty():
		var shape := BoxShape3D.new()
		shape.size = piece.def.contact_size
		solids = [[Transform3D(Basis(), piece.def.contact_at), shape]]
	for solid: Array in solids:
		var id := create_shape_owner(self)
		shape_owner_set_transform(id, solid[0])
		shape_owner_add_shape(id, solid[1])


## Mảnh mà vật này thuộc về; null nếu là đất, cây, trại...
static func piece_of(collider: Object) -> Piece:
	var node := collider as Node
	while node:
		if node is PieceBody:
			return node.piece
		if node.has_meta(&"piece"):
			return node.get_meta(&"piece")
		node = node.get_parent()
	return null
