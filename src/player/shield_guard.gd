class_name ShieldGuard
extends RefCounted
## Nhịp giơ khiên: cửa sổ đỡ chuẩn ở đầu mỗi lần giơ, và thời gian nghỉ để bấm liên tục không ăn gian được.

var raised := false

var _window: float
var _rearm: float
var _raised_time := 0.0
var _lowered_time := INF ## vào game là sẵn sàng ngay
var _armed := false
var _rewarded := false


func _init(window: float, rearm: float) -> void:
	_window = window
	_rearm = rearm


func tick(want: bool, delta: float) -> void:
	if want:
		if not raised:
			raised = true
			_armed = _lowered_time >= _rearm
			_raised_time = 0.0
		else:
			_raised_time += delta
	elif raised:
		lower()
	else:
		_lowered_time += delta


func lower() -> void:
	if raised:
		raised = false
		_lowered_time = _rearm if _rewarded else 0.0
		_rewarded = false


func can_parry() -> bool:
	return raised and _armed and _raised_time < _window


## Đỡ chuẩn xong thì được thưởng: lần giơ kế tiếp không phải chờ.
func reward_parry() -> void:
	_rewarded = true
