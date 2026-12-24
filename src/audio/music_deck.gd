class_name MusicDeck
extends AudioStreamPlayer
## Một đầu phát. Mức đi thẳng từ 0 tới 1, âm lượng là sin của nó: hai đầu đi ngược nhau thì tổng công suất không đổi.

var track: MusicTrack ## null khi trống
var level := 0.0
var at := 0.0 ## giây trong bài
var trim_db := 0.0
var simulated := false ## test: tự đếm giờ, không cần file nhạc

var _goal := 0.0
var _rate := 1.0
var _old: WeakRef


func start(next: MusicTrack, sound: AudioStream, from: float, seconds: float) -> void:
	track = next
	at = from
	level = 0.0
	come(seconds)
	if simulated:
		return
	stream = sound
	volume_linear = 0.0
	play(from)


func come(seconds: float) -> void:
	_goal = 1.0
	_rate = 1.0 / maxf(seconds, 0.05)


func leave(seconds: float) -> void:
	_goal = 0.0
	_rate = 1.0 / maxf(seconds, 0.05)


## Đang tắt dở mà cần chỗ: tắt nhanh hơn, vẫn không cắt cụt.
func hurry(seconds: float) -> void:
	_goal = 0.0
	_rate = maxf(_rate, 1.0 / seconds)


## Đang phát và không phải đang tắt dần.
func is_on() -> bool:
	return track != null and _goal > 0.0


## Bài vừa tắt vẫn còn trong bộ nhớ (không kể khi đầu kia cũng đang phát chính bài đó).
func is_lingering(other: AudioStream) -> bool:
	var sound: AudioStream = _old.get_ref() if _old else null
	return sound != null and sound != other


func gain() -> float:
	return sin(level * PI * 0.5)


func advance(delta: float, duck_db: float) -> void:
	if track == null:
		return
	level = move_toward(level, _goal, _rate * delta)
	if simulated:
		at += delta
	elif playing:
		at = get_playback_position()
	if (level <= 0.0 and _goal <= 0.0) or (not simulated and not playing):
		_empty()
		return
	if not simulated:
		volume_linear = gain() * db_to_linear(track.gain_db() + trim_db + duck_db)


func _empty() -> void:
	stop()
	_old = weakref(stream) if stream else null
	stream = null # trả bộ nhớ của bài
	track = null
	level = 0.0
	_goal = 0.0
