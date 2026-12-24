extends SceneTree
## Test lõi chiến đấu thuần dữ liệu.

var _failed := 0


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		_failed += 1


func _init() -> void:
	var hit := HitInfo.create(null, Combat.UNDEAD, {&"slash": 10.0, &"frost": 4.0})
	_check(is_equal_approx(hit.total({&"slash": 0.5, &"frost": 2.0}), 13.0), "kháng tính theo từng loại")
	_check(is_equal_approx(hit.scaled(2.0).total(), 28.0), "nhân sát thương")

	var burn := EffectDef.new()
	burn.id = &"burn"
	burn.duration = 2.0
	burn.damage_per_second = {&"fire": 5.0}
	burn.modifiers = {&"move_speed": 0.8, &"resist_frost": 0.5}
	var s := StatusEffects.new()
	s.apply(burn)
	s.apply(burn, 1.0)
	_check(is_equal_approx(s.time_left(&"burn"), 2.0), "áp lại không làm ngắn đi")
	_check(is_equal_approx(s.multiplier(&"move_speed"), 0.8) and s.multiplier(&"xp") == 1.0, "hệ số")
	_check(is_equal_approx(s.resist().get(&"frost", 1.0), 0.5), "kháng từ trạng thái")
	var sum := 0.0
	for i in 30:
		sum += float(s.tick(0.1).get(&"fire", 0.0))
	_check(absf(sum - 10.0) < 0.01, "tổng sát thương cháy không phụ thuộc bước (%.2f)" % sum)
	_check(not s.has(&"burn"), "hết hạn thì mất")
	quit(1 if _failed else 0)
