extends Node
## Thân của test_audio.gd: luật chọn nhạc chạy bằng trạng thái giả và giờ giả, rồi nạp và phát thật (trình phát câm).

const STEP := 0.05

var _failed := 0
var _d: MusicDirector
var _worst_power := 0.0 ## tổng công suất lệch khỏi 1 nhiều nhất trong lúc hai đầu đổi chỗ
var _worst_jump := 0.0


func _ready() -> void:
	MusicDirector.settings_path = OS.get_temp_dir().path_join("norse_audio_test_%d.cfg" % OS.get_process_id())
	_test_data()
	_test_opening_and_gaps()
	_test_hysteresis()
	_test_dwell()
	_test_fight_and_resume()
	_test_fight_in_silence()
	_test_priority()
	_test_death_and_pause()
	_test_finale()
	_test_new_saga()
	_test_long_boss()
	_test_storm_of_changes()
	_test_settings()
	await _test_real_sound()
	DirAccess.remove_absolute(MusicDirector.settings_path)
	print("\n%s (%d lỗi)" % ["ĐẠT" if _failed == 0 else "HỎNG", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _check(what: String, ok: bool, detail: Variant = "") -> void:
	print("  %s %s %s" % ["ok  " if ok else "FAIL", what, detail])
	_failed += int(not ok)


func _fresh() -> void:
	if _d:
		_d.free()
	_d = MusicDirector.new()
	_d.simulated = true
	_d.front.simulated = true
	_d.back.simulated = true
	_d._rng.seed = 11
	add_child(_d)


## Chạy giờ giả với một hoàn cảnh; soi luôn những điều phải đúng ở mọi khung hình.
func _run(facts: MusicFacts, seconds: float, paused := false) -> void:
	var look := 0.0
	for i in roundi(seconds / STEP):
		look -= STEP
		if look <= 0.0001 and not paused:
			look = MusicDirector.LOOK_STEP
			_d.hear(facts, look)
		var before := {_d.front: _d.front.level, _d.back: _d.back.level}
		_d.step(STEP, paused)
		for deck: MusicDeck in before:
			if deck.track and deck.level > 0.0:
				_worst_jump = maxf(_worst_jump, absf(deck.level - before[deck]))


func _facts(changes := {}) -> MusicFacts:
	var facts := MusicFacts.new()
	facts.step = &"gather"
	for key: String in changes:
		facts.set(key, changes[key])
	return facts


func _playing() -> StringName:
	return _d.front.track.id if _d.front.is_on() else &""


func _test_data() -> void:
	print("\n_test_data")
	_fresh()
	_check("mười bản nhạc, chín tâm trạng", _d.tracks.size() == 10 and _d.moods.size() == 9)
	var used: Dictionary[StringName, bool] = {}
	var loudest := -INF
	for id in _d.moods:
		var def := _d.moods[id]
		_check("%s chỉ dùng bản có thật" % id, not def.tracks.is_empty() and def.tracks.all(func(t: StringName) -> bool: return _d.tracks.has(t)))
		for t in def.tracks:
			used[t] = true
			loudest = maxf(loudest, _d.tracks[t].peak + _d.tracks[t].gain_db() + def.trim_db)
	_check("bản nào cũng có chỗ dùng", used.size() == 10)
	_check("đỉnh to nhất sau khi bù còn dưới -2 dB", loudest < -2.0, "%.1f dB" % loudest)
	_check("có bus Music riêng", AudioServer.get_bus_index(MusicDirector.BUS) > 0)


func _test_opening_and_gaps() -> void:
	print("\n_test_opening_and_gaps")
	_fresh()
	var day := _facts()
	_run(day, 1.0)
	_check("mở màn lặng một chút", _playing() == &"")
	_run(day, 10.0)
	_check("rồi nhạc ban ngày", _d.mood == &"day" and _playing() in _d.moods[&"day"].tracks, _playing())
	var heard: Array[StringName] = [_playing()]
	var silences: Array[float] = []
	var silent := 0.0
	for i in 12000: # 3 giờ 20 phút
		_run(day, 1.0)
		if _playing() == &"":
			silent += 1.0
		elif silent > 0.0:
			silences.append(silent)
			silent = 0.0
			heard.append(_playing())
	var repeats := range(1, heard.size()).filter(func(i: int) -> bool: return heard[i] == heard[i - 1]).size()
	_check("nghe nhiều bài, không bài nào lặp ngay", heard.size() > 20 and repeats == 0, heard.size())
	var gap := _d.moods[&"day"].gap
	_check("giữa hai bài có khoảng lặng đúng tầm", silences.min() >= gap.x - 2.0 and silences.max() <= gap.y + 2.0, "%d..%d giây" % [silences.min(), silences.max()])


func _test_hysteresis() -> void:
	print("\n_test_hysteresis")
	_fresh()
	var day := _facts()
	_run(day, 40.0)
	var flips := 0
	var was := _d.mood
	for i in 200: # quái thấy rồi mất dấu mỗi nửa giây
		_run(_facts({"hunters_near": i % 2, "hunters_far": i % 2}), 0.5)
		flips += int(_d.mood != was)
		was = _d.mood
	_check("bị thoáng thấy thì chưa vào nhạc trận", flips == 0, flips)
	_run(_facts({"hunters_near": 1, "hunters_far": 1}), 2.0)
	_check("bị săn hơn một giây thì vào trận", _d.mood == &"danger")
	flips = 0
	was = _d.mood
	for i in 60: # chạy ra chạy vào tầm gần, lúc mất dấu 5 giây
		_run(_facts({"hunters_near": 0, "hunters_far": i % 2}), 5.0)
		flips += int(_d.mood != was)
		was = _d.mood
	_check("lúc mất dấu lúc thấy lại: vẫn một mạch", flips == 0, flips)
	_run(day, 7.0)
	_check("vừa yên 7 giây: chưa buông", _d.mood == &"danger")
	_run(day, 2.0)
	_check("yên hơn 8 giây: hết trận", _d.mood == &"day")
	_run(day, 60.0)
	flips = 0
	was = _d.mood
	for i in 100: # đứng ngay mép trại, bước qua bước lại
		_run(_facts({"hearth_gap": 12.0 if i % 2 else 16.0}), 10.0)
		flips += int(_d.mood != was)
		was = _d.mood
	_check("quanh quẩn mép trại chỉ đổi một lần", flips == 1, flips)


func _test_dwell() -> void:
	print("\n_test_dwell")
	_fresh()
	_run(_facts(), 5.0)
	_run(_facts({"hearth_gap": 4.0}), 10.0)
	_check("chưa ở đủ lâu thì chưa đổi", _d.mood == &"day")
	_run(_facts({"hearth_gap": 4.0}), 25.0)
	_check("đủ lâu thì nhạc nhà", _d.mood == &"home" and _playing() in _d.moods[&"home"].tracks, _playing())
	_fresh()
	_run(_facts({"hour": 7.0}), 60.0)
	var song := _playing()
	_check("bình minh", _d.mood == &"dawn", song)
	_run(_facts({"hour": 9.5}), 20.0)
	_check("sang ngày: bài hợp cả hai thì để hát tiếp", _d.mood == &"day" and _playing() == song and _d.front.at > 60.0)
	_run(_facts({"night": 1.0, "hour": 22.0}), 40.0)
	_check("đêm", _d.mood == &"night" and _playing() in _d.moods[&"night"].tracks, _playing())
	_run(_facts({"night": 1.0, "hour": 22.0, "weather": &"blizzard"}), 40.0)
	_check("bão tuyết", _d.mood == &"storm" and _playing() in _d.moods[&"storm"].tracks, _playing())


func _test_fight_and_resume() -> void:
	print("\n_test_fight_and_resume")
	_fresh()
	var foe := _facts({"hunters_near": 2, "hunters_far": 2})
	_run(_facts(), 60.0)
	var song := _playing()
	var left := _d.front.at
	_run(foe, 1.5)
	_check("vào trận ngay ở chỗ mạnh", _playing() == &"soulforge" and _d.front.at >= 140.0, _d.front.at)
	_worst_power = 0.0
	for i in 60:
		_run(foe, STEP)
		_worst_power = maxf(_worst_power, absf(_d.front.gain() ** 2 + _d.back.gain() ** 2 - 1.0))
	_check("đang chuyển, tổng công suất không đổi", _worst_power < 0.001, _worst_power)
	_run(foe, 30.0)
	_check("bài cũ đã trả bộ nhớ", _d.back.track == null)
	_run(_facts(), 12.0)
	_check("xong trận thì bài cũ nối đúng chỗ dở", _playing() == song and absf(_d.front.at - left) < 8.0, "%s %.0f -> %.0f" % [song, left, _d.front.at])
	_run(foe, 4.0)
	_check("trận sau vào ở chỗ mạnh khác", _playing() == &"soulforge" and _d.front.at >= 264.0, _d.front.at)
	_run(foe, 320.0)
	_run(_facts(), 12.0)
	_check("đánh quá lâu thì quên bài dở, sang bài khác từ đầu", _playing() != &"" and _d.front.at < 10.0, "%s %.0f" % [_playing(), _d.front.at])


func _test_fight_in_silence() -> void:
	print("\n_test_fight_in_silence")
	_fresh()
	_run(_facts(), 20.0)
	while _playing() != &"":
		_run(_facts(), 1.0)
	_run(_facts({"hunters_near": 1, "hunters_far": 1}), 20.0)
	_check("đang lặng vẫn vào trận ngay", _playing() == &"soulforge")
	_run(_facts(), 16.0)
	_check("xong trận trả lại khoảng lặng", _d.mood == &"day" and _playing() == &"")
	_run(_facts(), 130.0)
	_check("rồi nhạc lại lên", _playing() in _d.moods[&"day"].tracks, _playing())


func _test_priority() -> void:
	print("\n_test_priority")
	_fresh()
	var all := {"hunters_near": 5, "hunters_far": 5, "hearth_gap": 2.0, "shrine_gap": 2.0, "night": 1.0, "weather": &"storm"}
	_run(_facts(all), 20.0)
	_check("nguy hiểm trên nhà, rune, đêm, bão", _d.mood == &"danger")
	_run(_facts(all.merged({"boss": true})), 0.6)
	_check("boss trên hết, vào tức thì", _d.mood == &"boss" and _d.front.is_on() == true)
	_run(_facts(all.merged({"boss": true})), 5.0)
	_check("nhạc boss", _playing() == &"thundershade", _playing())
	_run(_facts({"boss_falling": true}), 6.0)
	_check("hạ xong thì lặng", _d.mood == &"" and _playing() == &"" and _d.front.track == null)
	_run(_facts(all.merged({"hunters_near": 0, "hunters_far": 0}, true)), 10.0)
	_check("rune trên nhà", _d.mood == &"shrine" and _playing() == &"skystone")


func _test_death_and_pause() -> void:
	print("\n_test_death_and_pause")
	_fresh()
	var foe := _facts({"hunters_near": 1, "hunters_far": 1})
	_run(foe, 20.0)
	_run(_facts({"alive": false, "hunters_near": 1, "hunters_far": 1}), 4.0)
	_check("ngã xuống thì nhạc tắt hẳn", _d.mood == &"" and _d.front.track == null and _d.back.track == null)
	_run(_facts({"hearth_gap": 2.0}), 2.0)
	_check("vừa tỉnh dậy còn lặng", _playing() == &"")
	_run(_facts({"hearth_gap": 2.0}), 6.0)
	_check("rồi nhạc nhà, không phải nhạc trận", _d.mood == &"home" and _playing() in _d.moods[&"home"].tracks)
	_run(_facts({"hearth_gap": 2.0}), 10.0)
	_run(null, 2.0, true)
	_check("tạm dừng thì nhỏ đi", is_equal_approx(_d._duck, MusicDirector.DUCK_DB) and _playing() != &"")
	_run(_facts({"hearth_gap": 2.0}), 2.0)
	_check("chơi tiếp thì to lại", _d._duck == 0.0)


func _test_finale() -> void:
	print("\n_test_finale")
	_fresh()
	_run(_facts({"step": &"crown"}), 60.0)
	_check("nạp game ở khúc cuối: không diễn lại đoạn kết", _d.mood == &"day")
	_run(_facts({"step": &"free"}), 5.0)
	_check("cây sáng lên trước mắt: nhạc kết", _d.mood == &"epilogue" and _playing() == &"goldleaf")
	_run(_facts({"step": &"free"}), 320.0)
	_check("hết bài thì về lại đời thường", _d.mood == &"day")


func _test_new_saga() -> void:
	print("\n_test_new_saga")
	_fresh()
	_run(_facts({"step": &"altar", "boss": true}), 20.0)
	_d.meet(null)
	_check("saga mới: bài cũ tắt dần chứ không cụt", _d.front.track != null and not _d.front.is_on())
	_run(_facts({"step": &"volva", "hour": 8.5}), 6.0)
	_check("rồi nhạc bình minh", _d.mood == &"dawn" and _playing() in _d.moods[&"dawn"].tracks, _playing())


func _test_long_boss() -> void:
	print("\n_test_long_boss")
	_fresh()
	var fight := _facts({"boss": true})
	_run(fight, 3.0)
	var ok := true
	for i in 1500:
		_run(fight, 1.0)
		ok = ok and _playing() == &"thundershade" and _d.front.at < 311.0
	_check("trận 25 phút: vòng về chỗ mạnh, không rơi vào đoạn kết", ok)


## Một giờ hoàn cảnh ngẫu nhiên: hai đầu phát, chuyển mềm, đánh nhau luôn có nhạc.
func _test_storm_of_changes() -> void:
	print("\n_test_storm_of_changes")
	_fresh()
	_worst_jump = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var mute_fights := 0
	for i in 900:
		var hunted := int(rng.randf() < 0.35)
		var facts := _facts({"alive": rng.randf() > 0.06, "boss": rng.randf() < 0.08, "hunters_near": hunted, "hunters_far": hunted,
			"hearth_gap": rng.randf_range(1.0, 60.0), "shrine_gap": rng.randf_range(5.0, 200.0), "night": rng.randf(),
			"weather": [&"clear", &"storm"][rng.randi() % 2]})
		_run(facts, rng.randf_range(0.2, 8.0))
		_run(facts, 0.7)
		if _d.mood in [&"danger", &"boss"] and not _d.front.is_on():
			mute_fights += 1
	_check("mức âm không bao giờ nhảy cóc", _worst_jump <= STEP / MusicDirector.HURRY + 0.001, _worst_jump)
	_check("đánh nhau thì luôn có nhạc", mute_fights == 0, mute_fights)


func _test_settings() -> void:
	print("\n_test_settings")
	MusicDirector.set_volume(0.35)
	MusicDirector.volume = 1.0
	MusicDirector.load_settings()
	var bus := AudioServer.get_bus_index(MusicDirector.BUS)
	_check("âm lượng lưu và nạp lại được", is_equal_approx(MusicDirector.volume, 0.35) and is_equal_approx(AudioServer.get_bus_volume_linear(bus), 0.35 * 0.35))
	MusicDirector.set_volume(0.0)
	_check("kéo về 0 là tắt hẳn", AudioServer.is_bus_mute(bus))
	MusicDirector.set_volume(0.8)
	_check("kéo lên là có lại", not AudioServer.is_bus_mute(bus))


## File thật, luồng nạp thật: đúng độ dài, không bao giờ quá hai bài trong bộ nhớ, tắt xong là trả.
func _test_real_sound() -> void:
	print("\n_test_real_sound")
	_d.free()
	_d = MusicDirector.new()
	add_child(_d)
	_d.set_process(false)
	var most := 0
	var worst_ms := 0.0
	var worst_serve := 0.0
	var wrong: Array[StringName] = []
	for id in _d.tracks:
		_d._wish = _d.tracks[id]
		_d._wish_fade = 0.2
		_d._wish_at = 100.0
		_d._wish_fresh = true
		_d.mood = &"day"
		var start := Time.get_ticks_msec()
		while _d._wish and Time.get_ticks_msec() - start < 20000:
			var from := Time.get_ticks_usec()
			_d._serve()
			worst_serve = maxf(worst_serve, (Time.get_ticks_usec() - from) / 1000.0)
			_d.front.advance(0.02, 0.0)
			_d.back.advance(0.02, 0.0)
			worst_ms = maxf(worst_ms, (Time.get_ticks_usec() - from) / 1000.0)
			most = maxi(most, _d.tracks.values().filter(func(t: MusicTrack) -> bool: return ResourceLoader.has_cached(t.path)).size())
			await get_tree().process_frame
		if _d.front.track != _d.tracks[id] or absf(_d.front.stream.get_length() - _d.tracks[id].length) > 1.5:
			wrong.append(id)
	_check("mười bản đều nạp, phát được và đúng độ dài ghi trong dữ liệu", wrong.is_empty(), wrong)
	_check("nhiều nhất hai bài trong bộ nhớ", most <= 2, most)
	print("  luồng chính bận nhiều nhất %.2f ms khi vào bài (_serve %.2f)" % [worst_ms, worst_serve])
	var at := _d.front.get_playback_position()
	await get_tree().create_timer(0.5).timeout
	_check("đang chạy thật", _d.front.get_playback_position() > at and at >= 100.0, at)
	_d.mood = &""
	_d._hush(0.0)
	while _d.front.track or _d.back.track or _d.front.is_lingering(null) or _d.back.is_lingering(null):
		_d.step(0.05)
		await get_tree().process_frame
	_check("tắt xong thì không còn bài nào trong bộ nhớ", _d.tracks.values().all(func(t: MusicTrack) -> bool: return not ResourceLoader.has_cached(t.path)))
	_d.queue_free()
	await get_tree().process_frame
