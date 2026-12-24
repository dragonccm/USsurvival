class_name MusicMoodPicker
extends RefCounted
## Chọn tâm trạng từ MusicFacts. Thuần logic: có trễ hai chiều và thời gian ở lại tối thiểu để nhạc không giật qua giật lại.
## Ưu tiên: ngã xuống (lặng) > boss > nguy hiểm > khúc kết > bệ rune > nhà > bão, sương > đêm > bình minh > ngày.

const WILD_SKIES: Array[StringName] = [&"storm", &"blizzard", &"fog", &"fimbul", &"fimbul_storm"]
const FINALE: Array[StringName] = [&"crown", &"free"]
const HOME := Vector2(13.0, 20.0) ## m: vào, ra
const SHRINE := Vector2(28.0, 42.0)
const DARK := Vector2(0.6, 0.35) ## night_amount: thành đêm, hết đêm
const DAWN_ENDS := 9.0 ## giờ
const ALARM := 1.0 ## giây bị săn liên tục mới gọi là nguy hiểm
const RELIEF := 8.0 ## giây yên mới gọi là thoát
const LEAST_DANGER := 14.0
const SETTLE := 3.0 ## giây hoàn cảnh mới phải giữ nguyên
const LEAST_CALM := 30.0

var danger := false

var _calm := &""
var _calm_for := 0.0
var _coming := &""
var _coming_for := 0.0
var _hunted := 0.0
var _quiet := 0.0
var _danger_for := 0.0
var _home := false
var _shrine := false
var _dark := false
var _step := &""
var _finale := false
var _loud := false ## lần trước là đánh nhau hoặc lặng


## &"" nghĩa là để lặng.
func feed(facts: MusicFacts, delta: float) -> StringName:
	_latch(facts)
	var place := _place(facts)
	if not facts.alive or facts.boss or facts.boss_falling:
		_end_danger()
		_loud = true
		return &"boss" if facts.alive and facts.boss else &""
	_feel_danger(facts, delta)
	if danger or _finale:
		_loud = true
		return &"danger" if danger else &"epilogue"
	if _loud or _calm == &"": # vừa xong chuyện lớn: nhận ngay hoàn cảnh hiện tại
		_loud = false
		_enter(place)
		return _calm
	_calm_for += delta
	_coming_for = _coming_for + delta if place == _coming else 0.0
	_coming = place
	if place != _calm and _coming_for >= SETTLE and _calm_for >= LEAST_CALM:
		_enter(place)
	return _calm


func finale_over() -> void:
	_finale = false


func _enter(place: StringName) -> void:
	_calm = place
	_coming = place
	_calm_for = 0.0
	_coming_for = 0.0


func _latch(facts: MusicFacts) -> void:
	_home = facts.hearth_gap < (HOME.y if _home else HOME.x)
	_shrine = facts.shrine_gap < (SHRINE.y if _shrine else SHRINE.x)
	_dark = facts.night > (DARK.y if _dark else DARK.x)
	# Nạp game ở khúc cuối thì không diễn lại: chỉ tính lúc bước sang ngay trước mắt.
	if facts.step != _step:
		if _step != &"" and facts.step in FINALE:
			_finale = true
		_step = facts.step


func _place(facts: MusicFacts) -> StringName:
	if _shrine:
		return &"shrine"
	if _home:
		return &"home"
	if facts.weather in WILD_SKIES:
		return &"storm"
	if _dark:
		return &"night"
	return &"dawn" if facts.hour < DAWN_ENDS else &"day"


func _feel_danger(facts: MusicFacts, delta: float) -> void:
	if not danger:
		_hunted = _hunted + delta if facts.hunters_near > 0 else 0.0
		if _hunted >= ALARM:
			danger = true
			_danger_for = 0.0
			_quiet = 0.0
		return
	_danger_for += delta
	_quiet = 0.0 if facts.hunters_far > 0 else _quiet + delta
	if _quiet >= RELIEF and _danger_for >= LEAST_DANGER:
		_end_danger()


func _end_danger() -> void:
	danger = false
	_hunted = 0.0
