class_name ComfortProp
extends Node3D
## Đồ tiện nghi: Survival đếm mỗi loại một lần để tính thời gian Nghỉ Ngơi.

var comfort_kind: StringName
var comfort_points := 1


func _init(kind: StringName, points: int) -> void:
	comfort_kind = kind
	comfort_points = points
	add_to_group(&"comfort")
