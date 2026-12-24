extends SceneTree
## Test sinh vật trên đảo giả với bia tập.

const STEP := 1.0 / 60.0
const HASTE := 12 ## chạy nhanh gấp mấy lần thời gian thực; mỗi tick vẫn đúng 1/60 giây

var _failed := 0
var _world: Node3D
var _state: WorldState
var _manager: Node3D
var _dummy: CharacterBody3D
var _events: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	Engine.physics_ticks_per_second = 60 * HASTE
	Engine.time_scale = HASTE
	Engine.max_physics_steps_per_frame = 40
	_events = root.get_node("Events")
	for test: Callable in [
		_test_vitals, _test_sight, _test_hearing, _test_wall, _test_chase_and_hit, _test_dodge, _test_parry,
		_test_no_stunlock, _test_one_event, _test_status, _test_archer, _test_archer_repositions, _test_arrow_wall,
		_test_arrow_answers, _test_leash, _test_sanctuary, _test_give_up_slot, _test_left_behind, _test_knockback, _test_slots, _test_detour, _test_water, _test_ground_handover, _test_feet, _test_wolf,
		_test_wolf_life, _test_camps, _test_camp_respawn, _test_night, _test_pool, _test_cost,
	]:
		print("\n", test.get_method())
		seed(7)
		await test.call()
		await _clean()
	print("\n%s (%d lỗi)" % ["ĐẠT" if _failed == 0 else "HỎNG", _failed])
	quit(1 if _failed > 0 else 0)


func _test_vitals() -> void:
	var v: RefCounted = load("res://src/creatures/creature_vitals.gd").new()
	var def: Resource = load("res://data/creatures/draugr.tres")
	v.reset(def)
	v.receive(HitInfo.create(null, Combat.PLAYERS, {&"fire": 10.0}))
	_check("draugr yếu với lửa (%.1f)" % v.last_amount, v.last_amount > 12.0)
	v.receive(HitInfo.create(null, Combat.PLAYERS, {&"frost": 10.0}, 30.0))
	_check("và kháng băng (%.1f)" % v.last_amount, v.last_amount < 8.0)
	v.tick(1.0)
	_check("thanh choáng giữ nguyên lúc đầu", is_equal_approx(v.stagger, 30.0))
	for i in 5:
		v.tick(1.0)
	_check("rồi tụt hết", v.stagger == 0.0)
	v.receive(HitInfo.create(null, Combat.PLAYERS, {}, 35.0))
	v.receive(HitInfo.create(null, Combat.PLAYERS, {}, 35.0))
	_check("đầy thì choáng", v.staggered > 0.0)


func _test_sight() -> void:
	await _stage(Vector3(0, 2, -10))
	var c := _spawn(&"draugr", Vector3(0, 2, 0), 0.0)
	await _until(func() -> bool: return c.senses.has_target(), 1.0)
	_check("thấy kẻ địch trước mặt", c.senses.target == _dummy and c.brain.current == &"chase")
	await _clean()
	await _stage(Vector3(0, 2, 10))
	c = _spawn(&"draugr", Vector3(0, 2, 0), 0.0)
	await _hold(c, 0.0, 1.5)
	_check("không thấy kẻ đứng yên sau lưng", not c.senses.has_target() and c.brain.current == &"patrol")


func _test_hearing() -> void:
	await _stage(Vector3(0, 2, 10))
	var c := _spawn(&"draugr", Vector3(0, 2, 0), 0.0)
	_dummy.velocity = Vector3(2.0, 0, 0)
	await _hold(c, 0.0, 0.6)
	_check("đi bộ sau lưng thì không nghe", c.brain.current == &"patrol")
	_dummy.global_position = Vector3(-3, 2, 10)
	_dummy.velocity = Vector3(7.6, 0, 0)
	await _until(func() -> bool: return c.brain.current != &"patrol", 0.8)
	_check("nước rút thì nghe thấy (%s)" % c.brain.current, c.brain.current in [&"investigate", &"chase"])


func _test_wall() -> void:
	await _stage(Vector3(0, 2, -8))
	_world.add_wall(Vector3(0, 2, -4), Vector3(8, 4, 0.5))
	await _seconds(0.05)
	var c := _spawn(&"draugr", Vector3(0, 2, 0), 0.0)
	await _hold(c, 0.0, 1.2)
	_check("không nhìn xuyên tường", not c.senses.has_target())


func _test_chase_and_hit() -> void:
	await _stage(Vector3(0, 2, -9))
	var c := _spawn(&"draugr", Vector3(0, 2, 0), 0.0)
	await _until(func() -> bool: return c.brain.current == &"attack", 6.0)
	_check("đuổi tới và ra đòn", c.brain.current == &"attack")
	_check("đứng trong tầm (%.2f m)" % _gap(c), _gap(c) <= c.def.attack_range + 0.1)
	var t := 0.0
	while _dummy.hits.is_empty() and t < 2.0:
		await physics_frame
		t += STEP
	var attack: Resource = c.brain._state._attack
	_check("trúng đúng lúc hit_time (%.2f / %.2f)" % [t, attack.hit_time], absf(t - attack.hit_time) < 0.06)
	_check("một cú chỉ trúng một lần", _dummy.hits.size() == 1)
	_check("đòn có choáng, đẩy lùi, đỡ được", _dummy.hits.size() == 1 and _dummy.hits[0].stagger > 0.0
		and _dummy.hits[0].knockback > 0.0 and _dummy.hits[0].can_parry)


## Bắt đầu né ngang ở giữa cú lấy đà thì mọi đòn đều phải trượt.
func _test_dodge() -> void:
	for clip: StringName in [&"attack", &"attack_2"]:
		await _stage(Vector3(0, 2, -1.6))
		var c := _spawn(&"draugr", Vector3(0, 2, 0), 0.0)
		await _until(func() -> bool: return c.brain.current == &"attack" and c.brain._state._attack.clip == clip, 20.0)
		_check("có ra đòn %s" % clip, c.brain.current == &"attack")
		_dummy.hits.clear()
		await _seconds(c.brain._state._attack.hit_time * 0.55)
		_dummy.velocity = c.motor.forward().cross(Vector3.UP) * 6.5
		await _seconds(0.4)
		_dummy.velocity = Vector3.ZERO
		await _seconds(0.3)
		_check("né ngang thì %s trượt" % clip, _dummy.hits.is_empty())
		await _clean()


func _test_parry() -> void:
	await _stage(Vector3(0, 2, -1.6))
	var c := _spawn(&"draugr", Vector3(0, 2, 0), 0.0)
	_dummy.answer = HitInfo.Outcome.PARRIED
	await _until(func() -> bool: return c.is_staggered(), 4.0)
	_check("bị đỡ chuẩn thì choáng ngay", c.is_staggered() and c.brain.current == &"stagger")
	var hits: int = _dummy.hits.size()
	await _seconds(c.def.stagger_time - 0.1)
	_check("choáng đủ lâu và không đánh trả", c.is_staggered() and _dummy.hits.size() == hits)
	await _seconds(0.3)
	_check("rồi hồi lại (%s)" % c.brain.current, not c.is_staggered() and c.brain.current != &"stagger")
	c.on_parried(_dummy)
	c.on_parried(_dummy)
	_check("gọi hai lần vẫn là một lần choáng", is_equal_approx(c.vitals.staggered, c.def.stagger_time))


func _test_no_stunlock() -> void:
	await _stage(Vector3(0, 2, -1.6))
	var c := _spawn(&"skeleton_archer", Vector3(0, 2, 0), 0.0)
	c.vitals.health = 9999.0
	var hurt := 0
	var last := &""
	for i in 60 * 6:
		if i % 15 == 0:
			c.take_hit(_blow({&"slash": 1.0}, 9.0))
			c.vitals.stagger = 0.0 # chỉ xét khựng, không xét choáng
		await physics_frame
		if c.brain.current == &"hurt" and last != &"hurt":
			hurt += 1
		last = c.brain.current
	_check("đánh dồn 6 giây chỉ khựng %d lần" % hurt, hurt >= 2 and hurt <= 4)


func _test_one_event() -> void:
	await _stage(Vector3(0, 2, -20))
	var c := _spawn(&"draugr", Vector3(0, 2, 0), 0.0)
	var seen: Array = []
	var deaths: Array = []
	var note := func(_at: Vector3, outcome: int, amount: float, target: Node3D) -> void: seen.append([outcome, amount, target])
	_events.combat_hit.connect(note)
	c.died.connect(func(who: Node3D) -> void: deaths.append(who))
	var outcome: int = c.take_hit(_blow({&"slash": 10.0}))
	_check("trúng phát đúng một sự kiện", outcome == HitInfo.Outcome.HURT and seen.size() == 1 and seen[0][2] == c)
	var friend := HitInfo.create(null, Combat.UNDEAD, {&"slash": 10.0})
	_check("đồng đội đánh thì bỏ qua", c.take_hit(friend) == HitInfo.Outcome.IGNORED and seen.size() == 1)
	outcome = c.take_hit(_blow({&"fire": 500.0}))
	_check("chết: một sự kiện, một tín hiệu died", outcome == HitInfo.Outcome.KILLED and seen.size() == 2 and deaths == [c])
	_check("chết rồi không nhận đòn nữa", c.take_hit(_blow({&"fire": 5.0})) == HitInfo.Outcome.IGNORED and seen.size() == 2)
	_events.combat_hit.disconnect(note)


func _test_status() -> void:
	await _stage(Vector3(0, 2, -22))
	var c := _spawn(&"draugr", Vector3(0, 2, 0), 0.0)
	c.senses.set_target(_dummy)
	c.brain.go(&"chase")
	await _seconds(1.2)
	var full: float = c.motor.ground_speed()
	_affect(c, {&"move_speed": 0.5}, {})
	await _seconds(0.6)
	_check("làm chậm (%.1f -> %.1f m/s)" % [full, c.motor.ground_speed()], absf(c.motor.ground_speed() - full * 0.5) < 0.3)
	_check("có ánh màu", c.view._tint.albedo_color.a > 0.1)
	_affect(c, {&"move_speed": 0.0}, {})
	await _seconds(0.5)
	_check("đóng băng thì đứng im, hoạt ảnh dừng", c.motor.ground_speed() < 0.05 and c.view._anim.speed_scale == 0.0)
	c.vitals.status = StatusEffects.new()
	c.vitals.health = 4.0
	_affect(c, {}, {&"fire": 10.0})
	await _seconds(0.6)
	_check("cháy thì chết được", not c.is_alive() and c.brain.current == &"dead")


func _test_archer() -> void:
	await _stage(Vector3(0, 2, -14))
	var c := _spawn(&"skeleton_archer", Vector3(0, 2, 0), 0.0)
	await _until(func() -> bool: return _dummy.hits.size() >= 3, 14.0)
	_check("bắn trúng bia đứng yên %d lần" % _dummy.hits.size(), _dummy.hits.size() >= 3)
	_check("là tên bay, đỡ được", _dummy.hits.size() > 0 and _dummy.hits[0].is_projectile and _dummy.hits[0].can_parry)
	_check("giữ khoảng cách (%.1f m)" % _gap(c), _gap(c) > c.def.keep_distance)
	_dummy.global_position = c.global_position + Vector3(0, 0, -3)
	var widest := 0.0
	for i in 60 * 4:
		await physics_frame
		widest = maxf(widest, _gap(c))
	_check("bị áp sát thì lùi ra (%.1f m)" % widest, widest > c.def.keep_distance)


func _test_archer_repositions() -> void:
	await _stage(Vector3(0, 2, -12))
	var c := _spawn(&"skeleton_archer", Vector3(0, 2, 0), 0.0)
	await _until(func() -> bool: return c.senses.has_target(), 1.0)
	_world.add_wall(Vector3(0, 2, -6), Vector3(5, 4, 0.5))
	await _until(func() -> bool: return not _dummy.hits.is_empty(), 14.0)
	_check("bị che thì đổi chỗ rồi bắn trúng", not _dummy.hits.is_empty() and absf(c.global_position.x) > 0.5)


func _test_arrow_wall() -> void:
	await _stage(Vector3(0, 2, -10))
	var c := _spawn(&"skeleton_archer", Vector3(0, 2, 0), 0.0)
	c.set_meta(&"held", true)
	_world.add_wall(Vector3(0, 2, -6), Vector3(6, 4, 0.1))
	await _seconds(0.05)
	var arrow: Node3D = _manager.arrows.shoot(c, Vector3(0, 3.6, -0.6), _dummy)
	await _seconds(0.7)
	_check("tường mỏng chặn mũi tên", _dummy.hits.is_empty() and arrow.phase == arrow.Phase.STUCK)
	_check("cắm ngay trên tường (z %.2f)" % arrow.global_position.z, absf(arrow.global_position.z + 5.95) < 0.25)


func _test_arrow_answers() -> void:
	await _stage(Vector3(0, 2, -10))
	var c := _spawn(&"skeleton_archer", Vector3(0, 2, 6), PI)
	for case: Array in [[HitInfo.Outcome.BLOCKED, 2], [HitInfo.Outcome.PARRIED, 2], [HitInfo.Outcome.IGNORED, 1], [HitInfo.Outcome.HURT, 0]]:
		_dummy.hits.clear()
		_dummy.answer = case[0]
		var arrow: Node3D = _manager.arrows.shoot(c, Vector3(0, 3.6, -1), _dummy)
		for i in 60:
			await physics_frame
			if not _dummy.hits.is_empty():
				break
		_check("%s: báo một lần, trạng thái tên %d" % [HitInfo.Outcome.keys()[case[0]], arrow.phase],
			_dummy.hits.size() == 1 and arrow.phase == case[1])
		await _seconds(0.1)
		arrow.retire()


func _test_leash() -> void:
	await _stage(Vector3(0, 2, -6))
	var c := _spawn(&"draugr", Vector3(0, 2, 0), 0.0)
	c.vitals.health = 40.0
	await _until(func() -> bool: return c.senses.has_target(), 1.0)
	# Bia chạy trước mặt, nhanh vừa đủ để dụ.
	_dummy.velocity = Vector3(0, 0, -3.5)
	await _until(func() -> bool: return c.brain.current == &"home", 25.0)
	var far: float = c.global_position.distance_to(c.home)
	_check("đuổi quá dây thì bỏ (%.0f m)" % far, c.brain.current == &"home" and absf(far - c.def.leash_range) < 3.0)
	_dummy.velocity = Vector3.ZERO
	_dummy.global_position = Vector3(0, 2, -200)
	_manager.set_focus(c) # xa tâm thì ngủ, không tự về
	await _until(func() -> bool: return c.brain.current == &"patrol", 45.0)
	_check("về nhà và hồi đầy máu", c.brain.current == &"patrol" and c.vitals.health_ratio() == 1.0
		and c.global_position.distance_to(c.home) < 2.0)


func _test_sanctuary() -> void:
	await _stage(Vector3(0, 2, -6))
	var hearth := _hearth(Vector3(0, 2, -8), true)
	var c := _spawn(&"draugr", Vector3(0, 2, 0), 0.0)
	await _seconds(1.0)
	_check("vong linh bỏ qua người ngồi cạnh bếp cháy", not c.senses.has_target())
	c.take_hit(HitInfo.create(_dummy, Combat.PLAYERS, {&"slash": 1.0}))
	await _seconds(0.5)
	_check("bị đánh thì vẫn xông vào", c.senses.has_target())
	await _until(func() -> bool: return not c.senses.has_target(), 14.0)
	_check("nguôi giận thì bỏ đi", not c.senses.has_target())
	hearth.free()


func _test_give_up_slot() -> void:
	await _stage(Vector3(0, 2, -3))
	var pair := [_spawn(&"draugr", Vector3(-1, 2, 0), 0.0), _spawn(&"draugr", Vector3(1, 2, 0), 0.0)]
	for c: Node3D in pair:
		c.senses.set_target(_dummy)
		c.brain.go(&"chase")
		c.cooldown = 5.0
	await _seconds(0.5)
	_check("hai con giữ hai lượt", _manager.slots.count(_dummy) == 2)
	_dummy.global_position = Vector3(0, 2, -60)
	await _until(func() -> bool: return pair.all(func(c: Node3D) -> bool: return not c.senses.has_target()), 25.0)
	_check("mất dấu thì trả lượt", _manager.slots.count(_dummy) == 0)


func _test_left_behind() -> void:
	await _stage(Vector3(0, 2, 0))
	var night: RefCounted = _manager.night
	_state.time_of_day = 0.5
	for i in 200:
		night.update(_dummy, _state, 1.0)
	var corpse := _spawn(&"draugr", Vector3(5, 2, 5), 0.0)
	corpse.take_hit(_blow({&"fire": 900.0}))
	_check("đang có quái đêm và một xác", _manager.active().size() == night.cap(1) + 1)
	_dummy.global_position = Vector3(0, 2, -200)
	await _ticks(3)
	_check("đi xa thì quái đêm và xác được thu lại", _manager.active().is_empty() and night.risen.is_empty())


func _test_knockback() -> void:
	await _stage(Vector3(0, 2, -5))
	var c := _spawn(&"draugr", Vector3(0, 2, 0), 0.0)
	c.senses.set_target(_dummy)
	c.brain.go(&"chase")
	await _seconds(0.4)
	var from := c.global_position.z
	var hit := _blow({&"fire": 1.0})
	hit.knockback = 5.0
	c.take_hit(hit)
	await _seconds(0.1)
	_check("đang lao tới mà trúng đòn thì bị đẩy lùi (%.2f m)" % (c.global_position.z - from), c.global_position.z > from + 0.05)


func _test_slots() -> void:
	await _stage(Vector3(0, 2, 0))
	var pack: Array = []
	for i in 5:
		pack.append(_spawn(&"draugr", Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 5.0) * 6.0 + Vector3(0, 2, 0), i * TAU / 5.0 + PI))
	var most := 0
	var close := INF
	for i in 60 * 10:
		await physics_frame
		most = maxi(most, pack.filter(func(c: Node3D) -> bool: return c.brain.current == &"attack").size())
		for a in pack.size():
			for b in a:
				close = minf(close, pack[a].global_position.distance_to(pack[b].global_position))
	var strikers := {}
	for hit in _dummy.hits:
		strikers[hit.source] = true
	_check("tối đa hai kẻ đánh cùng lúc (%d)" % most, most <= 2 and most > 0)
	_check("lượt được chia (%d kẻ đã đánh, %d cú trong 10 s)" % [strikers.size(), _dummy.hits.size()], strikers.size() >= 3)
	_check("không chồng lên nhau (gần nhất %.2f m)" % close, close > 0.5)


func _test_detour() -> void:
	await _stage(Vector3(0, 2, -12))
	_world.add_wall(Vector3(0.6, 2, -6), Vector3(7, 4, 0.6))
	await _seconds(0.05)
	var c := _spawn(&"draugr", Vector3(0, 2, 0), 0.0)
	c.senses.set_target(_dummy)
	c.brain.go(&"chase")
	await _until(func() -> bool: return not _dummy.hits.is_empty(), 14.0)
	_check("đi vòng qua tường rồi đánh tới", not _dummy.hits.is_empty())


func _test_water() -> void:
	await _stage(Vector3(100, 2, 0))
	var c := _spawn(&"draugr", Vector3(78, 2, 0), -PI / 2.0)
	_manager.set_focus(c)
	c.motor.go_to(Vector3(100, 0, 0), 3.6)
	var lowest := INF
	for i in 60 * 6:
		c.senses.set_target(_dummy)
		if c.brain.current != &"chase":
			c.brain.go(&"chase")
		await physics_frame
		lowest = minf(lowest, c.global_position.y)
	_check("không lội ra nước sâu (thấp nhất y=%.2f)" % lowest, lowest > -0.85 and lowest < 1.8)


## Đi từ vùng có va chạm ra vùng chỉ có hàm độ cao: không rơi, không nảy.
func _test_ground_handover() -> void:
	await _stage(Vector3(70, 3, 5), true)
	var c := _spawn(&"draugr", Vector3(20, 3, 5), -PI / 2.0)
	c.home = Vector3(50, 3, 5)
	c.senses.set_target(_dummy)
	var worst_gap := 0.0
	var worst_step := 0.0
	var last: float = c.global_position.y
	for i in 60 * 10:
		c.senses.set_target(_dummy)
		if c.brain.current == &"patrol":
			c.brain.go(&"chase")
		await physics_frame
		var at: Vector3 = c.global_position
		worst_gap = maxf(worst_gap, absf(at.y - _world.height_at(at.x, at.z)))
		if i > 5:
			worst_step = maxf(worst_step, absf(at.y - last))
		last = at.y
	_check("đã ra khỏi vùng va chạm (x %.0f)" % c.global_position.x, c.global_position.x > 40.0)
	_check("luôn sát đất (lệch nhất %.3f m, bước y lớn nhất %.3f m)" % [worst_gap, worst_step], worst_gap < 0.12 and worst_step < 0.07)


## Bàn chân đang chạm đất phải gần như đứng yên so với thế giới.
func _test_feet() -> void:
	for id: StringName in [&"draugr", &"skeleton_archer", &"ice_wolf"]:
		await _stage(Vector3(0, 2, 28))
		var c: Node3D = _manager.spawn(id, Vector3(0, 2, 22), _dummy if id == &"ice_wolf" else null, 90.0)
		c.view._anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
		for gait: String in ["walk", "run"]:
			var speed: float = c.def.walk_speed if gait == "walk" else c.def.run_speed
			c.global_position = Vector3(0, 2, 22)
			var skeleton: Skeleton3D = c.view._skeleton
			var last := {}
			var slips: Array[float] = []
			for i in 230:
				if c.brain.current != &"patrol":
					c.brain.go(&"patrol")
				c.brain._state._rest = 9.0
				c.motor.go_to(Vector3(0, 2, -200), speed)
				c.global_position.z = 22.0 if c.global_position.z < -20.0 else c.global_position.z
				await physics_frame
				for b in skeleton.get_bone_count():
					if i < 60 or not skeleton.get_bone_name(b).contains("foot"):
						continue
					var point: Vector3 = skeleton.get_bone_global_pose(b).origin
					var ground: float = skeleton.get_bone_global_rest(b).origin.y + 0.02
					if last.has(b) and point.y < ground and last[b].y < ground:
						slips.append(absf((point.z - last[b].z) * 60.0 - c.motor.ground_speed()))
					last[b] = point
			slips.sort()
			var slip: float = slips[slips.size() / 2] if not slips.is_empty() else INF
			_check("%s %s %.1f m/s: chân trượt %.2f m/s, tốc độ phát %.2f" % [id, gait, c.motor.ground_speed(), slip, c.view._anim.speed_scale], slip < 0.16 * speed)
		await _clean()


func _test_wolf() -> void:
	await _stage(Vector3(0, 2, 0))
	var wolf: Node3D = _manager.spawn(&"ice_wolf", Vector3(1.5, 2, 1), _dummy, 60.0)
	_check("sói theo phe người triệu hồi và không chắn đường", wolf.faction == _dummy.faction and wolf.collision_layer == 0)
	_check("tới thì hú", wolf.view._anim.assigned_animation == &"howl")
	await _seconds(2.0)
	_dummy.velocity = Vector3(0, 0, -6)
	await _seconds(3.0)
	_dummy.velocity = Vector3.ZERO
	await _seconds(1.5)
	_check("đi theo chủ (%.1f m)" % _gap(wolf), _gap(wolf) < 4.0)
	_dummy.global_position += Vector3(0, 0, 45)
	await _seconds(0.6)
	_check("tụt lại xa thì hiện về cạnh chủ (%.1f m)" % _gap(wolf), _gap(wolf) < 5.0)
	var foe := _spawn(&"draugr", _dummy.global_position + Vector3(0, 0, -9), PI)
	await _until(func() -> bool: return not foe.is_alive() or foe.vitals.health_ratio() < 0.7, 8.0)
	_check("lao vào cắn kẻ địch của chủ (máu địch %.0f%%)" % (foe.vitals.health_ratio() * 100), foe.vitals.health_ratio() < 0.7)


func _test_wolf_life() -> void:
	await _stage(Vector3(0, 2, 0))
	var ended: Array = []
	var wolf: Node3D = _manager.spawn(&"ice_wolf", Vector3(1.5, 2, 1), _dummy, 2.0)
	wolf.died.connect(func(who: Node3D) -> void: ended.append(who))
	await _seconds(2.6)
	_check("hết hạn thì tan dần", ended == [wolf] and wolf.view._fade < 0.8 and wolf.is_active())
	await _seconds(1.0)
	_check("rồi về pool", not wolf.is_active() and not wolf.visible)


func _test_camps() -> void:
	var generator := IslandGenerator.new(1337)
	var a := _plan(generator, 1337)
	var b := _plan(IslandGenerator.new(1337), 1337)
	var c := _plan(IslandGenerator.new(99), 99)
	_check("cùng seed cùng trại, khác seed khác trại", str(a) == str(b) and str(a) != str(c))
	var spawn := generator.spawn_point()
	var nearest := INF
	var sizes := {}
	var kinds := {}
	for plan: Array in [a, c]:
		for camp: Dictionary in plan:
			kinds[camp.kind] = kinds.get(camp.kind, 0) + 1
			sizes[camp.members.size()] = true
			for m: Dictionary in camp.members:
				if plan == a:
					nearest = minf(nearest, m.at.distance_to(spawn))
	_check("%d trại, cỡ nhóm %s, loại %s" % [a.size(), sizes.keys(), kinds], a.size() >= 10 and sizes.keys().min() >= 1 and sizes.keys().max() <= 4 and kinds.size() == 2)
	_check("con gần điểm xuất phát nhất cách %.0f m" % nearest, nearest > 45.0)


func _test_camp_respawn() -> void:
	await _stage(Vector3(0, 2, -400))
	var member := {"id": &"draugr", "at": Vector3(0, 2, 0)}
	var plan: Array[Dictionary] = [{"id": 0, "kind": "grave", "at": Vector3(0, 2, 0), "members": [member]}]
	_manager.camps.camps = plan
	await _seconds(0.7)
	_check("ở xa thì chưa có ai", _manager.active().is_empty())
	_dummy.global_position = Vector3(0, 2, -90)
	await _seconds(0.7)
	_check("tới gần thì có", _manager.active().size() == 1)
	_manager.active()[0].take_hit(_blow({&"fire": 900.0}))
	_dummy.global_position = Vector3(0, 2, -400)
	_manager.set_focus(_manager.active()[0])
	await _seconds(7.5)
	_manager.set_focus(_dummy)
	_dummy.global_position = Vector3(0, 2, -90)
	_state.day += 1
	await _seconds(0.7)
	_check("hôm sau vẫn trống", _manager.active().is_empty())
	_state.day += 1
	await _seconds(0.7)
	_check("hai ngày sau có lại", _manager.active().size() == 1 and _manager.active()[0].vitals.health_ratio() == 1.0)


func _test_night() -> void:
	await _stage(Vector3(0, 2, 0))
	var night: RefCounted = _manager.night
	_state.time_of_day = 12.0
	for i in 200:
		night.update(_dummy, _state, 1.0)
	_check("ban ngày không có", _manager.active().is_empty())
	_state.time_of_day = 0.5
	var hearth: Node3D = _hearth(Vector3(8, 2, 0), true)
	for i in 400:
		night.update(_dummy, _state, 1.0)
	_check("ngồi cạnh bếp cháy thì yên", _manager.active().is_empty())
	hearth.position = Vector3(20, 2, 0)
	await _ticks(2)
	for i in 600:
		night.update(_dummy, _state, 1.0)
	var bad: int = _manager.active().filter(func(c: Node3D) -> bool:
		return c.global_position.distance_to(hearth.global_position) < 16.0 or _gap(c) < 14.0).size()
	_check("đêm có đúng trần %d con, không con nào trong ánh bếp hay sát người" % night.cap(1),
		_manager.active().size() == night.cap(1) and bad == 0)
	_check("trồi lên từ đất", _manager.active()[0].view._anim.assigned_animation == &"rise")
	await _seconds(0.2)
	for c: Node3D in _manager.active():
		c.senses.forget()
	_state.time_of_day = 12.0
	night.update(_dummy, _state, 1.0)
	_check("trời sáng thì chìm xuống", _manager.active().all(func(c: Node3D) -> bool: return not c.is_alive()))


func _test_pool() -> void:
	await _stage(Vector3(0, 2, -18))
	var c := _spawn(&"draugr", Vector3(0, 2, 0), 0.0)
	c.died.connect(func(_who: Node3D) -> void: pass)
	_affect(c, {&"move_speed": 0.5}, {})
	c.take_hit(_blow({&"slash": 5.0}, 30.0))
	c.take_hit(_blow({&"fire": 900.0}))
	await _seconds(8.0)
	_check("chết xong về pool", _manager.active().is_empty() and not c.visible and not c.is_in_group(Combat.GROUP))
	var again := _spawn(&"draugr", Vector3(5, 2, 5), 1.0)
	_check("dùng lại đúng instance", again == c)
	_check("không còn dấu vết", again.is_alive() and again.vitals.health_ratio() == 1.0 and again.vitals.stagger == 0.0
		and again.vitals.status.defs().is_empty() and not again.senses.has_target() and again.died.get_connections().is_empty()
		and again.view.position.y > -0.05 and again.view.basis.is_equal_approx(Basis.IDENTITY)
		and again.view._tint.albedo_color.a == 0.0 and not again.view.bar.visible and again.collision_layer == 4)


func _test_cost() -> void:
	await _stage(Vector3(0, 2, 0), true)
	_world.add_wall(Vector3(4, 2, 4), Vector3(4, 4, 0.6))
	_dummy.velocity = Vector3(1.5, 0, 0)
	for i in 12:
		_spawn(&"draugr" if i % 3 else &"skeleton_archer", Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 12.0) * 14.0 + Vector3(0, 3, 0), i * TAU / 12.0 + PI)
	await _seconds(0.5)
	var costs: Array[int] = []
	for i in 60 * 8:
		if i % 120 == 0:
			_dummy.velocity = -_dummy.velocity
		await physics_frame
		costs.append(_manager.tick_usec)
	costs.sort()
	var mean: float = costs.reduce(func(a: int, b: int) -> int: return a + b, 0) / float(costs.size())
	print("  12 con đang đánh: trung bình %.2f ms, giữa %.2f ms, p99 %.2f ms" % [mean / 1000.0, costs[costs.size() / 2] / 1000.0, costs[int(costs.size() * 0.99)] / 1000.0])
	# Ngưỡng rộng hơn mục tiêu 1,5 ms vì test.sh chạy nhiều tiến trình cùng lúc.
	_check("trong ngân sách", mean < 3000.0)


# --- Dụng cụ ---

func _stage(at: Vector3, hills := false) -> void:
	_world = load("res://src/creatures/dev/stub_world.gd").new(hills)
	root.add_child(_world)
	_state = WorldState.new()
	_state.time_of_day = 12.0
	_dummy = load("res://src/creatures/dev/dummy_fighter.gd").new()
	root.add_child(_dummy)
	_dummy.global_position = at
	_manager = load("res://src/creatures/creatures.gd").new()
	root.add_child(_manager)
	_manager.setup(_world, _state)
	_manager.set_focus(_dummy)
	await _ticks(2)


func _clean() -> void:
	if is_instance_valid(_manager):
		for node: Node in [_manager, _dummy, _world]:
			node.queue_free()
	for hearth in get_nodes_in_group(&"hearth"):
		hearth.queue_free()
	await process_frame
	await process_frame


func _spawn(id: StringName, at: Vector3, yaw: float) -> Node3D:
	var c: Node3D = _manager.spawn_quiet(id, at)
	c.rotation.y = yaw
	return c


## Giữ nguyên hướng đứng để đo giác quan mà không bị lang thang làm nhiễu.
func _hold(c: Node3D, yaw: float, seconds: float) -> void:
	for i in int(seconds * 60):
		if c.brain.current == &"patrol":
			c.motor.halt()
			c.brain._state._rest = 5.0
			c.rotation.y = yaw
		await physics_frame


func _gap(c: Node3D) -> float:
	return c.global_position.distance_to(_dummy.global_position)


func _blow(damage: Dictionary, stagger := 0.0) -> HitInfo:
	return HitInfo.create(_dummy, Combat.PLAYERS, damage, stagger)


func _affect(c: Node3D, modifiers: Dictionary, burn: Dictionary) -> void:
	var effect := EffectDef.new()
	effect.id = StringName("test_%d" % randi())
	effect.harmful = true
	effect.duration = 5.0
	effect.modifiers.assign(modifiers)
	effect.damage_per_second.assign(burn)
	c.vitals.status.apply(effect)


func _plan(generator: IslandGenerator, world_seed: int) -> Array:
	var shim := Node.new()
	var script := GDScript.new()
	script.source_code = "extends Node\nvar g: IslandGenerator\nfunc height_at(x: float, z: float) -> float:\n\treturn g.surface_height(x, z)\n"
	script.reload()
	shim.set_script(script)
	shim.g = generator
	var ground: RefCounted = load("res://src/creatures/ground_map.gd").new(shim)
	var start := Time.get_ticks_msec()
	var plan: Array = load("res://src/creatures/camp_planner.gd").plan(world_seed, generator.spawn_point(), ground, generator)
	print("  chọn trại mất %d ms" % (Time.get_ticks_msec() - start))
	shim.free()
	return plan


func _hearth(at: Vector3, lit: bool) -> Node3D:
	var hearth := Node3D.new()
	var script := GDScript.new()
	script.source_code = "extends Node3D\nvar lit := true\nfunc is_lit() -> bool:\n\treturn lit\n"
	script.reload()
	hearth.set_script(script)
	hearth.lit = lit
	hearth.add_to_group(&"hearth")
	root.add_child(hearth)
	hearth.global_position = at
	return hearth


func _until(done: Callable, limit: float) -> void:
	for i in int(limit * 60):
		if done.call():
			return
		await physics_frame


func _seconds(seconds: float) -> void:
	await _ticks(int(round(seconds * 60)))


func _ticks(count: int) -> void:
	for i in count:
		await physics_frame


func _check(what: String, ok: bool) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		_failed += 1
