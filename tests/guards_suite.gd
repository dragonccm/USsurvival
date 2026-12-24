extends Node
## Thân của test_guards.gd: lưu game, nhân đôi vật liệu, đồ rơi, cây mọc lại, giường và vòng băng. Main thật, file lưu ở chỗ tạm.

const SEED := 1337

var _failed := 0
var _main: Node
var _save := ""


func _ready() -> void:
	_save = OS.get_temp_dir().path_join("norse_guards_test_%d.json" % OS.get_process_id())
	SaveGame.path = _save
	DevArgs.forced = {"save": _save, "seed": str(SEED)}
	seed(7)
	await _open()
	_test_shelf()
	await _test_dismantle()
	await _test_gather_refund()
	_test_regrow_guard()
	await _test_bed()
	await _test_chop_stance()
	await _test_loose()
	await _test_step_back()
	await _test_quit_while_waking()
	await _close()
	await _test_begin_anew()
	for tail: String in ["", ".bak", ".tmp", ".old", ".old2", ".old3", ".old4", ".old5"]:
		if FileAccess.file_exists(_save + tail):
			DirAccess.remove_absolute(_save + tail)
	print("\n%s (%d lỗi)" % ["ĐẠT" if _failed == 0 else "HỎNG", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _check(what: String, ok: bool, detail: Variant = "") -> void:
	print("  %s %s %s" % ["ok  " if ok else "FAIL", what, detail])
	_failed += int(not ok)


## Hai lần "saga mới" giữ cả hai bản cũ; bản lưu hỏng không đè lên bản dự phòng.
func _test_shelf() -> void:
	_main.state.day = 41
	_main.save()
	SaveGame.retire()
	_main.state.day = 42
	_main.save()
	SaveGame.retire()
	_check("hai saga cũ nằm riêng", _day(".old") == 41 and _day(".old2") == 42)
	_main.state.day = 1
	_main.save()
	_main.save()
	FileAccess.open(_save, FileAccess.WRITE).store_string("{hỏng")
	_main.save()
	_check("bản dự phòng tốt không bị bản hỏng đè", _day(".bak") == 1 and _day("") == 1)


func _day(tail: String) -> int:
	var json: Variant = JSON.parse_string(FileAccess.get_file_as_string(_save + tail))
	return int(json.world.day) if json is Dictionary else -1


func _flat() -> Vector3:
	return PilotBuild.find_spot(_main.world, _main.building, _main.world.spawn_point(), 0)


func _test_dismantle() -> void:
	var bag: PlayerState = _main.player.state
	bag.add_to_satchel(&"wood", 400)
	bag.add_to_satchel(&"stone", 400)
	var had := [bag.count_of(&"wood"), bag.count_of(&"stone")]
	var why: String = _main.building.try_build(&"foundation", _flat(), 0.0, bag)
	await get_tree().physics_frame
	var piece: Piece = _main.building.stability.pieces[0]
	_main.building.dismantle(piece, bag)
	_main.building.dismantle(piece, bag)
	_check("gỡ hai lần liền chỉ hoàn một lần", why == "" and had == [bag.count_of(&"wood"), bag.count_of(&"stone")], [why, had, bag.count_of(&"wood"), bag.count_of(&"stone")])


func _test_gather_refund() -> void:
	_main.state.saga.step = "gather"
	_main.state.saga.wood = 0
	_main.state.saga.stone = 0
	for i in 3:
		_main.building.try_build(&"foundation", _flat(), 0.0, _main.player.state)
		await get_tree().physics_frame
		_main.building.dismantle(_main.building.stability.pieces[0], _main.player.state)
	_check("dựng rồi gỡ không tính là thu hoạch", _main.state.saga.wood == 0 and _main.state.saga.stone == 0, [_main.state.saga.wood, _main.state.saga.stone])
	_main.state.saga.step = "volva"


func _test_regrow_guard() -> void:
	var at := _flat()
	var ledger := PlantLedger.new(_main.state)
	var key := WorldState.spot_key(at.x + 3.0, at.z)
	ledger.fell(key)
	_main.state.felled[key] = -10.0
	var coord: Vector2i = ledger.felled_chunks()[0]
	ledger.occupied = _main.building.is_settled
	_main.building.try_build(&"foundation", at, 0.0, _main.player.state)
	_check("cây không mọc lại cạnh nhà", not ledger.regrow(coord) and _main.state.felled.has(key))
	_main.building.dismantle(_main.building.stability.pieces[0], _main.player.state)
	_check("nhà gỡ rồi thì mọc lại", ledger.regrow(coord) and not _main.state.felled.has(key))


## Giường kê sát vách: không được thức dậy phía bên kia vách.
func _test_bed() -> void:
	var at := _flat()
	var bag: PlayerState = _main.player.state
	bag.add_to_satchel(&"wood", 400)
	bag.add_to_satchel(&"resin", 50)
	bag.add_to_satchel(&"bone", 50)
	PilotBuild.raise_house(_main.building, bag, at)
	for i in 3:
		await get_tree().physics_frame
	var walls: Array = _main.building.stability.pieces.filter(func(p: Piece) -> bool: return p.def.id == &"wall")
	var tried := 0
	var outside := 0
	for wall: Piece in walls:
		for yaw: float in [0.0, PI * 0.5]:
			for sunk: float in [0.42, 0.5, 0.6, 0.75, 1.0]:
				var inward := (at - wall.at.origin) * Vector3(1, 0, 1)
				inward = wall.at.basis.z * signf(wall.at.basis.z.dot(inward))
				var spot := wall.at.origin + inward * sunk
				if _main.building.try_build(&"bed", spot, yaw, bag) != "":
					continue
				await get_tree().physics_frame
				await get_tree().physics_frame
				var bed: Piece = _main.building.stability.pieces.back()
				var up: Vector3 = bed.prop.standing_spot()
				tried += 1
				outside += int((up - wall.at.origin).dot(inward) < 0.0)
				_main.building.dismantle(bed, bag)
				await get_tree().physics_frame
	_check("giường sát vách vẫn thức dậy trong nhà", tried > 0 and outside == 0, "%d chỗ kê, %d ra ngoài" % [tried, outside])


## Ba nhát rìu liền vào một thân cây: chân không được tiến sát vào vỏ cây.
func _test_chop_stance() -> void:
	var player: Player = _main.player
	var trunk: PlantSpot
	for spot: PlantSpot in _main.world.plants_near(player.global_position, 60.0):
		if HarvestRules.RULES.get(spot.id(), {}).get("kind") == HarvestRules.Kind.TREE and HarvestRules.blows(spot) >= 4:
			trunk = spot
			break
	_check("có cây to để thử", trunk != null)
	if trunk == null:
		return
	var side := Vector3.BACK * (HarvestRules.girth(trunk) + 1.3)
	var at := trunk.position + side
	at.y = _main.world.height_at(at.x, at.z) + 0.05
	await _go(at)
	player.state.stamina = player.state.max_stamina()
	var source := player.intent_source
	player.intent_source = func() -> PlayerIntent:
		var intent := PlayerIntent.new()
		intent.look_yaw = 0.0 # nhìn về -Z, tức về phía cây
		intent.attack = true
		return intent
	var closest := INF
	var swung := false
	for i in 150:
		await get_tree().physics_frame
		swung = swung or player.combat.combo.step == 2
		var gap := Vector2(trunk.position.x - player.global_position.x, trunk.position.z - player.global_position.z).length() - HarvestRules.girth(trunk)
		closest = minf(closest, gap)
	player.intent_source = source
	_check("đốn cây không dính vào thân", swung and closest > 0.85, "gần nhất %.2f m, đủ ba nhát %s" % [closest, swung])


## Đồ chưa nhặt còn nguyên sau khi mở lại; món ở trại đã nhặt thì không mọc lại.
func _test_loose() -> void:
	var far: Vector3 = _main.world.spawn_point() + Vector3(12, 0, 6)
	far.y = _main.world.height_at(far.x, far.z)
	Pickup.drop(_main, &"wood", far, 7)
	var meat: int = _main.player.state.count_of(&"meat")
	for pickup in _camp_food():
		if pickup.id == &"meat":
			pickup.interact(_main.player)
	await get_tree().process_frame
	_main.harvest._drops.append({"wait": 99.0, "id": &"stone", "count": 5, "at": far, "toss": Vector3.UP})
	_main.save()
	await _close()
	await _open()
	var found := {}
	for pickup: Pickup in get_tree().get_nodes_in_group(Pickup.LOOSE):
		found[pickup.id] = int(found.get(pickup.id, 0)) + pickup.count
	_check("gỗ và đá trên đất còn nguyên", found.get(&"wood") == 7 and found.get(&"stone") == 5, found)
	_check("trại không phát lại món đã nhặt", _camp_food().size() == Camp.FOOD.size() - 1 and _main.player.state.count_of(&"meat") == meat + 1, _camp_food().size())


func _camp_food() -> Array:
	return _main.camp.get_children().filter(func(n: Node) -> bool: return n is Pickup and not n.is_queued_for_deletion())


## Gọi boss rồi lùi ra ngoài: trận phải huỷ chứ không nhốt người chơi bên ngoài tường băng.
func _test_step_back() -> void:
	var arena: BossArena = _main.arena
	var player: Player = _main.player
	await _go(arena.global_position + Vector3(0, 1, 12))
	arena.summon()
	var edge := arena.global_position + Vector3(0, 0, 23.5)
	edge.y = _main.world.height_at(edge.x, edge.z) + 0.3
	player.global_position = edge
	for i in 60 * 5:
		await get_tree().physics_frame
		player.global_position = edge
		player.velocity = Vector3.ZERO
	_check("lùi khỏi vòng thì boss chìm lại", arena.stage == BossArena.Stage.QUIET and arena.boss.mode == Jotunn.Mode.HIDDEN, arena.stage)
	_check("trời trở lại như cũ", _main.state.weather_id != &"fimbul", _main.state.weather_id)


## "Saga mới" nạp lại cả cảnh ngay giữa nhát rìu: từng làm game sập hẳn.
func _test_begin_anew() -> void:
	get_tree().change_scene_to_file("res://scenes/main.tscn")
	for i in 3:
		await _scene_ready()
		_main = get_tree().current_scene
		var intent := PlayerIntent.new()
		intent.attack = true
		_main.player.state.stamina = 100.0
		_main.player.intent_source = func() -> PlayerIntent: return intent
		for frame in 12 + i * 4:
			await get_tree().physics_frame
		_main.begin_anew()
		await get_tree().process_frame
		await get_tree().process_frame
	await _scene_ready()
	_check("bắt đầu saga mới giữa nhát rìu không sập", true)
	Vfx.renew()
	get_tree().unload_current_scene()
	await get_tree().process_frame


func _scene_ready() -> void:
	while get_tree().current_scene == null or not get_tree().current_scene.is_node_ready() or get_tree().current_scene.player.process_mode == Node.PROCESS_MODE_DISABLED:
		await get_tree().process_frame


## Thoát đúng lúc đất ở nhà còn đang nạp.
func _test_quit_while_waking() -> void:
	_main.player.process_mode = Node.PROCESS_MODE_DISABLED
	_main.player.state.add_to_satchel(&"bone", 77)
	_main.save()
	var json: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_save))
	_check("vẫn lưu khi đang chờ hồi sinh", int(json.player.satchel.get("bone", 0)) >= 77)
	_main.player.process_mode = Node.PROCESS_MODE_INHERIT


func _go(at: Vector3) -> void:
	_main.player.global_position = at
	_main.world.set_focus(_main.player)
	_main.player.process_mode = Node.PROCESS_MODE_DISABLED
	while not _main.world.is_solid_at(at):
		await get_tree().process_frame
	_main.player.process_mode = Node.PROCESS_MODE_INHERIT


func _open() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(_main)
	while _main.player.process_mode == Node.PROCESS_MODE_DISABLED:
		await get_tree().process_frame


func _close() -> void:
	Vfx.renew()
	_main.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
