class_name WildSite
extends RefCounted
## Chỗ ở của một bầy trên bản đồ: nhớ thành viên và con nào đang chờ được thay.

var index := 0
var def: PackDef
var home := Vector3.ZERO
var members: Array[StringName] = []
var back_at: PackedFloat32Array = [] ## ngày (cả phần lẻ) con này có lại; < 0 là còn sống
var pack: AnimalPack ## null khi đang ngủ ngoài tầm nhìn


## Chỉ số các con có mặt vào ngày này.
func present(today: float) -> Array[int]:
	var out: Array[int] = []
	for i in members.size():
		if today >= back_at[i]:
			out.append(i)
	return out
