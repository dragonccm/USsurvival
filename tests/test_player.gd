extends SceneTree
## Test điều khiển nhân vật bằng Intent giả trên sân tập thật (Jolt).
## tools/dev/gd.sh --fixed-fps 60 -s res://tests/test_player.gd   (--fixed-fps để chạy nhanh hơn thời gian thực)

const FORWARD := Vector2(0, -1)

var _failures := 0
var _course: Node3D
var _player: CharacterBody3D
var _def: CharacterDef
var _intent: Dictionary = {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	# Nạp lúc chạy: các script này dùng autoload, mà autoload chưa có khi file test được biên dịch.
	_course = load("res://src/player/dev/dev_course.gd").new()
	root.add_child(_course)
	_def = load("res://data/characters/einherjar.tres")

	for test: Callable in [
		_test_speeds, _test_feet, _test_response, _test_alive, _test_camera_relative, _test_jump, _test_coyote_and_buffer, _test_stamina,
		_test_exhaustion, _test_dodge, _test_steps, _test_slopes, _test_swim, _test_recovery, _test_buried, _test_remote,
		_test_camera, _test_interaction,
		_test_input_buffer, _test_pause_menu, _test_state_round_trip,
		_test_combo_timing, _test_combo_buffer, _test_combo_grace, _test_swing_cost, _test_swing_targets, _test_swing_turn,
		_test_dodge_cancel, _test_hit_stop, _test_crit,
		_test_parry_window, _test_parry_mashing, _test_block, _test_block_power, _test_guard_break, _test_block_behind,
		_test_block_refused, _test_iframes, _test_ward_first, _test_hurt_and_stagger, _test_on_parried, _test_status_harm,
		_test_death_and_respawn, _test_thrown_and_wake, _test_casting, _test_aim, _test_eating, _test_remote_fights,
		_test_attack_from_guard, _test_combo_with_guard, _test_buffered_hands, _test_eat_over_guard,
		_test_remote_interact, _test_hud_layout, _test_hud_feedback,
	]:
		print("\n", test.get_method())
		await test.call()
	print("\n%s (%d lỗi)" % ["ĐẠT" if _failures == 0 else "HỎNG", _failures])
	quit(1 if _failures > 0 else 0)


func _test_speeds() -> void:
	for case: Array in [["đi bộ", {"walk": true}, _def.walk_speed], ["chạy", {}, _def.run_speed],
			["nước rút", {"sprint": true}, _def.sprint_speed]]:
		await _spawn(Vector3(-4, 0.05, 10))
		_intent = {"move": FORWARD}
		_intent.merge(case[1])
		await _seconds(0.7)
		var from := _player.global_position
		await _seconds(1.0)
		_near("tốc độ " + case[0], from.distance_to(_player.global_position), case[2], 0.08)
	_near("quay mặt về -Z", absf(angle_difference(_player.rotation.y, 0.0)), 0.0, 0.02)
	_intent = {}
	await _seconds(0.45)
	_near("dừng hẳn", _player.ground_speed(), 0.0, 0.01)


## Điểm đế giày đang chạm đất (gót, ức bàn chân hoặc mũi) phải gần như đứng yên so với thế giới, ở mọi hướng đi.
func _test_feet() -> void:
	const DIAGONAL := 0.70710678
	for gait: Array in [["đi bộ", FORWARD, {"walk": true}], ["chạy", FORWARD, {}], ["nước rút", FORWARD, {"sprint": true}],
			["thủ, đi tới", FORWARD, {"block": true}], ["thủ, lùi", Vector2(0, 1), {"block": true}],
			["thủ, sang phải", Vector2(1, 0), {"block": true}], ["thủ, sang trái", Vector2(-1, 0), {"block": true}],
			["thủ, chéo trước", Vector2(DIAGONAL, -DIAGONAL), {"block": true}], ["thủ, chéo sau", Vector2(-DIAGONAL, DIAGONAL), {"block": true}]]:
		await _spawn(Vector3(-4, 0.05, 40))
		_intent = {"move": gait[1]}
		_intent.merge(gait[2])
		await _seconds(1.5)
		var skeleton: Skeleton3D = _player.find_children("*", "Skeleton3D", true, false)[0]
		var slips: Array[float] = []
		var deepest := INF
		for bone: String in ["foot_l", "foot_r"]:
			var foot := skeleton.find_bone(bone)
			var last: Array = []
			for i in 60:
				await process_frame
				var points: Array[Vector3] = GaitMeter.sole_points(skeleton, foot)
				var frame := _player.get_global_transform_interpolated()
				for k in points.size():
					points[k] = frame * points[k]
					deepest = minf(deepest, points[k].y)
					if last and maxf(points[k].y, last[k].y) < 0.015:
						slips.append(Vector2(points[k].x - last[k].x, points[k].z - last[k].z).length() * 60.0)
				last = points
		slips.sort()
		_check("%s: đế chạm đất trượt %.2f m/s, %d mẫu" % [gait[0], slips[slips.size() / 2], slips.size()],
			slips.size() > 10 and slips[slips.size() / 2] < 0.1 * _player.ground_speed())
		_check("%s: chân không lún (%.3f m)" % [gait[0], deepest], deepest > -0.03)


## Bấm phím là thấy động ngay, và dừng có đà nhưng không trôi.
func _test_response() -> void:
	await _spawn(Vector3(0, 0.05, 10))
	await _ticks(20)
	var tree: AnimationTree = _player.find_children("*", "AnimationTree", true, false)[0]
	_player.rotation.y = PI / 2
	await _ticks(20)
	var from := _player.global_position
	_intent = {"move": FORWARD}
	await _ticks(3) # physics_frame phát trước khi tick chạy, nên đây là hai tick có phím
	_check("sau 2 tick đã đi (%.1f m/s) và đã xoay (%.0f độ)" % [_player.ground_speed(), rad_to_deg(PI / 2 - _player.rotation.y)],
		_player.ground_speed() > 0.7 and PI / 2 - _player.rotation.y > deg_to_rad(5.0) and _player.global_position != from)
	_check("và chân đã rời thế đứng", tree["parameters/ground/blend_amount"] > 0.1)
	await _seconds(1.0)
	_check("xoay xong không lố", absf(angle_difference(_player.rotation.y, 0.0)) < 0.01)
	from = _player.global_position
	_intent = {}
	await _seconds(0.5)
	var slide := from.distance_to(_player.global_position)
	_check("đà dừng %.2f m trong 0,3–0,8" % slide, slide > 0.3 and slide < 0.8 and _player.ground_speed() == 0.0)


## Đầu nhìn theo tâm ngắm trong giới hạn, đứng xoay thì bước chân, đứng lâu thì cựa mình.
func _test_alive() -> void:
	await _spawn(Vector3(0, 0.05, 10))
	var feel: MotionFeel = _player.motion
	var pose: AvatarPose = _player.avatar.pose
	var tree: AnimationTree = _player.find_children("*", "AnimationTree", true, false)[0]
	_intent = {"look_yaw": 1.8}
	await _seconds(1.0)
	_near("đầu quay tối đa", rad_to_deg(pose._look.x), feel.look_yaw_max, 1.0)
	_near("thân không quay theo khi đứng", _player.rotation.y, 0.0, 0.001)
	_intent = {"look_yaw": 3.0}
	await _seconds(1.0)
	_near("tâm ngắm sau lưng thì nhìn thẳng", pose._look.x, 0.0, 0.03)
	_intent = {"block": true}
	for i in 30:
		_intent["look_yaw"] = i * 0.05
		await physics_frame
	_check("xoay tại chỗ thì bước chân", absf(tree["parameters/pivot/blend_amount"]) > 0.6)
	_intent = {}
	await _seconds(feel.fidget_after + 1.0)
	_check("đứng lâu có động tác nghỉ", tree["parameters/fidget/active"])
	_intent = {"move": FORWARD}
	await _seconds(0.6)
	_check("đi thì thôi", not tree["parameters/fidget/active"])


func _test_camera_relative() -> void:
	await _spawn(Vector3(0, 0.05, 10))
	_intent = {"move": FORWARD, "look_yaw": PI / 2} # nhìn về -X
	await _seconds(1.0)
	_check("đi theo hướng camera", _player.global_position.x < -3.0 and absf(_player.global_position.z - 10.0) < 0.05)
	_near("thân quay theo", angle_difference(_player.rotation.y, PI / 2), 0.0, 0.02)


func _test_jump() -> void:
	await _spawn(Vector3(0, 0.05, 10))
	var full: float = await _jump_height(true)
	var expected := _def.jump_velocity ** 2 / (2.0 * 9.8 * _def.gravity_scale)
	_near("nhảy cao hết cỡ (lý thuyết %.2f)" % expected, full, expected, 0.1)
	await _seconds(0.5)
	var short: float = await _jump_height(false)
	_check("nhả sớm thì nhảy thấp (%.2f m)" % short, short < full * 0.7 and short > 0.25)
	_check("đáp xuống đất", _player.is_on_floor() and _player.mode == _player.Mode.GROUND)


func _test_coyote_and_buffer() -> void:
	# Chạy khỏi gờ 0.6 m rồi mới bấm nhảy.
	await _spawn(_course.LEDGE_AT + Vector3(0, 0.65, -1.5))
	await _ticks(10)
	_intent = {"move": Vector2(0, 1)}
	while _player.is_on_floor():
		await physics_frame
	await _ticks(3)
	_intent["jump"] = true
	await _ticks(2)
	_check("coyote: vẫn nhảy được sau khi hụt chân", _player.velocity.y > 3.0)

	await _spawn(Vector3(0, 0.75, 10))
	while _player.global_position.y > 0.22:
		await physics_frame
	_intent = {"jump": true}
	await physics_frame
	_intent = {}
	await _ticks(8)
	_check("buffer: bấm trước khi chạm đất vẫn nhảy", _player.velocity.y > 0.0 and _player.global_position.y > 0.15)


func _test_stamina() -> void:
	await _spawn(Vector3(-4, 0.05, 20))
	_intent = {"move": FORWARD, "sprint": true}
	await _seconds(2.0)
	_near("nước rút 2 giây tốn", _def.max_stamina - _player.state.stamina, _def.sprint_cost * 2.0, 0.5)
	_intent = {}
	await _ticks(2)
	var low: float = _player.state.stamina
	await _seconds(_def.stamina_regen_delay - 0.1)
	_near("chưa hồi trong lúc chờ", _player.state.stamina, low, 0.001)
	await _seconds(0.6)
	_near("hồi sau khi chờ 0,5 giây", _player.state.stamina - low, _def.stamina_regen * 0.5, 1.0)


func _test_exhaustion() -> void:
	await _spawn(Vector3(-4, 0.05, 30))
	_player.state.stamina = 3.0
	_intent = {"move": FORWARD, "sprint": true}
	await _seconds(0.8)
	_check("cạn thì kiệt sức", _player.state.exhausted)
	_near("kiệt sức chỉ chạy thường", _player.ground_speed(), _def.run_speed, 0.1)
	await _seconds(1.5)
	_check("vẫn bị chặn khi mới hồi chút ít", _player.state.exhausted and _player.state.stamina > 1.0)
	await _seconds(1.2)
	_near("hồi đủ thì nước rút lại được", _player.ground_speed(), _def.sprint_speed, 0.1)


func _test_dodge() -> void:
	await _spawn(Vector3(0, 0.05, 10))
	var from := _player.global_position
	_intent = {"dodge": true, "move": Vector2(1, 0)}
	await physics_frame
	_intent = {}
	var safe_ticks := 0
	var ticks := 0
	var first := -1
	while ticks < 90:
		await physics_frame
		if _player.mode != _player.Mode.DODGE:
			break
		if _player.is_invulnerable():
			safe_ticks += 1
			first = ticks if first < 0 else first
		ticks += 1
	var distance := from.distance_to(_player.global_position)
	_check("quãng né %.2f m trong khoảng 3,8–5,6" % distance, distance > 3.8 and distance < 5.6)
	_check("né sang phải", _player.global_position.x > 3.5)
	_near("thời gian né", ticks / 60.0, _def.dodge_time, 0.04)
	_near("cửa sổ bất tử", safe_ticks / 60.0, _def.iframe_end - _def.iframe_start, 0.04)
	_check("bất tử không bắt đầu ngay lập tức", first >= 1)
	_near("tốn thể lực", _def.max_stamina - _player.state.stamina, _def.dodge_cost, 0.5)

	await _seconds(0.4)
	_player.state.stamina = _def.dodge_cost - 1.0
	_player.state.regen_wait = 5.0
	_intent = {"dodge": true}
	await _ticks(3)
	_check("thiếu thể lực thì không né", _player.mode == _player.Mode.GROUND)
	_near("và không bị trừ", _player.state.stamina, _def.dodge_cost - 1.0, 0.001)


func _test_steps() -> void:
	await _spawn(_course.STEPS_AT + Vector3(0, 0.05, 2))
	_intent = {"move": FORWARD}
	var slowest := INF
	var from_z := 0.0
	for i in 80:
		if i % 10 == 0:
			if i > 20:
				slowest = minf(slowest, (from_z - _player.global_position.z) * 6.0)
			from_z = _player.global_position.z
		await physics_frame
	_near("lên hết cầu thang", _player.global_position.y, 1.8, 0.05)
	_check("không khựng trên bậc (chậm nhất %.1f m/s)" % slowest, slowest > 3.0)

	await _spawn(_course.LEDGE_AT + Vector3(0, 0.05, 2))
	_intent = {"move": FORWARD}
	await _seconds(1.5)
	_check("gờ 0,6 m thì bị chặn", _player.global_position.y < 0.1)
	await _spawn(_course.WALL_AT + Vector3(0, 0.05, 2))
	_intent = {"move": FORWARD}
	await _seconds(1.5)
	_check("tường chặn lại", _player.global_position.y < 0.1 and _player.global_position.z > _course.WALL_AT.z)


func _test_slopes() -> void:
	await _spawn(_course.GENTLE_AT + Vector3(0, 0.05, 1))
	_intent = {"move": FORWARD}
	await _seconds(1.3)
	_check("leo dốc 30 độ (cao %.2f m)" % _player.global_position.y, _player.global_position.y > 1.8)
	_intent = {}
	await _seconds(0.5)
	var rest := _player.global_position
	await _seconds(0.6)
	_near("không trôi khi đứng trên dốc", rest.distance_to(_player.global_position), 0.0, 0.01)
	await _spawn(_course.STEEP_AT + Vector3(0, 0.05, 1))
	_intent = {"move": FORWARD}
	var highest := 0.0
	for i in 180:
		await physics_frame
		highest = maxf(highest, _player.global_position.y)
	_check("không leo được dốc 55 độ (cao nhất %.2f m)" % highest, highest < 0.6)


func _test_swim() -> void:
	var center: Vector2 = _course.POOL.get_center()
	await _spawn(Vector3(center.x, 0.5, center.y - 3.0))
	await _seconds(2.0)
	_check("rơi xuống nước thì bơi", _player.mode == _player.Mode.SWIM)
	_near("nổi đúng mức", _player.global_position.y, _course.WATER_Y - _player.FLOAT_DEPTH, 0.05)
	_intent = {"move": FORWARD, "look_yaw": PI / 2}
	await _seconds(0.6)
	_near("tốc độ bơi", _player.ground_speed(), _def.swim_speed, 0.05)
	_check("bơi tốn thể lực", _player.state.stamina < _def.max_stamina - 1.0)
	_intent = {"move": Vector2(0, 1)}
	await _seconds(5.0)
	_check("lội lên bờ thoải (y = %.2f)" % _player.global_position.y,
		_player.mode == _player.Mode.GROUND and _player.global_position.y > -0.05)


func _test_recovery() -> void:
	await _spawn(Vector3(3, 0.05, 10))
	await _seconds(0.3)
	_player.global_position.y = -90.0
	await _seconds(0.6)
	_check("rơi khỏi thế giới thì được đưa về", _player.global_position.distance_to(Vector3(3, 0, 10)) < 0.3)


## Đất thấp sát mực biển: lọt xuống dưới phải được đưa lên, không được bơi trong lòng đất.
class LowLand extends Node:
	func height_at(_x: float, _z: float) -> float:
		return 0.3

	func water_height_at(_x: float, _z: float) -> float:
		return 0.0


func _test_buried() -> void:
	await _spawn(Vector3(3, 0.35, 10))
	var land := LowLand.new()
	root.add_child(land)
	_player.setup(land)
	_player.collision_mask = 0 # giả lập chunk chưa có va chạm
	_player.global_position.y = 0.2
	var lowest := 0.0
	var swam := false
	for i in 90:
		await physics_frame
		lowest = minf(lowest, _player.global_position.y)
		swam = swam or _player.mode == _player.Mode.SWIM
	_check("không bơi trong lòng đất", not swam)
	_check("lọt đất thấp thì được đưa lên (thấp nhất %.2f m)" % lowest, lowest > -2.6)
	land.queue_free()


## Nhân vật của máy khác (co-op) không được giành camera hay chuột.
func _test_remote() -> void:
	await _spawn(Vector3(3, 0.05, 10))
	var mine := root.get_camera_3d()
	var other: CharacterBody3D = load("res://scenes/player.tscn").instantiate()
	other.is_local = false
	var walk: RefCounted = load("res://src/player/player_intent.gd").new()
	walk.move = FORWARD
	other.intent_source = func() -> RefCounted: return walk
	other.position = Vector3(-4, 0.05, 10)
	root.add_child(other)
	await _seconds(1.0)
	_check("nhân vật từ xa vẫn đi theo Intent", other.global_position.z < 8.0)
	_check("camera vẫn là của máy này", root.get_camera_3d() == mine)
	other.queue_free()


func _test_camera() -> void:
	# Đứng sát tường, camera ở phía bên kia tường nếu không có va chạm.
	await _spawn(_course.WALL_AT + Vector3(0, 0.05, 0.6))
	var rig: Node3D = _player.camera_rig
	rig.yaw = PI
	await _seconds(0.5)
	_check("camera không xuyên tường (z = %.2f)" % rig.global_position.z, rig.global_position.z > _course.WALL_AT.z)

	var center: Vector2 = _course.POOL.get_center()
	await _spawn(Vector3(center.x, -1.0, center.y))
	rig = _player.camera_rig
	rig.orbit(Vector2(0, -9.0))
	await _seconds(1.5)
	_near("góc ngẩng bị giới hạn", rig.pitch, rig.PITCH_MAX, 0.001)
	_check("camera không chìm xuống nước", rig.global_position.y >= _course.WATER_Y + rig.WATER_CLEARANCE - 0.001)


func _test_interaction() -> void:
	await _spawn(Vector3(0, 0.05, 10))
	var stone: Node3D = load("res://src/player/dev/dev_runestone.gd").new()
	stone.position = Vector3(0, 1, 8.5)
	root.add_child(stone)
	var events := root.get_node("Events")
	var prompts: Array[String] = []
	var notices: Array[String] = []
	events.interact_focus_changed.connect(func(text: String) -> void: prompts.append(text))
	events.notice.connect(func(text: String) -> void: notices.append(text))
	await _seconds(0.3)
	_intent = {"interact": true}
	await physics_frame
	_intent = {}
	_check("lời nhắc hiện một lần", prompts.size() == 1 and prompts[0] == stone.interact_prompt())
	_check("tương tác gọi tới vật", notices.size() == 1)
	_player.global_position.z = 20.0
	await _seconds(0.3)
	_check("đi xa thì lời nhắc tắt", prompts.back() == "")
	stone.queue_free()


func _test_pause_menu() -> void:
	await _spawn(Vector3(0, 0.05, 10))
	var hud: Node = load("res://scenes/hud.tscn").instantiate()
	root.add_child(hud)
	hud.bind(_player, WorldState.new())
	_press(KEY_ESCAPE)
	_check("Esc tạm dừng", paused)
	_press(KEY_SPACE)
	_press(KEY_ESCAPE)
	_check("Esc lần nữa thì chơi tiếp", not paused)
	await physics_frame
	_check("phím bấm trong menu không lọt vào game", not _player.local_input.poll().jump)
	hud.queue_free()


## Bấm rồi nhả trong cùng một khung hình vẫn phải tới được Intent kế tiếp.
func _test_input_buffer() -> void:
	await _spawn(Vector3(0, 0.05, 10))
	_press(KEY_SPACE)
	_check("phím bấm nhanh không bị mất", _player.local_input.poll().jump)
	_check("và chỉ tính một lần", not _player.local_input.poll().jump)


func _test_state_round_trip() -> void:
	var state := PlayerState.new(_def)
	state.health = 21.5
	state.aether = 7.25
	state.drain_stamina(200.0)
	var json := JSON.stringify(state.to_dict())
	var copy := PlayerState.from_dict(JSON.parse_string(json), _def)
	_check("khứ hồi qua JSON", copy.to_dict() == state.to_dict() and copy.exhausted)
	_near("dữ liệu hỏng bị kẹp lại", PlayerState.from_dict({"health": 9999}, _def).health, _def.max_health, 0.0)


## --- Chiến đấu ---

func _axe() -> WeaponDef:
	return _player.weapon


func _dummy(offset := Vector3(0, 0, -1.4)) -> Node3D:
	var dummy: Node3D = load("res://src/player/dev/training_dummy.gd").new()
	dummy.position = Vector3(_player.global_position.x, 0, _player.global_position.z) + offset
	root.add_child(dummy)
	await _ticks(2)
	return dummy


## Bấm trong đúng một tick.
func _tap(what: Dictionary) -> void:
	var held := _intent
	_intent = held.merged(what, true)
	await physics_frame
	_intent = held


## Chờ tới khi điều kiện đúng, trả về số tick đã qua (kẹt thì 240).
func _until(condition: Callable) -> int:
	var count := 0
	while not condition.call() and count < 240:
		await physics_frame
		count += 1
	return count


func _arena() -> Node3D:
	await _spawn(Vector3(-4, 0.05, 20))
	return await _dummy()


func _test_combo_timing() -> void:
	var dummy := await _arena()
	var axe := _axe()
	for step in 3:
		await _tap({"attack": true})
		var ticks: int = await _until(func() -> bool: return dummy.hits.size() > step)
		_near("nhát %d trúng đúng lúc" % (step + 1), ticks / 60.0, axe.hit_time[step], 0.035)
		_near("sát thương nhát %d" % (step + 1), dummy.hits[-1].total(), axe.damage[&"slash"] * axe.combo_damage[step], 0.01)
		await _until(func() -> bool: return not _player.combat.combo.is_busy())
	_check("mỗi nhát trúng một lần", dummy.hits.size() == 3)
	await _tap({"attack": true})
	await _ticks(2)
	_check("sau nhát ba quay về nhát đầu", _player.combat.combo.step == 0)
	dummy.queue_free()


func _test_combo_buffer() -> void:
	var dummy := await _arena()
	await _tap({"attack": true})
	await _ticks(8)
	await _tap({"attack": true}) # bấm sớm, giữa nhát đầu
	await _seconds(1.1)
	_check("bấm sớm vẫn ra nhát hai (trúng %d)" % dummy.hits.size(), dummy.hits.size() == 2)
	await _seconds(1.0)
	_check("một lần bấm chỉ ra một nhát", dummy.hits.size() == 2)
	dummy.queue_free()


func _test_combo_grace() -> void:
	var dummy := await _arena()
	await _tap({"attack": true})
	await _seconds(_axe().chain_time[0] + _player.feel.combo_grace + 0.2)
	await _tap({"attack": true})
	await _ticks(2)
	_check("nghỉ lâu thì chuỗi bắt đầu lại", _player.combat.combo.step == 0)
	dummy.queue_free()


func _test_swing_cost() -> void:
	var dummy := await _arena()
	await _tap({"attack": true})
	await _ticks(2)
	_near("mỗi nhát tốn thể lực", _player.state.max_stamina() - _player.state.stamina, _axe().stamina_cost, 0.01)
	await _seconds(1.2)
	var landed: int = dummy.hits.size()
	_player.state.stamina = _axe().stamina_cost - 1.0
	_player.state.regen_wait = 9.0
	await _tap({"attack": true})
	await _seconds(0.6)
	_check("thiếu thể lực thì không vung", dummy.hits.size() == landed and not _player.combat.combo.is_busy())
	_near("và không bị trừ", _player.state.stamina, _axe().stamina_cost - 1.0, 0.001)
	dummy.queue_free()


func _test_swing_targets() -> void:
	var front := await _arena()
	var behind := await _dummy(Vector3(0, 0, 1.4))
	var far := await _dummy(Vector3(0, 0, -5))
	var friend := await _dummy(Vector3(0.9, 0, -1.2))
	friend.faction = Combat.PLAYERS
	await _tap({"attack": true})
	await _seconds(0.7)
	_check("trúng kẻ trước mặt", front.hits.size() == 1)
	_check("không trúng sau lưng, ngoài tầm, đồng minh", behind.hits.size() + far.hits.size() + friend.hits.size() == 0)
	for dummy: Node in [front, behind, far, friend]:
		dummy.queue_free()

	await _spawn(_course.WALL_AT + Vector3(0, 0.05, 0.5))
	var hidden := await _dummy(Vector3(0, 0, -1.7))
	await _tap({"attack": true})
	await _seconds(0.7)
	_check("không chém xuyên tường", hidden.hits.is_empty())
	hidden.queue_free()


func _test_swing_turn() -> void:
	await _spawn(Vector3(-4, 0.05, 20))
	var side := await _dummy(Vector3(1.5, 0, 0))
	var from := _player.global_position
	_intent = {"move": Vector2(1, 0)}
	await _tap({"attack": true})
	await _seconds(0.45)
	_check("quay về hướng đang bấm rồi mới chém", side.hits.size() == 1)
	_check("bước chậm lại khi vung (%.2f m)" % from.distance_to(_player.global_position),
		from.distance_to(_player.global_position) < _def.run_speed * 0.45 * 0.6)
	side.queue_free()

	await _spawn(Vector3(-4, 0.05, 20))
	from = _player.global_position
	_intent = {"look_yaw": PI / 2}
	await _tap({"attack": true})
	await _seconds(0.8)
	_near("đứng yên thì chém theo hướng nhìn", angle_difference(_player.rotation.y, PI / 2), 0.0, 0.1)
	var stepped := from.distance_to(_player.global_position)
	_check("có bước tới một chút (%.2f m)" % stepped, stepped > 0.15 and stepped < 0.8)


func _test_dodge_cancel() -> void:
	await _spawn(Vector3(-4, 0.05, 20))
	await _tap({"attack": true})
	await _ticks(4)
	await _tap({"dodge": true})
	await _ticks(3)
	_check("chưa chạm đích thì không né được", _player.mode == _player.Mode.GROUND)
	var ticks: int = await _until(func() -> bool: return _player.mode == _player.Mode.DODGE)
	_near("né bật ra ngay sau khung trúng", (ticks + 8) / 60.0, _axe().hit_time[0], 0.06)
	_check("nhát chém bị huỷ", _player.combat.combo.step == -1)


func _test_hit_stop() -> void:
	var dummy := await _arena()
	await _tap({"attack": true})
	await _until(func() -> bool: return dummy.hits.size() == 1)
	var time: float = _player.combat.combo.time
	await _ticks(3)
	_near("trúng thì khựng", _player.combat.combo.time, time, 0.001)
	_check("thời gian thế giới không đổi", Engine.time_scale == 1.0)
	_check("camera rung", _player.camera_rig._shake > 0.0)
	await _ticks(8)
	_check("rồi chạy tiếp", _player.combat.combo.time > time + 0.03)
	dummy.queue_free()


func _test_crit() -> void:
	var dummy := await _arena()
	dummy.staggered = true
	await _tap({"attack": true})
	await _seconds(0.5)
	_near("đánh kẻ đang choáng", dummy.hits[0].total(), _axe().damage[&"slash"] * Combat.PARRY_CRIT, 0.01)
	dummy.queue_free()


func _test_parry_window() -> void:
	var last := floori(_axe().parry_window * 60.0)
	for case: Array in [[2, true], [last - 1, true], [last + 2, false]]:
		var dummy := await _arena()
		var events: Array = []
		var listen := func(_at: Vector3, outcome: int, amount: float, target: Node3D) -> void:
			events.append([outcome, amount, target])
		root.get_node("Events").combat_hit.connect(listen)
		_intent = {"block": true}
		await _ticks(case[0])
		var outcome: int = dummy.attack(_player)
		_check("đòn tới ở tick %d: %s" % [case[0], "đỡ chuẩn" if case[1] else "đỡ thường"],
			outcome == (HitInfo.Outcome.PARRIED if case[1] else HitInfo.Outcome.BLOCKED))
		_check("báo cho kẻ đánh đúng số lần", dummy.parried == (1 if case[1] else 0))
		_check("không mất máu", _player.state.health == _player.state.max_health())
		_check("đỡ chuẩn không tốn thể lực", not case[1] or _player.state.stamina == _player.state.max_stamina())
		_check("phát combat_hit đúng một lần", events.size() == 1 and events[0] == [outcome, 0.0, _player])
		root.get_node("Events").combat_hit.disconnect(listen)
		dummy.queue_free()

	var archer := await _arena()
	_intent = {"block": true}
	await _ticks(3)
	_check("tên bay cũng đỡ chuẩn được", archer.attack(_player, 10.0, 0.0, true) == HitInfo.Outcome.PARRIED)
	_check("nhưng cung thủ ở xa không bị choáng", archer.parried == 0)
	archer.queue_free()


func _test_parry_mashing() -> void:
	var dummy := await _arena()
	_intent = {"block": true}
	await _ticks(20)
	var parries := 0
	for i in 6: # nhấp khiên liên tục, đòn luôn tới ngay sau khi giơ
		_intent = {}
		await _ticks(6)
		_intent = {"block": true}
		await _ticks(3)
		parries += int(dummy.attack(_player, 1.0) == HitInfo.Outcome.PARRIED)
	_check("nhấp liên tục không được đỡ chuẩn", parries == 0)
	_intent = {}
	await _seconds(_player.feel.parry_rearm + 0.05)
	_intent = {"block": true}
	await _ticks(3)
	_check("hạ khiên đủ lâu thì lại được", dummy.attack(_player) == HitInfo.Outcome.PARRIED)
	_intent = {}
	await _seconds(0.15)
	_intent = {"block": true}
	await _ticks(3)
	_check("đỡ chuẩn rồi thì khỏi chờ", dummy.attack(_player) == HitInfo.Outcome.PARRIED)
	dummy.queue_free()


## Giơ khiên và đợi hết cửa sổ đỡ chuẩn.
func _raise() -> void:
	_intent = {"block": true}
	await _seconds(_axe().parry_window + 0.1)


func _test_block() -> void:
	var dummy := await _arena()
	await _raise()
	_check("khiên đang giơ", _player.is_blocking())
	_check("đỡ", dummy.attack(_player, 10.0) == HitInfo.Outcome.BLOCKED)
	_near("đỡ tốn thể lực", _player.state.max_stamina() - _player.state.stamina, 10.0 * _axe().block_stamina, 0.01)
	_check("đỡ được cả tên", dummy.attack(_player, 10.0, 0.0, true) == HitInfo.Outcome.BLOCKED)
	_intent = {"block": true, "move": FORWARD, "look_yaw": PI}
	await _seconds(0.5)
	_near("đỡ thì đi chậm", _player.ground_speed(), _def.run_speed * _player.feel.block_move_factor, 0.1)
	_intent = {"block": true, "move": Vector2(0, 1), "look_yaw": PI}
	await _seconds(0.5)
	_near("lùi mà mặt vẫn theo camera", angle_difference(_player.rotation.y, PI), 0.0, 0.05)
	dummy.queue_free()


func _test_block_power() -> void:
	var dummy := await _arena()
	await _raise()
	var full: float = _player.state.health
	var outcome: int = dummy.attack(_player, _axe().block_power + 10.0, 200.0)
	_near("phần vượt sức khiên lọt qua", full - _player.state.health, 10.0, 0.01)
	_check("vẫn tính là đỡ, không choáng", outcome == HitInfo.Outcome.BLOCKED and not _player.is_staggered())
	dummy.queue_free()


func _test_guard_break() -> void:
	var dummy := await _arena()
	await _raise()
	_player.state.stamina = 8.0
	var full: float = _player.state.health
	var outcome: int = dummy.attack(_player, 20.0) # cần 16 thể lực, chỉ còn 8: chặn được một nửa
	_check("vỡ thế đỡ thì choáng", outcome == HitInfo.Outcome.HURT and _player.is_staggered() and not _player.is_blocking())
	_check("khiên bị hất ra", _player.avatar.animation.pose == &"guard_break")
	_near("nửa sát thương lọt qua", full - _player.state.health, 10.0, 0.01)
	_check("thể lực cạn", _player.state.stamina == 0.0)
	await _ticks(10)
	_check("đang choáng thì không giơ khiên được", not _player.is_blocking())
	await _seconds(_player.feel.guard_break_time)
	_check("rồi hồi lại", _player.mode == _player.Mode.GROUND)
	dummy.queue_free()


func _test_block_behind() -> void:
	await _spawn(Vector3(-4, 0.05, 20))
	var dummy := await _dummy(Vector3(0, 0, 1.4))
	_intent = {"block": true}
	await _ticks(3)
	_check("đòn từ sau lưng thì khiên vô dụng", dummy.attack(_player) == HitInfo.Outcome.HURT)
	_near("mất đủ máu", _player.state.max_health() - _player.state.health, 12.0, 0.1)
	dummy.queue_free()


func _test_block_refused() -> void:
	await _spawn(Vector3(-4, 0.05, 20))
	_intent = {"block": true}
	await _tap({"dodge": true})
	await _ticks(3)
	_check("đang né thì không giơ khiên", _player.mode == _player.Mode.DODGE and not _player.is_blocking())
	var center: Vector2 = _course.POOL.get_center()
	await _spawn(Vector3(center.x, -1.0, center.y))
	_intent = {"block": true}
	await _seconds(0.5)
	_check("đang bơi thì không giơ khiên", _player.mode == _player.Mode.SWIM and not _player.is_blocking())


func _test_iframes() -> void:
	var dummy := await _arena()
	await _tap({"dodge": true})
	await _until(_player.is_invulnerable)
	_check("bất tử khi né", dummy.attack(_player) == HitInfo.Outcome.IGNORED)
	_check("không mất gì", _player.state.health == _player.state.max_health())
	dummy.faction = Combat.PLAYERS
	await _seconds(1.0)
	_check("đồng đội đánh không đau", dummy.attack(_player) == HitInfo.Outcome.IGNORED)
	dummy.queue_free()


func _test_ward_first() -> void:
	var dummy := await _arena()
	_player.state.ward = 15.0
	_player.state.ward_time = 5.0
	var full: float = _player.state.health
	_check("khiên rune hấp thụ hết", dummy.attack(_player, 10.0, 200.0) == HitInfo.Outcome.BLOCKED)
	_check("máu nguyên, không choáng", _player.state.health == full and not _player.is_staggered())
	_near("khiên rune vơi đi", _player.state.ward, 5.0, 0.01)
	_check("thủng thì phần dư vào máu", dummy.attack(_player, 12.0) == HitInfo.Outcome.HURT)
	_near("đúng phần dư", full - _player.state.health, 7.0, 0.01)
	_check("khiên rune tắt", _player.state.ward == 0.0 and _player.state.ward_time == 0.0)
	dummy.queue_free()


func _test_hurt_and_stagger() -> void:
	var dummy := await _arena()
	var from := _player.global_position
	_check("trúng đòn", dummy.attack(_player, 5.0, 25.0) == HitInfo.Outcome.HURT)
	await _seconds(0.3)
	_check("bị đẩy lùi (%.2f m)" % (_player.global_position.z - from.z), _player.global_position.z - from.z > 0.12)
	_check("đòn nhẹ chưa choáng", not _player.is_staggered())
	dummy.attack(_player, 5.0, 45.0)
	_check("dồn đủ thì choáng", _player.is_staggered())
	await _seconds(_player.feel.stagger_time + 0.05)
	_check("hết choáng", _player.mode == _player.Mode.GROUND)
	dummy.queue_free()


func _test_on_parried() -> void:
	await _spawn(Vector3(-4, 0.05, 20))
	await _tap({"attack": true})
	_player.on_parried(null)
	_check("bị đỡ chuẩn thì choáng và mất nhát", _player.is_staggered() and _player.combat.combo.step == -1)


func _test_status_harm() -> void:
	await _spawn(Vector3(-4, 0.05, 20))
	var burn: EffectDef = load("res://data/effects/burning.tres")
	_player.state.status.apply(burn)
	await _seconds(burn.duration + 0.2)
	var lost: float = _player.state.max_health() - _player.state.health
	_near("cháy", lost, burn.damage_per_second[&"fire"] * burn.duration - _def.health_regen * burn.duration, 0.3)
	_player.state.status.apply(load("res://data/effects/chilled.tres"))
	_intent = {"move": FORWARD}
	await _seconds(0.7)
	_near("tê cóng thì chạy chậm", _player.ground_speed(), _def.run_speed * 0.65, 0.1)
	_player.state.health = 1.0
	_player.state.status.apply(burn)
	await _seconds(0.6)
	_check("chết vì cháy", not _player.is_alive())


func _test_death_and_respawn() -> void:
	var dummy := await _arena()
	var deaths: Array = []
	var listen := func(who: Node3D) -> void: deaths.append(who)
	root.get_node("Events").player_died.connect(listen)
	_player.state.eat(&"meat")
	_player.state.status.apply(load("res://data/effects/wet.tres"))
	_check("đòn kết liễu", dummy.attack(_player, 999.0) == HitInfo.Outcome.KILLED)
	_check("đánh xác thì bỏ qua", dummy.attack(_player, 999.0) == HitInfo.Outcome.IGNORED)
	var at := _player.global_position
	_intent = {"move": FORWARD, "attack": true, "jump": true, "block": true, "cast_slot": 0, "eat_slot": 1}
	await _seconds(1.0)
	_check("chết thì mọi phím vô hiệu", at.distance_to(_player.global_position) < 0.4 and dummy.hits.is_empty())
	_check("player_died đúng một lần", deaths == [_player])
	_check("không tự hồi máu", _player.state.health == 0.0 and _player.avatar.animation.pose == &"death")
	_intent = {}
	_player.respawn(Vector3(3, 0.1, 12))
	await _seconds(0.5)
	_check("sống lại", _player.is_alive() and _player.mode == _player.Mode.GROUND)
	_check("ở đúng chỗ", _player.global_position.distance_to(Vector3(3, 0, 12)) < 0.2)
	_check("bụng rỗng, sạch trạng thái", _player.state.foods.is_empty() and not _player.state.status.has(&"wet"))
	_near("máu về mức gốc", _player.state.health, _def.max_health, 0.01)
	dummy.attack(_player, 999.0)
	_check("chết lần nữa vẫn báo", deaths.size() == 2)
	root.get_node("Events").player_died.disconnect(listen)
	dummy.queue_free()


func _test_thrown_and_wake() -> void:
	await _spawn(Vector3(-4, 0.05, 20))
	var dummy := await _dummy()
	var blow := HitInfo.create(dummy, &"draugr", {&"slash": 999.0}, 0.0)
	blow.knockback = 8.0
	_player.take_hit(blow)
	_check("cú nặng thì ngã văng ngửa", _player.avatar.animation.pose == &"death_back")
	await _seconds(0.5)
	_player.respawn(Vector3(3, 0.1, 12))
	await _seconds(0.5)
	_check("tỉnh dậy từ tư thế nằm", _player.avatar.is_waking() and _player.mode == _player.Mode.GROUND)
	var from := _player.global_position
	_intent = {"move": FORWARD}
	await _seconds(0.5)
	_check("bấm đi là đi ngay", from.distance_to(_player.global_position) > 1.0 and not _player.avatar.is_waking())
	dummy.queue_free()


func _test_casting() -> void:
	await _spawn(Vector3(-4, 0.05, 20))
	_player.state.aether = 30.0
	var started: Array = []
	_player.caster.cast_started.connect(func(spell: SpellDef) -> void: started.append(spell))
	_intent = {"look_yaw": PI / 2}
	await _tap({"cast_slot": 1})
	await _ticks(3)
	_check("niệm phép", started.size() == 1 and _player.caster.is_casting())
	_check("tay đang làm động tác", _player.avatar.animation.is_acting())
	await _tap({"dodge": true})
	await _ticks(2)
	_check("né thì phép bị ngắt", not _player.caster.is_casting())
	await _seconds(1.0)
	_player.caster.interrupt()
	for case: Array in [["choáng", _player.stagger.bind(0.5)], ["chết", _player.die]]:
		_player.state.aether = 30.0
		await _seconds(2.6)
		await _tap({"cast_slot": 1})
		await _ticks(2)
		var before: bool = _player.caster.is_casting()
		case[1].call()
		_check("%s thì phép bị ngắt" % case[0], before and not _player.caster.is_casting())


func _test_aim() -> void:
	var dummy := await _arena()
	dummy.position += Vector3(1.0, 0, -8)
	await _ticks(2)
	var eye := _player.global_position + Vector3(_player.camera_rig.SHOULDER, _player.camera_rig.PIVOT_HEIGHT, 0)
	var to: Vector3 = dummy.aim_point() - eye
	_intent = {"look_yaw": atan2(-to.x, -to.z), "look_pitch": atan2(to.y, Vector2(to.x, to.z).length())}
	await _ticks(3)
	var aim: Dictionary = _player.aim()
	var closest := Geometry3D.get_closest_point_to_segment(dummy.aim_point(), aim.origin, aim.origin + aim.direction * 20.0)
	_check("tia từ tay hội tụ vào mục tiêu (lệch %.2f m)" % closest.distance_to(dummy.aim_point()),
		closest.distance_to(dummy.aim_point()) < 0.4)
	_check("điểm tay nằm trên người", _player.hand_point().distance_to(_player.aim_point()) < 1.2)
	_near("hướng có độ dài 1", aim.direction.length(), 1.0, 0.001)
	dummy.queue_free()


func _test_eating() -> void:
	await _spawn(Vector3(-4, 0.05, 20))
	var count: int = _player.state.satchel[&"meat"]
	await _tap({"eat_slot": 0})
	await _ticks(2)
	_check("ăn bằng phím", _player.state.foods.size() == 1 and _player.state.satchel[&"meat"] == count - 1)
	_check("có động tác ăn", _player.avatar.animation.is_acting())
	await _tap({"eat_slot": 0})
	await _ticks(2)
	_check("còn no thì không tốn thêm", _player.state.satchel[&"meat"] == count - 1)

	var pickup: Node3D = load("res://src/survival/pickup.gd").drop(root, &"soup", _player.global_position + Vector3(0, 1.5, -1))
	await _seconds(0.3)
	_near("vật rơi nằm xuống đất", pickup.global_position.y, 0.0, 0.05)
	var soups: int = _player.state.satchel[&"soup"]
	await _tap({"interact": true})
	await _ticks(2)
	_check("nhặt vào túi", _player.state.satchel[&"soup"] == soups + 1 and not is_instance_valid(pickup))


## Người chơi ở máy khác đánh, đỡ và niệm được mà không đụng camera, chuột hay HUD của máy này.
func _test_remote_fights() -> void:
	await _spawn(Vector3(3, 0.05, 10))
	var mine := root.get_camera_3d()
	var mouse := Input.mouse_mode
	var notices: Array = []
	var listen := func(text: String) -> void: notices.append(text)
	root.get_node("Events").notice.connect(listen)
	var other: CharacterBody3D = load("res://scenes/player.tscn").instantiate()
	other.is_local = false
	var intent := PlayerIntent.new()
	other.intent_source = func() -> RefCounted: return intent
	other.position = Vector3(-4, 0.05, 30)
	root.add_child(other)
	other.setup(_course)
	var dummy: Node3D = load("res://src/player/dev/training_dummy.gd").new()
	dummy.position = Vector3(-4, 0, 28.6)
	root.add_child(dummy)
	await _ticks(6)
	intent.attack = true
	await _ticks(1)
	intent.attack = false
	await _seconds(0.7)
	_check("vung rìu trúng", dummy.hits.size() == 1)
	await _seconds(0.6)
	intent.block = true
	await _ticks(4)
	_check("đỡ chuẩn", dummy.attack(other) == HitInfo.Outcome.PARRIED)
	intent.block = false
	await _seconds(0.4)
	intent.cast_slot = 1
	await _ticks(1)
	intent.cast_slot = -1
	await _ticks(2)
	_check("niệm phép", other.caster.is_casting())
	intent.eat_slot = 4
	await _seconds(0.8)
	intent.eat_slot = 4
	await _ticks(2)
	dummy.attack(other, 999.0)
	await _ticks(5)
	other.respawn(Vector3(-4, 0.1, 30))
	await _ticks(5)
	_check("chết rồi sống lại", other.is_alive())
	_check("camera, chuột, thông báo của máy này không đổi",
		root.get_camera_3d() == mine and Input.mouse_mode == mouse and notices.is_empty() and _player.camera_rig._shake == 0.0)
	root.get_node("Events").notice.disconnect(listen)
	other.queue_free()
	dummy.queue_free()


func _test_attack_from_guard() -> void:
	var dummy := await _arena()
	await _raise()
	await _tap({"attack": true})
	await _ticks(3)
	_check("vung rìu thì hạ khiên", not _player.is_blocking() and _player.combat.combo.is_committed())
	await _seconds(0.7)
	_check("trúng xong, còn giữ chuột phải thì khiên giơ lại", dummy.hits.size() == 1 and _player.is_blocking())
	dummy.queue_free()


func _test_combo_with_guard() -> void:
	var dummy := await _arena()
	var axe := _axe()
	_intent = {"block": true}
	var start := Engine.get_physics_frames()
	for i in 3:
		await _tap({"attack": true})
		await _until(func() -> bool: return dummy.hits.size() > i)
	var took := (Engine.get_physics_frames() - start) / 60.0
	_near("giữ khiên vẫn ra đủ ba nhát, nhát cuối mạnh", dummy.hits[-1].total(), axe.damage[&"slash"] * axe.combo_damage[2], 0.01)
	_check("không nhanh hơn nhịp thật (%.2f s)" % took, took >= axe.chain_time[0] + axe.chain_time[1] + axe.hit_time[2] - 0.02)
	dummy.queue_free()


func _test_buffered_hands() -> void:
	var dummy := await _arena()
	await _raise()
	_player.combat._stop = 0.11
	await _tap({"cast_slot": 1})
	await _seconds(0.2)
	_check("bấm phép lúc khựng đòn vẫn được nhớ", _player.caster.is_casting())
	dummy.queue_free()


func _test_eat_over_guard() -> void:
	await _spawn(Vector3(-4, 0.05, 20))
	await _raise()
	await _tap({"eat_slot": 0})
	await _ticks(6)
	_check("giữ khiên mà ăn thì ăn cho xong", _player.avatar.is_eating() and not _player.is_blocking())
	await _tap({"dodge": true})
	await _ticks(2)
	_check("né thì buông món ăn", not _player.avatar.is_eating() and _player.avatar._right_hand.get_child(0).visible)


func _test_remote_interact() -> void:
	await _spawn(Vector3(20, 0.05, 10))
	var prompts: Array = []
	var listen := func(text: String) -> void: prompts.append(text)
	root.get_node("Events").interact_focus_changed.connect(listen)
	var other: CharacterBody3D = load("res://scenes/player.tscn").instantiate()
	other.is_local = false
	var intent := PlayerIntent.new()
	other.intent_source = func() -> RefCounted: return intent
	other.position = Vector3(-4, 0.05, 30)
	root.add_child(other)
	other.setup(_course)
	var item: Node3D = load("res://src/survival/pickup.gd").drop(_course, &"meat", Vector3(-4, 0.3, 29))
	await _seconds(0.3)
	intent.interact = true
	await _ticks(2)
	_check("người chơi ở máy khác nhặt được đồ", not is_instance_valid(item) or item.is_queued_for_deletion())
	_check("mà không hiện lời nhắc ở máy này", prompts.is_empty())
	root.get_node("Events").interact_focus_changed.disconnect(listen)
	other.queue_free()


## Các mảnh HUD không được đè nhau hay lòi khỏi màn hình ở mọi cỡ cửa sổ.
func _test_hud_layout() -> void:
	await _spawn(Vector3(0, 0.05, 10))
	var hud: Node = load("res://scenes/hud.tscn").instantiate()
	root.add_child(hud)
	hud.bind(_player, WorldState.new())
	var old := root.size
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(2560, 1080)]:
		root.size = size
		await _ticks(3)
		var screen := root.get_visible_rect()
		var parts: Array = [hud._vitals, hud._buffs, hud._actions, hud._hint, hud._sky, hud._prompt, hud._notices]
		var clean := true
		for i in parts.size():
			var rect: Rect2 = parts[i].get_global_rect()
			clean = clean and screen.encloses(rect) and rect.has_area()
			for j in range(i + 1, parts.size()):
				if rect.intersects(parts[j].get_global_rect()):
					clean = false
					print("    đè nhau: ", rect, parts[j].get_global_rect())
		_check("HUD gọn gàng ở %s" % size, clean)
	root.size = old
	hud.queue_free()


func _test_hud_feedback() -> void:
	var dummy := await _arena()
	var hud: Node = load("res://scenes/hud.tscn").instantiate()
	root.add_child(hud)
	hud.bind(_player, WorldState.new())
	var living := func() -> int:
		return hud._numbers._entries.filter(func(e: RefCounted) -> bool: return e.left > 0.0).size()
	dummy.attack(_player, 5.0)
	await _ticks(2)
	_check("trúng đòn thì viền đỏ, không có số trên đầu mình", hud._vignette._hurt > 0.3 and living.call() == 0)
	for i in 50:
		dummy.take_hit(HitInfo.create(_player, _player.faction, {&"slash": 5.0}))
	_check("số sát thương lấy từ kho cố định", living.call() == hud._numbers.POOL)
	await _seconds(1.0)
	_check("rồi tan hết", living.call() == 0)
	_check("tâm ngắm ẩn khi không cần", hud._crosshair._alpha == 0.0)
	_intent = {"block": true}
	await _seconds(0.4)
	_check("hiện khi giơ khiên", hud._crosshair._alpha > 0.9)
	_intent = {}
	_player.die()
	await _ticks(3)
	_check("màn hình chết", hud._death.visible)
	_player.respawn(Vector3(0, 0.1, 10))
	await _seconds(1.0)
	_check("tan khi sống lại", not hud._death.visible)
	hud.queue_free()
	dummy.queue_free()


func _press(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event)


func _jump_height(hold: bool) -> float:
	var ground := _player.global_position.y
	_intent = {"jump": true, "jump_held": true}
	await physics_frame
	_intent = {"jump_held": hold}
	var top := ground
	for i in 70:
		await physics_frame
		top = maxf(top, _player.global_position.y)
	_intent = {}
	return top - ground


func _spawn(at: Vector3) -> void:
	if _player:
		_player.queue_free()
		await process_frame
	_intent = {}
	_player = load("res://scenes/player.tscn").instantiate()
	_player.intent_source = _make_intent
	_player.position = at
	root.add_child(_player)
	_player.setup(_course)
	if at.y < 0.1:
		await _ticks(6)


func _make_intent() -> PlayerIntent:
	var intent := PlayerIntent.new()
	for key: String in _intent:
		intent.set(key, _intent[key])
	return intent


func _seconds(time: float) -> void:
	await _ticks(roundi(time * 60.0))


func _ticks(count: int) -> void:
	for i in count:
		await physics_frame


func _near(what: String, value: float, expected: float, tolerance: float) -> void:
	_check("%s: %.3f (mong %.3f ± %.3f)" % [what, value, expected, tolerance], absf(value - expected) <= tolerance)


func _check(what: String, passed: bool) -> void:
	print("  %s %s" % ["ok  " if passed else "FAIL", what])
	if not passed:
		_failures += 1
