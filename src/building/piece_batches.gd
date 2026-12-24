class_name PieceBatches
extends Node3D
## Vẽ mọi mảnh bằng MultiMesh, một mẻ cho mỗi (ô đất, loại mảnh). Thêm bớt chỉ ghi vài số vào bộ đệm.

const CELL := 48.0 ## m; vừa đủ một ngôi nhà, để nhà ngoài khung hình không phải vẽ
const START := 16
const NO_SHADOW: Array[StringName] = [&"beam", &"door", &"roof_ridge"] ## nằm trong bóng của tường và mái sẵn rồi
const SMALL_RANGE := 70.0 ## m, xa hơn thì đồ đạc không cần vẽ


class Batch:
	var key: String
	var view := MultiMeshInstance3D.new()
	var pieces: Array[Piece] = []
	var bounds := AABB()


var _library: PieceLibrary
var _batches: Dictionary[String, Batch] = {}


func _init(library: PieceLibrary) -> void:
	_library = library
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func add(piece: Piece) -> void:
	var cell := (piece.at.origin / CELL).floor()
	var key := "%d,%d,%s" % [cell.x, cell.z, piece.def.id]
	var batch: Batch = _batches.get(key)
	if batch == null:
		batch = _new_batch(piece.def)
		batch.key = key
		_batches[key] = batch
	piece.batch = batch
	piece.slot = batch.pieces.size()
	batch.pieces.append(piece)
	var mm := batch.view.multimesh
	if batch.pieces.size() > mm.instance_count:
		mm.instance_count = maxi(mm.instance_count * 2, START) # xoá bộ đệm cũ nên phải ghi lại hết
		for each in batch.pieces:
			refresh(each)
	mm.visible_instance_count = batch.pieces.size()
	batch.bounds = piece.box.bounds if batch.pieces.size() == 1 else batch.bounds.merge(piece.box.bounds)
	batch.view.custom_aabb = batch.bounds.grow(1.5) # mép mái, đầu rồng, mảnh đang đổ
	refresh(piece)


func remove(piece: Piece) -> void:
	var batch := piece.batch
	if batch == null:
		return
	var last: Piece = batch.pieces.pop_back()
	if last != piece: # mảnh cuối dọn vào chỗ trống
		last.slot = piece.slot
		batch.pieces[piece.slot] = last
		refresh(last)
	piece.batch = null
	piece.slot = -1
	batch.view.multimesh.visible_instance_count = batch.pieces.size()
	if batch.pieces.is_empty():
		_batches.erase(batch.key)
		batch.view.queue_free()


## Ghi lại vị trí và màu sau khi mảnh đổi.
func refresh(piece: Piece) -> void:
	if piece.batch == null:
		return
	var mm := piece.batch.view.multimesh
	mm.set_instance_transform(piece.slot, piece.shown)
	mm.set_instance_custom_data(piece.slot, Color(piece.support / float(Piece.FULL), piece.glow, float(piece.open_front), float(piece.open_back)))


func count() -> int:
	return _batches.size()


func _new_batch(def: PieceDef) -> Batch:
	var batch := Batch.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _library.mesh(def)
	batch.view.multimesh = mm
	batch.view.visibility_range_end = SMALL_RANGE if def.small else 0.0
	if def.small or def.id in NO_SHADOW:
		batch.view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch.view)
	return batch
