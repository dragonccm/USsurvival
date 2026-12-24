extends Node
## Thân của test_wildlife.gd. Tách riêng vì script chạy bằng -s được biên dịch trước autoload,
## nên không được nhắc tới lớp nào dùng Events; nạp muộn thì được dùng kiểu tĩnh.
## Test thú rừng trên đảo giả: đàn chạy, sói săn, thú rơi thịt, pool, trần số lượng, nước, chi phí.

const HASTE := 12 ## nhanh gấp mấy lần thời gian thực; mỗi tick vẫn đúng 1/60 giây

var _failed := 0
var _world: Node3D
var _state: WorldState
var _wild: Wildlife
var _dummy: DummyFighter


func _ready() -> void:
	Engine.physics_ticks_per_second = 60 * HASTE
	Engine.time_scale = HASTE
	Engine.max_physics_steps_per_frame = 40
	for test: Callable in [
		_test_models, _test_graze, _test_look_up, _test_herd_flee, _test_flee_wall, _test_no_floating, _test_water, _test_fox, _test_wolf_attack, _test_wolf_parry,
		_test_wolf_turns, _test_wolf_day, _test_wolf_sanctuary, _test_wolf_hunts_deer, _test_bull, _test_hits_and_drop,
		_test_undead_truce, _test_ally_truce, _test_corpse_stays, _test_no_swapping, _test_pool, _test_plan, _test_streaming, _test_return, _test_birds, _test_cost,
	]:
		print("\n", test.get_method())
		seed(7)
		await test.call()
		await _clean()
	print("\n%s (%d lỗi)" % ["ĐẠT" if _failed == 0 else "HỎNG", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _test_models() -> void:
	await _stage(Vector3(0, 2, 60))
	for id: StringName in [&"deer", &"stag", &"fox", &"wolf", &"bull"]:
		var animal: Animal = _wild.spawn_pack([id] as Array[StringName], Vector3(0, 2, 0)).leader()
		var anim: AnimationPlayer = animal.view._anim
		var missing: Array = ["idle", "idle_2", "eat", "low", "walk", "run", "jump", "hurt", "death"].filter(
			func(clip: String) -> bool: return not anim.has_animation(clip))
		_check("%s đủ clip %s" % [id, missing], missing.is_empty() and anim.get_animation_list().size() <= 11)
		_check("%s: vòng lặp đúng" % id, anim.get_animation(&"run").loop_mode == Animation.LOOP_LINEAR and anim.get_animation(&"death").loop_mode == Animation.LOOP_NONE)
		var gait: Dictionary = AnimalView._gaits[id]
		_check("%s: bước chân đo được (đi %.1f, chạy %.1f m/s)" % [id, gait.walk, gait.run], gait.walk > 0.2 and gait.run > gait.walk * 1.5)
		for attack in animal.def.attacks:
			_check("%s: clip đòn dài hơn hit_time" % id, anim.get_animation(attack.clip).length > attack.hit_time)


func _test_graze() -> void:
	await _stage(Vector3(0, 2, 60))
	var pack := _herd(Vector3(0, 2, 0))
	await _seconds(12.0)
	_check("yên ổn thì không chạy", pack.mood == AnimalPack.Mood.CALM)
	var widest := 0.0
	for animal in pack.members:
		widest = maxf(widest, animal.global_position.distance_to(pack.spot))
	_check("cả đàn quây quần (%.1f m)" % widest, widest < 16.0)
	_check("hươu đực dẫn đàn", pack.leader().def.id == &"stag")


func _test_look_up() -> void:
	await _stage(Vector3(0, 2, 10.0))
	var pack := _herd(Vector3(0, 2, 0))
	for animal in pack.members:
		animal.def = animal.def.duplicate()
		animal.def.patience = Vector2(90, 90)
	await _seconds(1.0)
	var watching := pack.members.filter(func(a: Animal) -> bool: return a.mind.state == &"watch")
	_check("người đứng gần: ngẩng nhìn, chưa chạy (%d con)" % watching.size(), watching.size() >= 1 and pack.mood == AnimalPack.Mood.CALM)


func _test_herd_flee() -> void:
	await _stage(Vector3(0, 2, 16))
	var pack := _herd(Vector3(0, 2, 0))
	await _seconds(0.5)
	_dummy.velocity = Vector3(0, 0, -7.5)
	await _until(func() -> bool: return pack.mood == AnimalPack.Mood.FLEE, 3.0)
	_check("người chạy tới thì cả đàn bỏ chạy", pack.mood == AnimalPack.Mood.FLEE)
	_dummy.velocity = Vector3.ZERO
	await _seconds(2.5)
	var slow := INF
	for animal in pack.members:
		slow = minf(slow, animal.motor.ground_speed())
	_check("con nào cũng chạy nhanh (%.1f m/s)" % slow, slow > 7.0)
	_check("chạy cùng hướng, không tản mác (%.1f m)" % _spread(pack), _spread(pack) < 13.0)
	await _until(func() -> bool: return pack.mood == AnimalPack.Mood.CALM, 15.0)
	var gap := pack.center().distance_to(_dummy.global_position)
	_check("đủ xa thì lắng xuống (%.0f m)" % gap, pack.mood == AnimalPack.Mood.CALM and gap > 30.0)
	await _seconds(3.0)
	_check("rồi lại ăn cỏ (%s)" % pack.leader().mind.state, pack.leader().mind.state in [&"graze", &"stroll"])


func _test_flee_wall() -> void:
	await _stage(Vector3(0, 2, 12))
	_world.add_wall(Vector3(0, 2, -9), Vector3(12, 4, 1.0))
	await _seconds(0.05)
	var pack := _herd(Vector3(0, 2, 0))
	pack.bolt(_dummy)
	await _seconds(6.0)
	var past := pack.members.filter(func(a: Animal) -> bool: return a.global_position.distance_to(_dummy.global_position) > 26.0)
	_check("vòng qua tường mà chạy (%d/%d)" % [past.size(), pack.members.size()], past.size() == pack.members.size())


## Đang đứng trên gò, tảng đá mà người chơi đi xa (hết va chạm) thì không được bước đi giữa trời.
func _test_no_floating() -> void:
	await _stage(Vector3(0, 2, 10))
	_world.add_wall(Vector3(0, 3, 0), Vector3(8, 6, 8))
	await _seconds(0.05)
	var animal: Animal = _wild.spawn_pack([&"stag"] as Array[StringName], Vector3(0, 2, 30)).leader()
	animal.global_position = Vector3(0, 6.05, 0)
	animal.motor._grounded = false
	animal.motor._body.velocity = Vector3.ZERO
	await _until(func() -> bool: return animal.is_on_floor(), 2.0)
	_check("đứng được trên đá khi ở gần (%.1f m)" % animal.global_position.y, animal.is_on_floor() and animal.global_position.y > 4.0)
	_dummy.global_position = Vector3(0, 2, 60)
	var worst := 0.0
	for i in 60 * 6:
		await get_tree().physics_frame
		if i > 30:
			worst = maxf(worst, animal.global_position.y - _wild.ground.height(animal.global_position.x, animal.global_position.z))
	_check("ra xa thì chân vẫn chạm đất (cao nhất %.2f m)" % worst, worst < 0.3)


func _test_water() -> void:
	await _stage(Vector3(62, 2, 0))
	var pack := _herd(Vector3(76, 2, 0))
	pack.bolt(_dummy)
	var lowest := INF
	for i in 60 * 8:
		await get_tree().physics_frame
		for animal in pack.members:
			lowest = minf(lowest, animal.global_position.y)
	_check("dồn ra biển vẫn không lội nước sâu (%.2f m)" % lowest, lowest > GroundMap.DEEP - 0.35)


func _test_fox() -> void:
	await _stage(Vector3(0, 2, 18))
	var pack: AnimalPack = _wild.spawn_pack([&"fox"] as Array[StringName], Vector3(0, 2, 0))
	var fox := pack.leader()
	var start := fox.flat_gap(_dummy)
	await _until(func() -> bool: return fox.flat_gap(_dummy) < start - 4.0, 8.0)
	_check("cáo tò mò lại gần (%.1f m)" % fox.flat_gap(_dummy), fox.flat_gap(_dummy) < start - 3.5)
	await _until(func() -> bool: return pack.mood == AnimalPack.Mood.FLEE, 14.0)
	_check("rồi phóng mất", pack.mood == AnimalPack.Mood.FLEE)
	await _seconds(4.0)
	_check("chạy xa (%.0f m)" % fox.flat_gap(_dummy), fox.flat_gap(_dummy) > 25.0)


func _test_wolf_attack() -> void:
	await _stage(Vector3(0, 2, 14), 23.0)
	var pack := _wolves(2, Vector3(0, 2, 0))
	await _until(func() -> bool: return pack.mood == AnimalPack.Mood.HUNT, 2.0)
	_check("đêm xuống sói săn người", pack.quarry == _dummy)
	await _until(func() -> bool: return pack.members.any(func(a: Animal) -> bool: return a.mind.state == &"attack"), 12.0)
	var biter: Animal = pack.members.filter(func(a: Animal) -> bool: return a.mind.state == &"attack")[0] if pack.members.any(func(a: Animal) -> bool: return a.mind.state == &"attack") else null
	_check("có con lao vào cắn", biter != null)
	if biter == null:
		return
	var t := 0.0
	while _dummy.hits.is_empty() and t < 1.5:
		await get_tree().physics_frame
		t += 1.0 / 60.0
	_check("trúng sau khi lấy đà đủ lâu để kịp đỡ (%.2f s)" % t, not _dummy.hits.is_empty() and t > 0.5 and t < 0.75)
	_check("đòn đỡ được, có choáng", not _dummy.hits.is_empty() and _dummy.hits[0].can_parry and _dummy.hits[0].stagger > 0.0)
	await _seconds(12.0)
	_check("tiếp tục cắn, không dồn dập (%d cú trong 12 s)" % _dummy.hits.size(), _dummy.hits.size() >= 3 and _dummy.hits.size() <= 9)


func _test_wolf_parry() -> void:
	await _stage(Vector3(0, 2, 8), 23.0)
	_dummy.answer = HitInfo.Outcome.PARRIED
	var pack := _wolves(1, Vector3(0, 2, 0))
	var wolf := pack.leader()
	await _until(func() -> bool: return wolf.is_staggered(), 14.0)
	_check("đỡ chuẩn thì sói choáng", wolf.is_staggered() and wolf.mind.state == &"stagger")
	var hits: int = _dummy.hits.size()
	await _seconds(wolf.def.stagger_time - 0.2)
	_check("đang choáng thì không cắn", _dummy.hits.size() == hits)
	await _seconds(0.6)
	_check("rồi săn tiếp (%s)" % wolf.mind.state, wolf.mind.state != &"stagger")


func _test_wolf_turns() -> void:
	await _stage(Vector3(0, 2, 8), 23.0)
	var pack := _wolves(3, Vector3(0, 2, 0))
	var most := 0
	var closest := INF
	var nose := INF
	for i in 60 * 15:
		await get_tree().physics_frame
		for a in pack.members:
			nose = minf(nose, a.flat_gap(_dummy))
		var biting := pack.members.filter(func(a: Animal) -> bool: return a.mind.state == &"attack")
		most = maxi(most, biting.size())
		if i > 120:
			for a in pack.members:
				for b in pack.members:
					if a != b:
						closest = minf(closest, a.global_position.distance_to(b.global_position))
	_check("mỗi lúc một con cắn (%d)" % most, most == 1)
	_check("cú vồ dừng trước người, không chui qua (%.2f m)" % nose, nose > 0.6)
	_check("cả bầy không chồng lên nhau (%.2f m)" % closest, closest > 0.45)


func _test_wolf_day() -> void:
	await _stage(Vector3(0, 2, 18), 12.0)
	var pack := _wolves(2, Vector3(0, 2, 0))
	await _seconds(3.0)
	_check("ban ngày không săn", pack.mood != AnimalPack.Mood.HUNT)
	pack.leader().take_hit(_blow(4.0))
	_check("bị đánh thì đánh trả cả ban ngày", pack.mood == AnimalPack.Mood.HUNT and pack.quarry == _dummy)
	pack.leader().take_hit(_blow(40.0))
	_check("gần chết thì bỏ chạy", pack.mood == AnimalPack.Mood.FLEE)


func _test_wolf_sanctuary() -> void:
	await _stage(Vector3(0, 2, 16), 23.0)
	var hearth := Node3D.new()
	var script := GDScript.new()
	script.source_code = "extends Node3D\nfunc is_lit() -> bool:\n\treturn true\n"
	script.reload()
	hearth.set_script(script)
	hearth.add_to_group(&"hearth")
	get_tree().root.add_child(hearth)
	hearth.global_position = _dummy.global_position
	var pack := _wolves(2, Vector3(0, 2, 0))
	await _seconds(6.0)
	_check("người ngồi cạnh bếp thì sói không tới", pack.mood != AnimalPack.Mood.HUNT and _dummy.hits.is_empty())
	hearth.queue_free()


func _test_wolf_hunts_deer() -> void:
	await _stage(Vector3(0, 2, 90), 23.0)
	var herd := _herd(Vector3(0, 2, 0))
	var pack := _wolves(3, Vector3(0, 2, 20))
	await _until(func() -> bool: return pack.mood == AnimalPack.Mood.HUNT, 3.0)
	_check("sói đuổi hươu", pack.quarry is Animal)
	_check("đàn hươu chạy", herd.mood == AnimalPack.Mood.FLEE)
	var before := _hurt_total(herd)
	await _until(func() -> bool: return pack.mood == AnimalPack.Mood.CALM, 25.0)
	_check("cuộc rượt có hồi kết (hươu mất %.0f máu)" % (_hurt_total(herd) - before), pack.mood != AnimalPack.Mood.HUNT)


func _test_bull() -> void:
	await _stage(Vector3(0, 2, 13))
	var pack: AnimalPack = _wild.spawn_pack([&"bull"] as Array[StringName], Vector3(0, 2, 0))
	var bull := pack.leader()
	await _seconds(4.0)
	_check("không gây sự trước", _dummy.hits.is_empty() and bull.mind.state in [&"graze", &"stroll", &"watch"])
	bull.take_hit(_blow(5.0))
	_check("bị đánh thì gằm đầu lấy đà", bull.mind.state == &"brace")
	await _until(func() -> bool: return bull.mind.state == &"charge", 4.0)
	_check("rồi lao tới", bull.mind.state == &"charge")
	await _until(func() -> bool: return not _dummy.hits.is_empty(), 5.0)
	var nearest := INF
	for i in 60:
		await get_tree().physics_frame
		nearest = minf(nearest, bull.flat_gap(_dummy))
	_check("không chui qua người (gần nhất %.2f m)" % nearest, nearest > 1.0)
	_check("húc trúng, đẩy văng, đỡ được", not _dummy.hits.is_empty() and _dummy.hits[0].knockback > 5.0 and _dummy.hits[0].can_parry)


func _test_hits_and_drop() -> void:
	await _stage(Vector3(0, 2, 3))
	var pack: AnimalPack = _wild.spawn_pack([&"stag"] as Array[StringName], Vector3(0, 2, 0))
	var stag := pack.leader()
	var events := [0]
	var count := func(_at: Vector3, _o: int, _amount: float, _t: Node3D) -> void: events[0] += 1
	Events.combat_hit.connect(count)
	_check("rìu và phép tìm thấy thú", stag in Combat.enemies_near(get_tree(), stag.aim_point(), 3.0, Combat.PLAYERS))
	_check("trúng đòn thì mất máu", stag.take_hit(_blow(10.0)) == HitInfo.Outcome.HURT and stag.vitals.health < stag.def.max_health)
	_check("đánh gục", stag.take_hit(_blow(500.0)) == HitInfo.Outcome.KILLED)
	_check("xác không ăn đòn nữa", stag.take_hit(_blow(5.0)) == HitInfo.Outcome.IGNORED)
	_check("mỗi cú báo một lần", events[0] == 2)
	Events.combat_hit.disconnect(count)
	await _seconds(0.2)
	var meat := get_tree().root.find_children("*", "Pickup", true, false).size() + get_tree().get_nodes_in_group(Interactor.GROUP).filter(func(n: Node) -> bool: return n is Pickup).size()
	_check("rơi thịt (%d)" % meat, meat >= 2)
	for node in get_tree().get_nodes_in_group(Interactor.GROUP):
		node.queue_free()
	await _seconds(stag.def.corpse_time + 4.0)
	_check("xác được dọn về pool", not stag.is_active() and _wild.active().is_empty())


## Quái và thú không săn nhau: bò đứng cạnh draugr mà cả hai yên ổn; thú đánh trước thì quái đánh trả.
func _test_undead_truce() -> void:
	await _stage(Vector3(0, 2, 55))
	var creatures := _creatures()
	var draugr: Node3D = creatures.spawn_quiet(&"draugr", Vector3(0, 2, 7))
	var pack: AnimalPack = _wild.spawn_pack([&"bull", &"bull"] as Array[StringName], Vector3(0, 2, 0))
	var hunted := [false]
	for i in 10 * 60:
		await get_tree().physics_frame
		hunted[0] = hunted[0] or draugr.senses.target is Animal
	_check("draugr không nhắm thú", not hunted[0])
	_check("không ai mất máu", draugr.vitals.health == draugr.def.max_health
		and pack.members.all(func(bull: Animal) -> bool: return bull.vitals.health == bull.def.max_health))
	draugr.take_hit(HitInfo.create(pack.leader(), pack.leader().faction, {&"blunt": 5.0}, 1.0))
	_check("bị thú đánh thì đánh trả", draugr.senses.target == pack.leader())
	creatures.queue_free()


## Sói băng triệu hồi để yên thú hiền, nhưng bảo vệ chủ khỏi con đang tấn công.
func _test_ally_truce() -> void:
	await _stage(Vector3(0, 2, 6))
	var creatures := _creatures()
	var ally: Node3D = creatures.spawn(&"ice_wolf", Vector3(1, 2, 7), _dummy, 60.0)
	var bull: Animal = _wild.spawn_pack([&"bull"] as Array[StringName], Vector3(0, 2, 0)).leader()
	var hunted := [false]
	for i in 6 * 60:
		await get_tree().physics_frame
		hunted[0] = hunted[0] or ally.senses.target is Animal
	_check("không cắn bò đang gặm cỏ", not hunted[0] and bull.vitals.health == bull.def.max_health)
	bull.global_position = _dummy.global_position + Vector3(0, 0.1, -6) # nó gặm cỏ đi xa thì ra khỏi tầm bảo vệ
	bull.take_hit(_blow(5.0))
	await _until(func() -> bool: return ally.senses.target == bull, 4.0)
	_check("bò húc chủ thì lao vào", ally.senses.target == bull)
	creatures.queue_free()


## Đánh gục sát người: xác nằm tại chỗ, không trôi theo lực tách đàn.
func _test_corpse_stays() -> void:
	for id: StringName in [&"deer", &"bull"]:
		await _stage(Vector3(0, 2, 1.15))
		var animal: Animal = _wild.spawn_pack([id] as Array[StringName], Vector3(0, 2, 0)).leader()
		animal.global_position = Vector3(0, animal.global_position.y, 0)
		await _ticks(12)
		animal.take_hit(_blow(900.0))
		await _seconds(1.0)
		var fell := animal.global_position
		await _seconds(6.0)
		_check("%s: xác trôi %.2f m" % [id, fell.distance_to(animal.global_position)], animal.killed and fell.distance_to(animal.global_position) < 0.2)
		await _clean()
	await _stage(Vector3(0, 2, 5))


## Hai bầy cùng cỡ xa không giành chỗ nhau liên tục khi đã đủ trần.
func _test_no_swapping() -> void:
	await _stage(Vector3(0, 2, 0))
	var herd: PackDef = load(Wildlife.PACK_PATH % "herd") if ResourceLoader.exists(Wildlife.PACK_PATH % "herd") else load(Wildlife.PACK_PATH % Wildlife.PACKS[0])
	_add_site(herd, Vector3(60, 2, 0), 5)
	_add_site(herd, Vector3(0, 2, -60), 4)
	_add_site(herd, Vector3(-104, 2, 0), 5)
	_add_site(herd, Vector3(0, 2, 104), 5)
	_wild._last_center = Vector3.INF # như vừa vào game: các bầy gần được đặt sẵn
	await _seconds(2.0)
	var changes := 0
	var before := _wild.sites.map(func(s: WildSite) -> bool: return s.pack != null)
	for i in 10 * 60:
		await get_tree().physics_frame
		var now := _wild.sites.map(func(s: WildSite) -> bool: return s.pack != null)
		if now != before:
			changes += 1
			before = now
	_check("bầy ở rìa không đổi chỗ liên tục (%d lần, %d con)" % [changes, _wild.active().size()], changes <= 2 and _wild.active().size() > 0)


func _creatures() -> Node3D:
	var creatures: Node3D = load("res://src/creatures/creatures.gd").new()
	get_tree().root.add_child(creatures)
	creatures.setup(_world, _state)
	creatures.set_focus(_dummy)
	return creatures


func _test_pool() -> void:
	await _stage(Vector3(0, 2, 60))
	for i in 4:
		await get_tree().process_frame
	var pack := _herd(Vector3(0, 2, 0))
	var first := pack.leader()
	first.take_hit(_blow(3.0))
	var nodes: int = _wild.get_child_count()
	for animal: Animal in pack.members.duplicate():
		_wild.recycle(animal)
	_check("cất đi thì rời nhóm chiến đấu", not first.is_in_group(Combat.GROUP) and not first.visible)
	var again := _herd(Vector3(10, 2, 0))
	_check("dùng lại, không dựng thêm", _wild.get_child_count() == nodes and first in again.members)
	_check("sạch dấu vết cũ", first.vitals.health == first.def.max_health and first.mind.state == &"graze" and first.view.position == Vector3.ZERO)


func _test_plan() -> void:
	var generator := IslandGenerator.new(1337)
	var a := _plan(generator, 1337)
	var b := _plan(generator, 1337)
	_check("cùng seed cùng chỗ ở (%d bầy)" % a.size(), a.size() == b.size() and range(a.size()).all(func(i: int) -> bool: return a[i].home == b[i].home and a[i].members == b[i].members))
	var kinds := {}
	for site: WildSite in a:
		kinds[site.def.id] = kinds.get(site.def.id, 0) + 1
	_check("đủ loại %s" % kinds, Wildlife.PACKS.all(func(id: String) -> bool: return kinds.has(StringName(id))))
	var spawn := generator.spawn_point()
	_check("không bầy nào ở trại hay tàn tích", a.all(func(s: WildSite) -> bool:
		return s.home.distance_to(spawn) > 45.0 and Vector2(s.home.x, s.home.z).distance_to(generator.ruin_center) > 39.0))
	_check("ở trên cạn", a.all(func(s: WildSite) -> bool: return s.home.y > 1.4))
	_check("có đàn hươu gần điểm xuất phát", a.any(func(s: WildSite) -> bool: return s.def.id == &"deer_herd" and s.home.distance_to(spawn) < 90.0))
	_check("seed khác thì khác", _plan(IslandGenerator.new(5), 5)[0].home != a[0].home)


func _test_streaming() -> void:
	await _stage(Vector3(0, 2, 0))
	var def: PackDef = load("res://data/animals/packs/deer_herd.tres")
	for i in 9:
		_add_site(def, Vector3(-60.0, 2, -160.0 + i * 40.0), 5)
	await _seconds(1.5)
	_check("không vượt trần (%d)" % _wild.active().size(), _wild.active().size() > 0 and _wild.active().size() <= Wildlife.ACTIVE_LIMIT)
	var early: int = _wild.packs().size()
	# Đi chậm lại gần: bầy mới chỉ được hiện ngoài tầm nhìn.
	var nearest := INF
	var seen: Array = _wild.packs().duplicate()
	_dummy.velocity = Vector3(0, 0, 8.0)
	for i in 60 * 16:
		await get_tree().physics_frame
		for pack: AnimalPack in _wild.packs():
			if not seen.has(pack):
				seen.append(pack)
				nearest = minf(nearest, pack.home.distance_to(_dummy.global_position))
	_dummy.velocity = Vector3.ZERO
	_check("bầy mới hiện ngoài tầm nhìn (%.0f m, thêm %d)" % [nearest, seen.size() - early], seen.size() > early and nearest > 95.0)
	_check("vẫn trong trần", _wild.active().size() <= Wildlife.ACTIVE_LIMIT)


func _test_return() -> void:
	await _stage(Vector3(0, 2, 0))
	var site := _add_site(load("res://data/animals/packs/deer_herd.tres"), Vector3(0, 2, -50), 3)
	await _seconds(0.2)
	_check("bầy có mặt", site.pack != null and site.pack.members.size() == 3)
	site.pack.members[2].take_hit(_blow(999.0))
	_dummy.global_position = Vector3(0, 2, 200)
	await _seconds(1.0)
	_check("đi xa thì cất", site.pack == null and _wild.active().is_empty())
	_dummy.global_position = Vector3(0, 2, 0)
	await _seconds(0.3)
	_check("hôm đó thiếu một con", site.pack != null and site.pack.members.size() == 2)
	_dummy.global_position = Vector3(0, 2, 200)
	await _seconds(1.0)
	_state.day += 2
	_dummy.global_position = Vector3(0, 2, 0)
	await _seconds(0.3)
	_check("hôm sau lại đủ đàn", site.pack != null and site.pack.members.size() == 3)


func _test_birds() -> void:
	await _stage(Vector3(0, 2, 20))
	var birds: GroundBirds = _wild.ambient.songbirds
	birds.settle(0, Vector3(0, 2, 0))
	await _seconds(1.0)
	_check("chim đậu yên khi người ở xa", birds.phase_of(0) == GroundBirds.Phase.PECKING)
	_dummy.velocity = Vector3(0, 0, -5.0)
	await _until(func() -> bool: return birds.phase_of(0) == GroundBirds.Phase.FLYING, 5.0)
	_dummy.velocity = Vector3.ZERO
	_check("tới gần thì bay (cách %.1f m)" % _dummy.global_position.length(), birds.phase_of(0) == GroundBirds.Phase.FLYING)
	_wild.ambient.ravens.scatter = 0.0
	Events.combat_hit.emit(_dummy.global_position, HitInfo.Outcome.HURT, 1.0, _dummy)
	_check("tiếng đánh nhau làm đàn quạ tán loạn", _wild.ambient.ravens.scatter > 0.9)


func _test_cost() -> void:
	await _stage(Vector3(0, 2, 0), 23.0, true)
	_herd(Vector3(-18, 2, -10))
	_herd(Vector3(20, 2, -14))
	_wolves(3, Vector3(0, 2, 12))
	_wild.spawn_pack([&"bull", &"bull"] as Array[StringName], Vector3(-6, 2, -24))
	_wild.spawn_pack([&"fox"] as Array[StringName], Vector3(14, 2, 14))
	_check("đủ 14 con (%d)" % _wild.active().size(), _wild.active().size() == 14)
	var costs: Array[int] = []
	for i in 60 * 10:
		await get_tree().physics_frame
		costs.append(_wild.tick_usec)
	costs.sort()
	var mean: float = costs.reduce(func(x: int, y: int) -> int: return x + y, 0) / float(costs.size())
	print("  14 con cùng hoạt động: trung bình %.2f ms, giữa %.2f, p99 %.2f" % [mean / 1000.0, costs[costs.size() / 2] / 1000.0, costs[int(costs.size() * 0.99)] / 1000.0])
	print("  sự sống nền: %.2f ms mỗi khung" % (_wild.ambient.frame_usec / 1000.0))
	# Mục tiêu 1,0 ms trên máy rảnh; test.sh chạy nhiều tiến trình cùng lúc nên nới ra.
	_check("trong ngân sách", mean < 2500.0)


# --- Dụng cụ ---

func _stage(at: Vector3, hour := 12.0, hills := false) -> void:
	_world = load("res://src/creatures/dev/stub_world.gd").new(hills)
	get_tree().root.add_child(_world)
	_state = WorldState.new()
	_state.time_of_day = hour
	_dummy = DummyFighter.new()
	get_tree().root.add_child(_dummy)
	_dummy.global_position = at
	_wild = Wildlife.new()
	get_tree().root.add_child(_wild)
	_wild.setup(_world, _state)
	_wild._to_warm.clear()
	_wild.set_focus(_dummy)
	await _ticks(2)


func _clean() -> void:
	for node: Variant in [_wild, _dummy, _world]:
		if is_instance_valid(node):
			node.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _herd(at: Vector3) -> AnimalPack:
	return _wild.spawn_pack([&"stag", &"deer", &"deer", &"deer"] as Array[StringName], at)


func _wolves(count: int, at: Vector3) -> AnimalPack:
	var ids: Array[StringName] = []
	for i in count:
		ids.append(&"wolf")
	return _wild.spawn_pack(ids, at, true)


func _add_site(def: PackDef, at: Vector3, count: int) -> WildSite:
	var site := WildSite.new()
	site.index = _wild.sites.size()
	site.def = def
	site.home = at
	for i in count:
		site.members.append(&"stag" if i == 0 else &"deer")
	site.back_at.resize(count)
	site.back_at.fill(-1.0)
	_wild.sites.append(site)
	_wild._last_center = Vector3.INF
	return site


func _plan(generator: IslandGenerator, world_seed: int) -> Array[WildSite]:
	var shim := Node.new()
	var script := GDScript.new()
	script.source_code = "extends Node\nvar g: IslandGenerator\nfunc height_at(x: float, z: float) -> float:\n\treturn g.surface_height(x, z)\n"
	script.reload()
	shim.set_script(script)
	shim.g = generator
	var packs: Array[PackDef] = []
	for id in Wildlife.PACKS:
		packs.append(load(Wildlife.PACK_PATH % id) as PackDef)
	var ruin := Vector3(generator.ruin_center.x, generator.ruin_center.y, 40.0)
	var start := Time.get_ticks_msec()
	var sites := WildlifePlanner.plan(world_seed, generator.spawn_point(), GroundMap.new(shim), generator, packs, [ruin] as Array[Vector3])
	print("  rải %d bầy mất %d ms" % [sites.size(), Time.get_ticks_msec() - start])
	shim.free()
	return sites


func _spread(pack: AnimalPack) -> float:
	var center := pack.center()
	return pack.members.reduce(func(most: float, a: Animal) -> float: return maxf(most, a.global_position.distance_to(center)), 0.0)


func _hurt_total(pack: AnimalPack) -> float:
	return pack.members.reduce(func(sum: float, a: Animal) -> float: return sum + a.def.max_health - a.vitals.health, 0.0) \
		+ (pack.started - pack.members.size()) * 38.0


func _blow(damage: float) -> HitInfo:
	return HitInfo.create(_dummy, Combat.PLAYERS, {&"slash": damage}, 5.0)


func _until(done: Callable, limit: float) -> void:
	for i in int(limit * 60):
		if done.call():
			return
		await get_tree().physics_frame


func _seconds(seconds: float) -> void:
	await _ticks(int(round(seconds * 60)))


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(what: String, ok: bool) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		_failed += 1
