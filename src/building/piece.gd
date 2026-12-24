class_name Piece
extends RefCounted
## Một mảnh đã dựng: dữ liệu lưu, hình khối, độ vững. Phần nhìn ở PieceBatches, va chạm ở PieceBody.

const FULL := 100

var def: PieceDef
var at: Transform3D
var data: Dictionary ## chính là mục trong WorldState.structures
var box: PieceBox
var snaps: PackedVector3Array = [] ## toạ độ thế giới
var links: Array[Piece] = [] ## những mảnh đang chạm vào nó
var grounded := false
var support := 0 ## 0..100; 0 là không có gì đỡ
var open_front := true ## phía -Z không có mái che: ướt mưa, bám tuyết, bắt nắng
var open_back := true ## phía +Z cũng vậy; vách thường một mặt trong nhà một mặt ngoài trời
var body: PieceBody
var prop: Node3D ## bếp, giường, cánh cửa, đồ tiện nghi

# Phần nhìn, chỉ PieceBatches và PieceMotion đụng tới.
var batch: PieceBatches.Batch
var slot := -1
var shown: Transform3D ## khác at khi đang dựng lên, đổ xuống hoặc mở cửa
var glow := 0.0


func _init(p_def: PieceDef, p_at: Transform3D, p_data: Dictionary) -> void:
	def = p_def
	at = p_at
	shown = p_at
	data = p_data
	box = PieceBox.of(def, at)
	for point in def.snaps:
		snaps.append(at * point)


static func place_of(origin: Vector3, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), origin)


static func to_data(def: PieceDef, origin: Vector3, yaw: float) -> Dictionary:
	return {"id": String(def.id), "at": [origin.x, origin.y, origin.z], "yaw": yaw}


## null khi mục lưu hỏng hoặc mảnh không còn trong game.
static func from_data(entry: Dictionary) -> Piece:
	var kind := PieceCatalog.find(StringName(entry.get("id", "")))
	var spot: Variant = entry.get("at")
	if kind == null or not spot is Array or spot.size() != 3:
		return null
	var origin := Vector3(float(spot[0]), float(spot[1]), float(spot[2]))
	return Piece.new(kind, place_of(origin, float(entry.get("yaw", 0.0))), entry) if origin.is_finite() else null
