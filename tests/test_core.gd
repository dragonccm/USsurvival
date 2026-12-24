extends SceneTree
## Test phần lõi thuần dữ liệu: tools/dev/gd.sh -s res://tests/test_core.gd

var _failed := 0


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		_failed += 1


func _init() -> void:
	var s := WorldState.new()
	s.time_of_day = 23.5
	s.day_length_sec = 24.0
	_check(s.advance(1.0) == 1 and s.day == 2 and is_equal_approx(s.time_of_day, 0.5), "qua nửa đêm sang ngày mới")
	_check(s.advance(48.0) == 2 and s.day == 4, "bước thời gian dài không mất ngày")
	s.time_of_day = 12.0
	_check(s.night_amount() == 0.0, "trưa không phải đêm")
	s.time_of_day = 0.0
	_check(s.night_amount() == 1.0, "nửa đêm là đêm hẳn")
	s.weather_id = &"storm"
	var wire: Dictionary = JSON.parse_string(JSON.stringify(s.to_dict()))
	_check(WorldState.from_dict(wire).to_dict() == s.to_dict(), "WorldState đi qua JSON không đổi")

	var a := WeatherDirector.new(7)
	var b := WeatherDirector.new(7)
	_check(a.defs.size() >= 5, "nạp đủ các kiểu thời tiết")
	var same := true
	var changed := 0
	var cur := &"clear"
	for i in 400:
		var x := a.advance(0.5, cur)
		same = same and x == b.advance(0.5, cur)
		if x != &"":
			changed += 1
			same = same and x != cur
			cur = x
	_check(same, "thời tiết tất định theo seed, không lặp kiểu hiện tại")
	_check(changed >= 25 and changed <= 67, "đổi thời tiết mỗi 3-8 giờ (%d lần/200 giờ)" % changed)
	quit(1 if _failed else 0)
