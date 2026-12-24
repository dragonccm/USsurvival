class_name VfxLight
extends RefCounted
## Yêu cầu chiếu sáng gửi tới VfxLights. Bị ánh sáng quan trọng hơn chiếm chỗ thì slot = -1.

var position := Vector3.ZERO
var color := Color.WHITE
var energy := 2.0
var reach := 6.0
var priority := 0
var life := 0.0 ## 0 = giữ tới khi release()
var age := 0.0
var slot := -1
var done := false


func release() -> void:
	done = true


func power() -> float:
	return energy * pow(1.0 - age / life, 1.6) if life > 0.0 else energy
