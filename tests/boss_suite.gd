extends Node
## Thân của test_boss.gd (nạp muộn để dùng được autoload và kiểu tĩnh). Chạy trên World thật, không GPU.

const HASTE := 6
const SEEDS: Array[int] = [1, 2, 3, 4, 5, 6, 7, 1337]
const GUNGNIR := &"gungnir"
const FIMBULVETR := &"fimbulvetr"

var _failed := 0
var _state: WorldState
var _world: World
var _player: Player
var _arena: BossArena
var _creatures: Creatures
var _boss: Jotunn
var _intent := PlayerIntent.new()
var _started := 0
var _ended: Array[bool] = []
var _defeats := 0
var _gained: Dictionary[StringName, int] = {}
var _notices: Array[String] = []
var _learned: Array[StringName] = []


func _ready() -> void:
	Engine.time_scale = HASTE
	Engine.physics_ticks_per_second = 60 * HASTE
	Engine.max_physics_steps_per_frame = 32
	Events.boss_started.connect(func(_who: Node3D) -> void: _started += 1)
	Events.boss_ended.connect(func(_who: Node3D, won: bool) -> void: _ended.append(won))
	Events.item_gained.connect(func(id: StringName, count: int) -> void: _gained[id] = _gained.get(id, 0) + count)
	Events.notice.connect(func(text: String) -> void: _notices.append(text))
	Events.spell_learned.connect(func(spell: SpellDef) -> void: _learned.append(spell.id))
	seed(11)
	_test_sites()
	_test_data()
	await _open_world()
	for test: Callable in [_test_gate, _test_rise, _test_reach, _test_slam, _test_wave, _test_parry, _test_stagger, _test_boulder, _test_every_move,
			_test_phases, _test_magic_hits_giant, _test_leave, _test_victory, _test_learn, _test_gungnir, _test_fimbulvetr]:
		print("\n", test.get_method())
		await test.call()
	print("\n%s (%d lỗi)" % ["ĐẠT" if _failed == 0 else "HỎNG", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _check(what: String, ok: bool, detail: Variant = "") -> void:
	print("  %s %s %s" % ["ok  " if ok else "FAIL", what, detail])
	_failed += int(not ok)


func _test_sites() -> void:
	print("\n_test_sites")
	for s in SEEDS:
		var generator := IslandGenerator.new(s)
		var spawn := generator.spawn_point()
		var at := ArenaSite.find(generator, spawn)
		var away := Vector2(at.x - spawn.x, at.z - spawn.z).length()
		var ruin := Vector2(at.x, at.z).distance_to(generator.ruin_center)
		var walk := ArenaSite.is_reachable(generator, spawn, at)
		generator.pads.append(Vector4(at.x, at.z, at.y, ArenaSite.FLAT))
		var low := INF
		var high := -INF
		var shore := INF
		for i in 24:
			var ring := Vector2.from_angle(i * TAU / 24.0)
			for r: float in [4.0, 12.0, BossArena.RADIUS]:
				var h := generator.surface_height(at.x + ring.x * r, at.z + ring.y * r)
				low = minf(low, h)
				high = maxf(high, h)
			shore = minf(shore, generator.surface_height(at.x + ring.x * 30.0, at.z + ring.y * 30.0))
		_check("seed %d: cách %.0f m, đền %.0f m, cao %.1f, chênh %.2f" % [s, away, ruin, at.y, high - low],
			away >= 130.0 and away <= 260.0 and ruin > 85.0 and walk and low > 2.0 and shore > 0.5 and high - low < 0.4 and at.length() < IslandGenerator.RADIUS)
		_check("cùng seed ra cùng chỗ", ArenaSite.find(IslandGenerator.new(s), spawn) == at)


## Trại quái phải tránh xa; số liệu đòn phải khớp clip.
func _test_data() -> void:
	print("\n_test_data")
	var def := load(BossArena.DEF) as JotunnDef
	var model := (load(def.model_path) as PackedScene).instantiate()
	var anim: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
	for move in def.moves:
		_check("đòn %s có clip và thời điểm trúng nằm trong clip" % move.id, anim.has_animation(move.clip) and move.hit_time < anim.get_animation(move.clip).length)
	for clip: StringName in [&"idle", &"walk", &"rise", &"roar", &"summon", &"stagger", &"death"]:
		_check("có clip %s" % clip, anim.has_animation(clip))
	var box := (model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).get_aabb()
	_check("cao 5,5-6 m", box.size.y > 5.4 and box.size.y < 6.1, "%.2f" % box.size.y)
	model.free()


func _open_world() -> void:
	_state = WorldState.new()
	_state.world_seed = 1337
	_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	add_child(_world)
	_world.setup(_state)
	_arena = BossArena.new()
	add_child(_arena)
	_arena.setup(_world)
	_boss = _arena.boss
	_creatures = Creatures.new()
	add_child(_creatures)
	_creatures.setup(_world, _state)
	for camp in _creatures.camps.camps:
		if camp.at.distance_to(_arena.position) < 50.0:
			_check("trại quái tránh đấu trường", false, camp.at)
	_player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	add_child(_player)
	_player.global_position = _arena.global_position + Vector3(0, 0.1, 9)
	_player.setup(_world)
	_player.caster.creatures = _creatures
	_player.caster.world = _world
	_player.intent_source = func() -> PlayerIntent: return _intent
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_creatures.set_focus(_player)
	_arena.set_player(_player, _creatures)
	_world.set_focus(_player)
	await get_tree().process_frame
	for i in 4000:
		await get_tree().process_frame
		if _world.is_solid_at(_player.global_position) and _world.stats().pending == 0:
			break
	_player.process_mode = Node.PROCESS_MODE_INHERIT
	await _wait(0.5)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, true).timeout


func _until(done: Callable, seconds: float) -> bool:
	var left := seconds
	while left > 0.0:
		if done.call():
			return true
		await get_tree().physics_frame
		left -= 1.0 / 60.0
	return done.call()


## Đứng cách tâm boss bấy nhiêu mét, ngay trước mặt gã.
func _stand(meters: float) -> void:
	var at := _boss.global_position + _boss.forward() * meters
	_player.global_position = _world.height_at(at.x, at.z) * Vector3.UP + Vector3(at.x, 0.05, at.z)
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()
	_heal()


func _heal() -> void:
	_player.state.revive()
	_player.state.aether = _player.state.max_aether()


func _look_at_boss() -> void:
	var to := _boss.global_position - _player.global_position
	_intent.look_yaw = atan2(-to.x, -to.z)


## Ép đòn, đợi tới lúc trúng; trả về máu mất trong khoảng đó.
func _run_move(id: StringName, meters: float, seconds := 0.12) -> float:
	await _idle()
	_stand(meters)
	_boss.moves.forced = id
	_boss._rest = 0.0
	await _until(func() -> bool: return _boss.moves.current and _boss.moves.current.id == id, 4.0)
	_stand(meters)
	await _until(func() -> bool: return _boss.moves._hit, 4.0)
	await _wait(seconds)
	return _player.state.max_health() - _player.state.health


## Chờ gã xong việc rồi giữ gã đứng yên.
func _idle() -> void:
	_boss.moves.forced = &""
	_player.mode = Player.Mode.GROUND
	await _until(func() -> bool:
		_heal()
		_boss._rest = 5.0
		return _boss.mode == Jotunn.Mode.HUNT, 9.0)
	_arena.hazards.clear()


func _punch(damage: float, stagger := 0.0) -> HitInfo.Outcome:
	return _boss.take_hit(HitInfo.create(_player, _player.faction, {&"spirit": damage}, stagger))


func _test_gate() -> void:
	_arena.gate = func() -> String: return "Còn thiếu rune."
	_arena._altar.interact(_player)
	_check("thiếu điều kiện thì báo và không gọi", _notices.has("Còn thiếu rune.") and not _arena.is_active())
	_arena.gate = Callable()
	_check("tế đàn có lời nhắc", _arena._altar.interact_prompt() != "" and _arena._altar.is_in_group(&"interactable"))


func _test_rise() -> void:
	_world.set_weather(&"clear", true)
	_arena._altar.interact(_player)
	_check("đang gọi thì tế đàn khoá", _arena.is_active() and not _arena._altar.is_in_group(&"interactable"))
	_check("trời sầm xuống", _state.weather_id == BossArena.GLOOM)
	_check("boss trồi lên", await _until(func() -> bool: return _boss.mode == Jotunn.Mode.RISE, 4.0) and _started == 1)
	_check("chưa trồi xong thì chưa đánh được", not _boss.is_alive() and _punch(50.0) == HitInfo.Outcome.IGNORED)
	_check("vách băng dựng", _arena._wall.is_up())
	_check("vào trận sau 4-6 giây", await _until(func() -> bool: return _boss.is_fighting(), 6.0))
	_check("có tên, máu đầy", _boss.display_title().contains("Hrímnir") and _boss.health_ratio() == 1.0 and _boss.phase == 1)


func _test_reach() -> void:
	await _idle()
	_stand(3.2)
	_look_at_boss()
	_player.rotation.y = _intent.look_yaw
	await _wait(0.1)
	var hits := Combat.enemies_in_arc(_player, _player.faction, -_player.global_basis.z, _player.weapon.reach, _player.weapon.arc_deg)
	_check("rìu với tới chân", _boss in hits)
	_stand(5.5)
	await get_tree().physics_frame
	hits = Combat.enemies_in_arc(_player, _player.faction, -_player.global_basis.z, _player.weapon.reach, _player.weapon.arc_deg)
	_check("đứng xa thì không", not _boss in hits)


func _test_slam() -> void:
	var lost := await _run_move(&"slam", 3.4)
	_check("bổ trúng, đau nhưng không chết ngay", lost > 15.0 and lost < 40.0, "%.0f" % lost)
	await _idle()
	_stand(3.4)
	_boss.moves.forced = &"slam"
	_boss._rest = 0.0
	await _until(func() -> bool: return _boss.moves.current != null, 4.0)
	_heal()
	await _until(func() -> bool: return _boss.moves.time_to_hit() < 0.3, 4.0)
	_player.global_position += _boss.global_basis.x * 4.2
	await _until(func() -> bool: return _boss.moves._hit, 2.0)
	_check("bước ra khỏi dấu thì thoát", _player.state.health == _player.state.max_health())


func _test_wave() -> void:
	var lost := await _run_move(&"stomp", 7.0, 1.2)
	_check("đứng yên thì trúng sóng", lost > 5.0, "%.0f" % lost)
	await _idle()
	_stand(7.0)
	_boss.moves.forced = &"stomp"
	_boss._rest = 0.0
	await _until(func() -> bool: return not _arena.hazards._waves.is_empty(), 5.0)
	_heal()
	_player.global_position = _boss.global_position + _boss.forward() * 7.0 + Vector3.UP * 0.05
	await _until(func() -> bool: return _arena.hazards._waves[0].radius > _player.global_position.distance_to(_arena.hazards._waves[0].at) - 2.2, 2.0)
	_intent.jump = true
	_intent.jump_held = true
	await _wait(0.1)
	_intent.jump = false
	await _wait(1.2)
	_intent.jump_held = false
	_check("nhảy qua thì không sao", _player.state.health == _player.state.max_health(), "%.0f" % _player.state.health)


func _test_parry() -> void:
	await _idle()
	_stand(3.4)
	_boss.vitals.stagger = 0.0
	_boss.moves.forced = &"sweep"
	_boss._rest = 0.0
	await _until(func() -> bool: return _boss.moves.current != null, 4.0)
	_stand(3.4)
	_look_at_boss()
	_player.rotation.y = _intent.look_yaw
	await _until(func() -> bool: return _boss.moves.time_to_hit() < 0.12, 3.0)
	_intent.block = true
	await _until(func() -> bool: return _boss.moves._hit, 1.0)
	await _wait(0.1)
	_intent.block = false
	_check("đỡ chuẩn cú quét: không mất máu", _player.state.health == _player.state.max_health(), "%.0f" % _player.state.health)
	_check("gã mất thăng bằng", _boss.vitals.stagger > 60.0, "%.0f" % _boss.vitals.stagger)


func _test_stagger() -> void:
	await _idle()
	_stand(3.4)
	_boss.vitals.stagger = 0.0
	_punch(1.0, _boss.def.stagger_limit + 1.0)
	_check("đầy thanh thì quỵ", _boss.is_staggered())
	_boss.view._anim.advance(1.2)
	await _wait(1.2)
	_check("đầu cúi xuống trong tầm với", _boss.view.bone_point(&"head").y - _boss.global_position.y < 3.4, "%.2f" % (_boss.view.bone_point(&"head").y - _boss.global_position.y))
	_check("rồi đứng dậy đánh tiếp", await _until(func() -> bool: return _boss.mode == Jotunn.Mode.HUNT, 6.0))


func _test_boulder() -> void:
	await _idle()
	_stand(12.0)
	_player.state.ward = 60.0
	_player.state.ward_time = 30.0
	_boss.moves.forced = &"throw"
	_boss._rest = 0.0
	_check("ném tảng băng", await _until(func() -> bool: return _arena.hazards.boulder().is_flying(), 5.0))
	_heal()
	_player.state.ward = 60.0
	_player.state.ward_time = 30.0
	await _until(func() -> bool: return not _arena.hazards.boulder().is_flying(), 3.0)
	await _wait(0.1)
	_check("Khiên Cổ Ngữ nuốt trọn", _player.state.health == _player.state.max_health() and _player.state.ward < 60.0, "%.0f" % _player.state.ward)
	_player.state.ward = 0.0


## Đòn nào cũng phải chạy trọn mà không kẹt.
func _test_every_move() -> void:
	for move in _boss.def.moves:
		await _run_move(move.id, 8.0)
		_boss.moves.forced = &""
		_check("%s kết thúc gọn" % move.id, await _until(func() -> bool:
			_heal()
			return _boss.mode == Jotunn.Mode.HUNT, 7.0))


func _test_phases() -> void:
	await _idle()
	_stand(6.0)
	_boss.vitals.health = _boss.def.max_health * 0.67
	_punch(_boss.def.max_health * 0.02)
	_check("66%: giai đoạn hai, bão nổi", await _until(func() -> bool: return _boss.phase == 2 and _state.weather_id == BossArena.STORM, 9.0))
	_world.set_weather(&"fog")
	await _wait(0.1)
	_check("thời tiết khác chen vào thì bị gạt ra", _state.weather_id == BossArena.STORM and _arena._old_weather == &"fog")
	await _idle()
	_boss.vitals.health = _boss.def.max_health * 0.34
	_punch(_boss.def.max_health * 0.02)
	_check("33%: tim lộ, gọi draugr", await _until(func() -> bool: return _boss.phase == 3 and _boss.view._heart != null, 9.0))
	_check("hai hoặc ba con", _arena._minions.size() in [2, 3], _arena._minions.size())
	await _idle()
	var was := _boss.vitals.health
	_punch(10.0)
	_check("tim lộ thì đau hơn", was - _boss.vitals.health > 11.0)


func _test_magic_hits_giant() -> void:
	await _idle()
	for foe in _arena._minions:
		if is_instance_valid(foe):
			foe.dismiss()
	for pitch: float in [-4.0, 16.0]:
		for slot in 2:
			await _idle()
			_stand(9.0)
			_look_at_boss()
			_intent.look_pitch = deg_to_rad(pitch)
			await _wait(0.1)
			_boss.vitals.health = _boss.def.max_health * 0.3
			var was := _boss.vitals.health
			_player.caster._cooldowns.fill(0.0)
			_player.caster.try_cast(slot)
			await _until(func() -> bool: return _boss.vitals.health < was - 5.0, 1.6)
			_check("%s ngắm %.0f độ trúng thân" % [_player.caster.slots[slot].display_name, pitch], _boss.vitals.health < was - 5.0, "%.0f" % (was - _boss.vitals.health))
	_intent.look_pitch = 0.0


func _test_leave() -> void:
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	var home := _player.global_position
	_player.global_position = _arena.global_position + Vector3(BossArena.RADIUS + 30.0, 0, 0)
	_check("bỏ đi thì trận huỷ", await _until(func() -> bool: return not _arena.is_active(), 1.0) and _ended == [false])
	_check("vách hạ, trời trả lại", not _arena._wall.is_up() and _state.weather_id == &"fog", _state.weather_id)
	_check("không còn gì gây hại", not _arena.hazards.is_busy() and _boss.mode == Jotunn.Mode.HIDDEN and not _boss.is_in_group(Combat.GROUP))
	_check("tế đàn trồi lại", await _until(func() -> bool: return _arena._altar.is_in_group(&"interactable"), 8.0))
	_player.global_position = home
	_player.process_mode = Node.PROCESS_MODE_INHERIT


func _test_victory() -> void:
	_arena.defeated.connect(func() -> void: _defeats += 1)
	_arena._altar.interact(_player)
	_check("gọi lại được từ đầu", await _until(func() -> bool: return _boss.is_fighting(), 10.0) and _boss.phase == 1 and _boss.health_ratio() == 1.0)
	await _idle()
	_punch(99999.0)
	_check("thắng", _ended == [false, true])
	_check("chết rồi thì không trúng đòn nữa", _punch(5.0) == HitInfo.Outcome.IGNORED)
	_check("trái tim bay tới người chơi", await _until(func() -> bool: return _defeats == 1, 20.0) and _gained.get(&"giant_heart", 0) == 1 and _player.state.count_of(&"giant_heart") == 1)
	_check("trời trả lại", _state.weather_id == &"fog", _state.weather_id)


func _test_learn() -> void:
	var caster := _player.caster
	_check("ban đầu bốn phép", caster.slots.size() == 4)
	caster.learn(GUNGNIR)
	caster.learn(GUNGNIR)
	_check("học vào ô 5, một lần", caster.slots.size() == 5 and caster.slots[4].id == GUNGNIR and _player.state.learned == [GUNGNIR] and _learned == [GUNGNIR])
	caster.learn(&"khong_co")
	_check("phép lạ bị bỏ qua", caster.slots.size() == 5)
	# Nạp file lưu: Main thay state trước Player.setup.
	var again: Player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	add_child(again)
	again.process_mode = Node.PROCESS_MODE_DISABLED
	var saved := _player.state.to_dict()
	saved["learned"] = ["fimbulvetr", "gungnir"]
	again.state = PlayerState.from_dict(saved, again.def)
	again.caster.tick(0.0)
	_check("nạp lại đúng thứ tự ô, không báo học mới", again.caster.slots.size() == 6 and again.caster.slots[4].id == FIMBULVETR and again.caster.slots[5].id == GUNGNIR and _learned.size() == 1)
	again.queue_free()
	caster.learn(FIMBULVETR)
	_check("đủ sáu ô", caster.slots.size() == 6 and caster.slots[5].id == FIMBULVETR)
	for slot in [4, 5]:
		_check("%s vừa bụng đói" % caster.slots[slot].display_name, caster.slots[slot].aether_cost <= _player.def.max_aether)


func _test_gungnir() -> void:
	var foe := await _foe(9.0)
	_check("niệm được", _player.caster.try_cast(4))
	var was: float = foe.vitals.health
	await _until(func() -> bool: return not _player.caster.is_casting(), 2.0)
	_check("có báo trước rồi mới cắm", foe.vitals.health == was)
	await _wait(0.8)
	_check("giáo cắm trúng, rất đau", foe.vitals.health < was - 45.0, "%.0f" % (was - foe.vitals.health))
	foe.dismiss()


func _test_fimbulvetr() -> void:
	var foe := await _foe(4.0)
	var was: float = foe.vitals.health
	_check("niệm được", _player.caster.try_cast(5))
	await _until(func() -> bool: return not _player.caster.is_casting(), 2.0)
	await _wait(0.2)
	_check("trúng và đông cứng", foe.vitals.health < was and foe.vitals.status.has(&"frozen") and foe.vitals.status.has(&"chilled") and foe.tempo == 0.0)
	await _wait(3.2)
	_check("hết đông cứng còn tê cóng", not foe.vitals.status.has(&"frozen") and foe.vitals.status.has(&"chilled"))
	_check("không hại người niệm", not _player.state.status.has(&"frozen"))
	foe.dismiss()


func _foe(meters: float) -> Creature:
	_heal()
	_player.global_position = _arena.global_position + Vector3(0, 0.05, 14)
	_intent = PlayerIntent.new()
	_intent.look_pitch = deg_to_rad(-3)
	await _wait(0.3)
	var foe := _creatures.spawn_quiet(&"draugr", _player.global_position + Vector3(0, 0, -meters))
	await _wait(0.1)
	_heal()
	return foe
