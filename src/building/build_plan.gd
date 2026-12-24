class_name BuildPlan
extends RefCounted
## Một lần định đặt: mảnh gì, ở đâu, được không và vì sao không.

var def: PieceDef
var origin := Vector3.ZERO
var yaw := 0.0
var box: PieceBox
var snapped := false
var refusal := "" ## "" là đặt được
var support := 0


static func make(p_def: PieceDef, p_origin: Vector3, p_yaw: float, p_snapped := false) -> BuildPlan:
	var plan := BuildPlan.new()
	plan.def = p_def
	plan.origin = p_origin
	plan.yaw = wrapf(p_yaw, -PI, PI)
	plan.box = PieceBox.of(p_def, plan.place())
	plan.snapped = p_snapped
	return plan


func place() -> Transform3D:
	return Piece.place_of(origin, yaw)


func is_ok() -> bool:
	return refusal == ""
