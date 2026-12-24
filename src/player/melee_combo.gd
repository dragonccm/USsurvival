class_name MeleeCombo
extends RefCounted
## Nhịp của chuỗi nhát chém: đang ở nhát nào, đã tới lúc trúng chưa, có được nối nhát kế không.
## Thuần thời gian, không biết gì về hoạt ảnh hay mục tiêu.

var weapon: WeaponDef
var step := -1 ## nhát đang vung; -1 khi tay rảnh
var time := 0.0

var _grace: float
var _struck := false
var _queued := false ## một lần bấm trong lúc vung được giữ cho nhát kế
var _next := 0


func _init(p_weapon: WeaponDef, grace: float) -> void:
	weapon = p_weapon
	_grace = grace


## Gọi khi vừa bấm đánh.
func press() -> void:
	_queued = true


## Muốn ra nhát mới và tay đã sẵn sàng.
func wants_swing() -> bool:
	return _queued and not is_busy()


## Đang giữ một lần bấm cho nhát kế.
func is_queued() -> bool:
	return _queued


## Bắt đầu nhát kế trong chuỗi; trả về chỉ số nhát.
func begin() -> int:
	step = _next
	_next = (step + 1) % weapon.combo.size()
	time = 0.0
	_struck = false
	_queued = false
	return step


## Bỏ lần bấm đang chờ (vd không đủ thể lực).
func forget_press() -> void:
	_queued = false


## Trả về true đúng một lần cho mỗi nhát, ở thời điểm lưỡi rìu chạm đích.
func tick(delta: float) -> bool:
	if step < 0:
		return false
	time += delta
	if not _struck and time >= weapon.hit_time[step]:
		_struck = true
		return true
	if time >= weapon.chain_time[step] + _grace:
		cancel()
	return false


## Còn đang trong nhát chém, chưa được làm việc khác.
func is_busy() -> bool:
	return step >= 0 and time < weapon.chain_time[step]


## Trước khi trúng thì đòn đã cam kết: không né hay giơ khiên để huỷ được.
func is_committed() -> bool:
	return step >= 0 and not _struck


func cancel() -> void:
	step = -1
	time = 0.0
	_next = 0
	_queued = false
