class_name PlayerIntent
extends RefCounted
## Ý định của người chơi trong một tick vật lý. Bàn phím, mạng hay kịch bản test đều chỉ tạo ra lớp này.

var move := Vector2.ZERO ## x phải, y lùi (âm là tiến), độ dài <= 1, tương đối với look_yaw
var look_yaw := 0.0 ## radian quanh trục Y; 0 = nhìn về -Z
var look_pitch := 0.0 ## dương = nhìn lên
var sprint := false
var walk := false
var jump := false ## vừa bấm
var jump_held := false ## còn giữ phím: quyết định nhảy cao hay thấp
var dodge := false
var interact := false
var attack := false ## vừa bấm
var block := false ## còn giữ
var tool: StringName = &"" ## muốn cầm món này (vòng chọn đồ nghề); rỗng là giữ nguyên
var swap_tool := false ## đổi lại món cầm trước đó
var cast_slot := -1 ## ô phép 0–5 vừa bấm (4, 5 là phép học thêm)
var eat_slot := -1 ## ô 0–4 trên thắt lưng (PlayerState.belt) vừa bấm


## Hướng muốn đi trong thế giới, độ dài giữ nguyên độ nghiêng cần gạt.
func world_direction() -> Vector3:
	var m := move.limit_length(1.0)
	return Vector3(m.x, 0.0, m.y).rotated(Vector3.UP, look_yaw)


func look_basis() -> Basis:
	return Basis.from_euler(Vector3(look_pitch, look_yaw, 0.0))
