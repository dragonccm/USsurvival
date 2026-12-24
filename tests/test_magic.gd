extends SceneTree
## Test phép và trại với sàn, tường và bia tập đơn giản; người niệm là Player thật.
## tools/dev/gd.sh -s res://tests/test_magic.gd

const SPEED := 4.0
const TICKS := 60
const LIGHTNING := 0
const FIREBALL := 1
const WARD := 2
const WOLF := 3
const SEEDS: Array[int] = [1337, 1, 7, 42, 99, 2024, 31415, 8]

var _failures := 0
# Nạp lúc chạy: các lớp này dùng autoload, mà autoload chưa có khi file test được biên dịch.
var _particles: GDScript
var _lamps: GDScript
var _site: GDScript
var _stage: Node3D
var _player: CharacterBody3D
var _caster: Node
var _intent: PlayerIntent
var _casts: Array[StringName] = []
var _notices: Array[String] = []


## Thế giới giả cho bếp và phép: chỉ có mưa.
class RainStub extends Node:
	var amount := 0.0
	func rain() -> float:
		return amount


## Bầy sinh vật giả: ghi lại lời gọi, không cần model.
class SpiritStub extends Node3D:
	var summoner: Node3D
	var alive := true
	func is_alive() -> bool:
		return alive
	func dismiss() -> void:
		alive = false


class CreaturesStub extends Node3D:
	var spawned: Array[SpiritStub] = []
	var last_id: StringName
	var last_life := 0.0
	func spawn(id: StringName, at: Vector3, summoner: Node3D = null, lifetime := 0.0) -> Node3D:
		var spirit := SpiritStub.new()
		spirit.summoner = summoner
		add_child(spirit)
		spirit.global_position = at
		spawned.append(spirit)
		last_id = id
		last_life = lifetime
		return spirit


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	# Nhanh gấp bốn đồng hồ thật mà mỗi bước vật lý vẫn đúng 1/60 giây.
	Engine.time_scale = SPEED
	Engine.physics_ticks_per_second = int(TICKS * SPEED)
	Engine.max_physics_steps_per_frame = 16
	_particles = load("res://src/magic/vfx/vfx_particles.gd")
	_lamps = load("res://src/magic/vfx/vfx_lights.gd")
	_site = load("res://src/camp/camp_site.gd")
	var events := root.get_node("Events")
	events.spell_cast.connect(func(_who: Node3D, spell: SpellDef) -> void: _casts.append(spell.id))
	events.notice.connect(func(text: String) -> void: _notices.append(text))
	for test: Callable in [
		_test_costs, _test_aether, _test_timing, _test_interrupt, _test_chain, _test_chain_miss, _test_wet,
		_test_lightning_wall, _test_fireball, _test_fireball_wall, _test_far_hill, _test_ward, _test_summon, _test_remote,
		_test_pool, _test_lights, _test_hearth, _test_camp_sites, _test_camp,
	]:
		print("\n", test.get_method())
		await test.call()
	print("\n%s (%d lỗi)" % ["ĐẠT" if _failures == 0 else "HỎNG", _failures])
	quit(1 if _failures > 0 else 0)


# --- Sân khấu ---

func _reset(remote := false) -> void:
	if _stage:
		_stage.queue_free()
		await process_frame
	_stage = Node3D.new()
	root.add_child(_stage)
	_box(Vector3(0, -0.5, 0), Vector3(120, 1, 120))
	_player = load("res://scenes/player.tscn").instantiate()
	_player.is_local = not remote
	_intent = PlayerIntent.new()
	_player.intent_source = func() -> PlayerIntent: return _intent
	_stage.add_child(_player)
	_caster = _player.caster
	_casts.clear()
	_notices.clear()
	await _seconds(0.15)
	_player.state.aether = _player.state.max_aether()


func _box(at: Vector3, size: Vector3, layer := 1) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	body.position = at
	_stage.add_child(body)
	return body


func _foe(at: Vector3) -> Node3D:
	var foe: Node3D = load("res://src/magic/dev/dev_foe.gd").new()
	foe.position = at
	foe.immortal = true
	_stage.add_child(foe)
	return foe


func _seconds(time: float) -> void:
	for i in ceili(time * TICKS):
		await physics_frame


## Đủ Aether, hết hồi chiêu, niệm rồi đợi phép bật ra.
func _cast(slot: int, settle := 0.1) -> bool:
	_player.state.aether = 100.0
	_caster._cooldowns.fill(0.0)
	var ok: bool = _caster.try_cast(slot)
	await _seconds(_caster.slots[slot].cast_time + settle)
	return ok


func _check(what: String, ok: bool, detail: Variant = "") -> void:
	print("  ", "ok   " if ok else "FAIL ", what, " " if str(detail) != "" else "", detail)
	if not ok:
		_failures += 1


func _near(what: String, value: float, want: float, tolerance := 0.01) -> void:
	_check(what, absf(value - want) <= tolerance, "%.3f (muốn %.3f)" % [value, want])


# --- Phép ---

## Bụng đói tung được 1-2 phép; một bữa có rượu mật ong thì 4-5 phép (tính theo giá trung bình).
func _test_costs() -> void:
	await _reset()
	var total := 0.0
	var base: float = _player.state.max_aether()
	for spell: SpellDef in _caster.slots:
		total += spell.aether_cost
		_check("bụng đói tung được " + spell.display_name, base >= spell.aether_cost and base < spell.aether_cost * 3.0)
	for id: StringName in [&"meat", &"mead", &"soup"]:
		_player.state.add_to_satchel(id)
		_player.state.eat(id)
	var casts: float = _player.state.max_aether() / (total / 4.0)
	_check("no bụng có rượu: 4-5 phép", casts >= 4.0 and casts < 6.0, "%.1f" % casts)


func _test_aether() -> void:
	await _reset()
	var spell: SpellDef = _caster.slots[LIGHTNING]
	_player.state.aether = spell.aether_cost - 0.5
	_check("thiếu Aether thì từ chối", not _caster.try_cast(LIGHTNING))
	_near("không trừ gì khi từ chối", _player.state.aether, spell.aether_cost - 0.5)
	_check("có báo ngắn", _notices.size() == 1 and _notices[0] == "Không đủ Aether", _notices)
	_player.state.aether = 25.0
	_check("đủ thì niệm", _caster.try_cast(LIGHTNING) and _caster.is_casting())
	_near("trừ đúng giá ngay lúc bấm", _player.state.aether, 25.0 - spell.aether_cost)
	_check("đang niệm không niệm chồng", not _caster.try_cast(WARD))
	_check("ô phép sai bị bỏ qua", not _caster.try_cast(9) and not _caster.try_cast(-1))


func _test_timing() -> void:
	await _reset()
	var spell: SpellDef = _caster.slots[LIGHTNING]
	_player.process_mode = Node.PROCESS_MODE_DISABLED # tự gõ nhịp để đo chính xác
	_caster.try_cast(LIGHTNING)
	_caster.tick(spell.cast_time - 0.02)
	_check("chưa tới giờ chưa bật ra", _casts.is_empty() and _caster.is_casting())
	_check("chưa bật ra chưa hồi chiêu", _caster.cooldown_left(LIGHTNING) == 0.0)
	_caster.tick(0.03)
	_check("đúng giờ thì bật ra một lần", _casts.size() == 1 and _casts[0] == &"chain_lightning", _casts)
	_near("hồi chiêu bắt đầu", _caster.cooldown_left(LIGHTNING), spell.cooldown)
	_player.state.aether = 100.0
	_check("đang hồi thì từ chối", not _caster.try_cast(LIGHTNING))
	_check("phép khác vẫn niệm được", _caster.try_cast(FIREBALL))
	_caster.interrupt()
	_caster.tick(spell.cooldown + 0.01)
	_check("hồi xong lại niệm được", _caster.cooldown_left(LIGHTNING) == 0.0 and _caster.try_cast(LIGHTNING))


func _test_interrupt() -> void:
	await _reset()
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_player.state.aether = 28.0
	_caster.try_cast(WARD)
	_caster.tick(0.2)
	_caster.interrupt()
	_near("ngắt trước khi bật ra thì hoàn Aether", _player.state.aether, 28.0)
	_check("không hồi chiêu, không bật phép", _caster.cooldown_left(WARD) == 0.0 and _casts.is_empty() and _player.state.ward == 0.0)
	_caster.try_cast(WARD)
	_caster.tick(1.0)
	_caster.interrupt()
	_near("ngắt sau khi bật ra thì không hoàn", _player.state.aether, 28.0 - _caster.slots[WARD].aether_cost)


func _test_chain() -> void:
	await _reset()
	var spell: SpellDef = _caster.slots[LIGHTNING]
	var foes: Array[Node3D] = []
	for i in 6: # nhiều hơn số lần nảy cho phép
		foes.append(_foe(Vector3(0.0 if i % 2 == 0 else 2.0, 0, -7 - i * 3.0)))
	var far := _foe(Vector3(40, 0, -10))
	await _cast(LIGHTNING)
	var expected: float = spell.damage[&"lightning"]
	for i in spell.count + 1:
		_check("mục tiêu %d trúng đúng một lần" % i, foes[i].taken.size() == 1, foes[i].taken.size())
		if foes[i].amounts.size() > 0:
			_near("sát thương lần nảy %d" % i, foes[i].amounts[0], expected)
		expected *= spell.falloff
	_check("hết số lần nảy thì dừng", foes[spell.count + 1].taken.is_empty())
	_check("quá xa thì không nảy tới", far.taken.is_empty())
	_check("không phá số liệu gốc", is_equal_approx(spell.damage[&"lightning"], 24.0))


func _test_chain_miss() -> void:
	await _reset()
	var vfx: Node3D = _caster.vfx
	await _cast(LIGHTNING, 0.02)
	_check("không có mục tiêu vẫn bật ra", _casts.size() == 1)
	_check("vẫn thấy tia sét", vfx.bolts.active_count(vfx.clock) > 0, vfx.bolts.active_count(vfx.clock))


func _test_wet() -> void:
	await _reset()
	var spell: SpellDef = _caster.slots[LIGHTNING]
	var rain := RainStub.new()
	_stage.add_child(rain)
	_caster.world = rain
	var foe := _foe(Vector3(0, 0, -8))
	await _cast(LIGHTNING)
	rain.amount = 1.0
	await _cast(LIGHTNING)
	_box(Vector3(0, 4, -8), Vector3(4, 0.2, 4))
	await _seconds(0.05)
	await _cast(LIGHTNING)
	_near("trời khô: sát thương gốc", foe.amounts[0], 24.0)
	_near("dưới mưa: đau hơn", foe.amounts[1], 24.0 * spell.wet_bonus)
	_near("dưới mái: như trời khô", foe.amounts[2], 24.0)


func _test_lightning_wall() -> void:
	await _reset()
	var hidden := _foe(Vector3(0, 0, -10))
	_box(Vector3(0, 2, -6), Vector3(6, 5, 0.4))
	await _seconds(0.05)
	await _cast(LIGHTNING)
	_check("tường chặn mục tiêu đầu", hidden.taken.is_empty())
	var open := _foe(Vector3(0, 0, -4))
	await _seconds(0.05)
	await _cast(LIGHTNING)
	_check("trúng kẻ trước tường", open.taken.size() == 1)
	_check("không nảy xuyên tường", hidden.taken.is_empty())


func _test_fireball() -> void:
	await _reset()
	var spell: SpellDef = _caster.slots[FIREBALL]
	var direct := _foe(Vector3(0, 0, -12))
	var beside := _foe(Vector3(2.2, 0, -12))
	var outside := _foe(Vector3(spell.power + 2.5, 0, -12))
	var friend := _foe(Vector3(-1.5, 0, -12))
	friend.faction = Combat.PLAYERS
	await _cast(FIREBALL, 0.8)
	_check("trúng trực tiếp một lần", direct.taken.size() == 1)
	_near("trúng trực tiếp ăn đủ sát thương", direct.amounts[0] if direct.amounts else 0.0, spell.damage[&"fire"])
	_check("kẻ bên cạnh bị văng, đau ít hơn", beside.amounts.size() == 1 and beside.amounts[0] < direct.amounts[0]
			and beside.amounts[0] > direct.amounts[0] * spell.edge_damage, beside.amounts)
	_check("ngoài bán kính nổ không sao", outside.taken.is_empty())
	_check("không hại đồng đội", friend.taken.is_empty())
	_check("gây cháy", direct.status.has(&"burning") and beside.status.has(&"burning"))
	_check("đẩy ra khỏi tâm nổ", direct.taken[0].knockback > 0.0)


func _test_fireball_wall() -> void:
	await _reset()
	var hidden := _foe(Vector3(0, 0, -9))
	_box(Vector3(0, 2, -7.5), Vector3(10, 6, 0.1)) # mỏng hơn quãng bay của một tick
	await _seconds(0.05)
	await _cast(FIREBALL, 0.6)
	_check("tường mỏng chặn cả đạn lẫn vụ nổ", hidden.taken.is_empty(), hidden.taken.size())
	_check("đạn đã trở về kho", not _caster.find_children("*", "Node3D", false, false).any(
			func(n: Node) -> bool: return n.has_method(&"is_flying") and n.is_flying()))


## Xa người chơi thì đồi không có va chạm; chỉ còn hàm độ cao để biết.
class HillStub extends Node:
	func height_at(_x: float, z: float) -> float:
		return 6.0 if z < -14.0 and z > -18.0 else 0.0
	func water_height_at(_x: float, _z: float) -> float:
		return -INF


func _test_far_hill() -> void:
	await _reset()
	var hill := HillStub.new()
	_stage.add_child(hill)
	_player._world = hill
	var hidden := _foe(Vector3(0, 0, -19.5))
	await _cast(FIREBALL, 1.5)
	_check("đồi xa chặn cầu lửa", hidden.taken.is_empty(), hidden.taken.size())
	await _cast(LIGHTNING, 0.3)
	_check("đồi xa chặn sét", hidden.taken.is_empty(), hidden.taken.size())


func _test_ward() -> void:
	await _reset()
	var spell: SpellDef = _caster.slots[WARD]
	var near := _foe(Vector3(3, 0, 0))
	var far := _foe(Vector3(spell.reach + 4.0, 0, 0))
	for ally: Node3D in [near, far]:
		ally.faction = Combat.PLAYERS
		ally.state = PlayerState.new(_player.def)
	await _cast(WARD, 0.02)
	_near("người niệm có khiên", _player.state.ward, spell.power)
	_near("có thời hạn", _player.state.ward_time, spell.duration, 0.2)
	_near("đồng đội gần có khiên", near.state.ward, spell.power)
	_near("đồng đội xa thì không", far.state.ward, 0.0)
	var before: float = _player.state.health
	_player.take_hit(HitInfo.create(null, Combat.UNDEAD, {&"slash": 25.0}))
	_near("khiên chịu thay máu", _player.state.health, before, 0.05)
	_near("khiên hao đúng lượng", _player.state.ward, spell.power - 25.0)
	await _cast(WARD, 0.02)
	_near("niệm lại thì thay khiên, không cộng dồn", _player.state.ward, spell.power)


func _test_summon() -> void:
	await _reset()
	_player.state.aether = 100.0
	_check("chưa có Creatures thì từ chối", not _caster.try_cast(WOLF))
	_near("không mất Aether", _player.state.aether, 100.0)
	var pack := CreaturesStub.new()
	_stage.add_child(pack)
	_caster.creatures = pack
	await _cast(WOLF)
	var spell: SpellDef = _caster.slots[WOLF]
	_check("gọi đúng loài và thời hạn", pack.last_id == &"ice_wolf" and pack.last_life == spell.duration)
	_check("một con, của người niệm", pack.spawned.size() == 1 and pack.spawned[0].summoner == _player)
	_near("đứng trên mặt đất", pack.spawned[0].global_position.y, 0.0, 0.05)
	await _cast(WOLF)
	_check("gọi lại thì con cũ tan", pack.spawned.size() == 2 and not pack.spawned[0].alive and pack.spawned[1].alive)
	var walls: Array[StaticBody3D] = []
	for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var size := Vector3(4, 4, 0.3) if side.x == 0.0 else Vector3(0.3, 4, 4)
		walls.append(_box(side * 1.4 + Vector3.UP * 2, size))
	await _seconds(0.05)
	_player.state.aether = 60.0
	_caster._cooldowns.fill(0.0)
	_check("không có chỗ đứng thì từ chối, không mất gì", not _caster.try_cast(WOLF) and _player.state.aether >= 60.0)
	_check("con đang có vẫn còn", pack.spawned[1].alive)


func _test_remote() -> void:
	await _reset(true)
	var foe := _foe(Vector3(0, 0, -9))
	_check("không có camera", _player.find_children("*", "Camera3D", true, false).is_empty())
	await _cast(LIGHTNING)
	await _cast(FIREBALL, 0.7)
	_check("người ở máy khác vẫn tung được phép", foe.taken.size() == 2, foe.taken.size())
	_player.state.aether = 0.0
	_caster._cooldowns.fill(0.0)
	_caster.try_cast(LIGHTNING)
	_check("không hiện thông báo của người khác", _notices.is_empty(), _notices)


# --- Kho hiệu ứng ---

func _test_pool() -> void:
	await _reset()
	var vfx: Node3D = _caster.vfx
	await _seconds(0.5)
	var nodes := vfx.get_child_count()
	for i in 4:
		_foe(Vector3(i - 1.5, 0, -8 - i))
	var peak_lights := 0
	for i in 10:
		await _cast([LIGHTNING, FIREBALL, WARD][i % 3], 0.0)
		for k in 40:
			vfx.burst(ParticleStyle.new(), 10, Vector3.UP, Vector3.ZERO, 2.0)
		peak_lights = maxi(peak_lights, vfx.lights.active_count())
		_check("hạt trong giới hạn", vfx.particles.active_count(vfx.clock) <= _particles.CAPACITY)
	_check("đèn trong giới hạn", peak_lights <= _lamps.CAPACITY, peak_lights)
	_check("không sinh node mới khi chơi", vfx.get_child_count() == nodes, "%d -> %d" % [nodes, vfx.get_child_count()])
	await _seconds(5.0)
	_check("mọi thứ trở về kho", vfx.active_count() == 0, vfx.active_count())
	_check("kho trống thì ngừng vẽ", not vfx.particles.visible and not vfx.bolts.visible)


func _test_lights() -> void:
	var pool: Node3D = _lamps.new()
	root.add_child(pool)
	var hearth: RefCounted = pool.hold(Vector3.ZERO, Color.WHITE, 1.0, 5.0, _lamps.Priority.HEARTH)
	var trail: RefCounted = pool.hold(Vector3.ZERO, Color.WHITE, 1.0, 5.0, _lamps.Priority.TRAIL)
	for i in 30:
		pool.flash(Vector3.ZERO, Color.WHITE, 1.0, 5.0, 0.3, _lamps.Priority.BLAST)
	_check("không quá tám đèn", pool.active_count() == _lamps.CAPACITY)
	_check("bếp không bao giờ mất đèn", hearth.slot >= 0)
	_check("đèn phụ nhường chỗ", trail.slot < 0)
	pool.update(0.4)
	pool.update(0.01)
	_check("rảnh thì đèn phụ được trả chỗ", trail.slot >= 0 and pool.active_count() == 2, pool.active_count())
	trail.release()
	hearth.release()
	pool.update(0.01)
	_check("trả hết", pool.active_count() == 0 and pool.waiting_count() == 0)
	pool.queue_free()


# --- Trại ---

func _test_hearth() -> void:
	await _reset()
	var rain := RainStub.new()
	_stage.add_child(rain)
	var hearth: Node3D = load("res://src/camp/hearth.gd").new(rain)
	hearth.position = Vector3(5, 0, 5)
	_stage.add_child(hearth)
	await _seconds(0.6)
	_check("ban đầu cháy, đúng nhóm", hearth.is_lit() and hearth.is_in_group(&"hearth") and hearth.is_in_group(&"interactable"))
	rain.amount = 1.0
	await _seconds(6.0)
	_check("mưa không mái thì tắt", not hearth.is_lit())
	hearth.interact(_player)
	_check("đang mưa không nhóm được, có báo", not hearth.is_lit() and _notices.size() == 1, _notices)
	rain.amount = 0.0
	_check("lời nhắc nhóm lửa", hearth.interact_prompt() == "Nhóm lửa")
	hearth.interact(_player)
	_check("tạnh mưa thì nhóm lại được", hearth.is_lit())
	_box(Vector3(5, 3, 5), Vector3(4, 0.2, 4))
	await _seconds(0.05)
	rain.amount = 1.0
	await _seconds(6.0)
	_check("có mái thì mưa không tắt", hearth.is_lit())


func _test_camp_sites() -> void:
	for world_seed in SEEDS:
		var generator := IslandGenerator.new(world_seed)
		var start := Time.get_ticks_usec()
		var site: Dictionary = _site.find(generator)
		var cost := (Time.get_ticks_usec() - start) / 1000.0
		var at: Vector3 = site.at
		if not at.is_finite():
			_check("seed %d có chỗ dựng trại" % world_seed, false)
			continue
		var spawn := generator.spawn_point()
		var offset := Vector2(at.x - spawn.x, at.z - spawn.z)
		var low := INF
		var high := -INF
		for i in 24:
			var p := Vector2(at.x, at.z) + Vector2.from_angle(i * TAU / 24.0) * 3.4 * (1.0 if i % 2 else 0.5)
			var h := generator.surface_height(p.x, p.y)
			low = minf(low, h)
			high = maxf(high, h)
		var aside := absf(offset.dot(IslandGenerator.TREE_DIR.orthogonal()))
		var ruin := Vector2(at.x, at.z).distance_to(generator.ruin_center)
		_check("seed %d" % world_seed, offset.length() >= 12.0 and offset.length() <= 22.0 and low > 1.5 and high - low < 1.0
				and aside > 8.0 and ruin > 20.0 and _site.find(generator).at == at,
				"cách %.1f m, chênh %.2f m, thấp nhất %.1f, lệch tầm nhìn %.1f, cách đền %.1f, %.0f ms" % [
				offset.length(), high - low, low, aside, ruin, cost])


## Dựng trại thật trên một mặt đất phẳng đúng độ cao, rồi dò xem có vào được và có mái không.
func _test_camp() -> void:
	await _reset()
	var ground: Node = load("res://src/magic/dev/dev_ground.gd").new(1337)
	_stage.add_child(ground)
	var camp: Node3D = load("res://src/camp/camp.gd").new()
	_stage.add_child(camp)
	camp.setup(ground)
	await _seconds(0.1)
	_check("bếp nằm dưới mái lều", camp.hearth.is_roofed())
	var foods := camp.get_children().filter(func(n: Node) -> bool: return n.has_method(&"interact") and "food" in n)
	var on_table := foods.filter(func(n: Node3D) -> bool: return camp.to_local(n.global_position).y > 0.7)
	_check("bốn món ăn, hai món nằm trên mặt bàn", foods.size() == 4 and on_table.size() == 2, "%d/%d" % [on_table.size(), foods.size()])
	var kinds := {}
	for prop: Node in get_nodes_in_group(&"comfort"):
		kinds[prop.comfort_kind] = prop.comfort_points
	_check("đủ ba loại đồ tiện nghi", kinds.size() == 3, kinds)
	var respawn: Vector3 = camp.respawn_point()
	_check("điểm hồi sinh cạnh bếp", respawn.distance_to(camp.hearth.global_position) < 3.0, "%.2f m" % respawn.distance_to(camp.hearth.global_position))
	_check("điểm hồi sinh không kẹt trong vật cản", _fits(respawn))
	var door: Vector3 = camp.global_transform * Vector3(-1.25, 0.1, -5.0)
	door.y = respawn.y
	_check("đi thẳng từ ngoài vào được", _walkable(door, respawn))


func _fits(at: Vector3) -> bool:
	return _query(at).is_empty()


func _walkable(from: Vector3, to: Vector3) -> bool:
	for i in 21:
		if not _fits(from.lerp(to, i / 20.0)):
			return false
	return true


func _query(at: Vector3) -> Array:
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.4 # bỏ phần chân: bậc thấp và gờ đất bước qua được
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform.origin = at + Vector3.UP * 1.1
	query.collision_mask = 1
	return _stage.get_world_3d().direct_space_state.intersect_shape(query)
