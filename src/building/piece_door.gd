class_name PieceDoor
extends Node3D
## Cánh cửa: bấm E để mở ra phía xa người bấm. Trạng thái nằm trong mục lưu: open = -1, 0, 1.

const HINGE := Vector3(-0.62, 0.0, 0.0)
const ANGLE := deg_to_rad(104.0)
const MIDDLE := 1.0 ## m, chỗ tính khoảng cách tương tác

var _piece: Piece
var _motion: PieceMotion
var _batches: PieceBatches
var _from := 0.0
var _angle := 0.0
var _progress := 1.0


func _init(piece: Piece, motion: PieceMotion, batches: PieceBatches) -> void:
	_piece = piece
	_motion = motion
	_batches = batches
	position = piece.at * Vector3(0, MIDDLE, 0)
	add_to_group(Interactor.GROUP)


func _ready() -> void:
	_angle = _wanted()
	_apply()


func is_open() -> bool:
	return float(_piece.data.get("open", 0.0)) != 0.0


func interact_prompt() -> String:
	return "Đóng cửa" if is_open() else "Mở cửa"


func interact(player: Node3D) -> void:
	var side := signf((_piece.at.affine_inverse() * player.global_position).z)
	_piece.data["open"] = 0.0 if is_open() else (side if side != 0.0 else 1.0)
	_from = _angle
	_progress = 0.0
	_motion.swing(self)


## true khi đã xong.
func swing_step(share: float) -> bool:
	_progress = minf(_progress + share, 1.0)
	_angle = lerpf(_from, _wanted(), smoothstep(0.0, 1.0, _progress))
	_apply()
	return _progress >= 1.0


func _wanted() -> float:
	return ANGLE * float(_piece.data.get("open", 0.0))


func _apply() -> void:
	var turn := Transform3D(Basis(), HINGE) * Transform3D(Basis(Vector3.UP, _angle), Vector3.ZERO) * Transform3D(Basis(), -HINGE)
	_piece.shown = _piece.at * turn
	_batches.refresh(_piece)
	if _piece.body:
		_piece.body.transform = _piece.shown
