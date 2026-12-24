extends Node
## Thân của test_harvest.gd (nạp muộn, xem test_wildlife.gd). Chạy trên World thật, không GPU.

const HASTE := 4

var _failed := 0
var _state: WorldState
var _world: World
var _player: Player
var _harvest: Harvest
var _gained: Dictionary[StringName, int] = {}


func _ready() -> void:
	Engine.time_scale = HASTE
	Engine.physics_ticks_per_second = 60 * HASTE
	Events.item_gained.connect(func(id: StringName, count: int) -> void: _gained[id] = _gained.get(id, 0) + count)
	seed(5)
	_test_mask()
	_test_economy()
	await _open_world()
	for test: Callable in [_test_fell_tree, _test_crush, _test_rock_and_log, _test_shiver, _test_felled_stays, _test_clear, _test_regrow, _test_items, _test_panel]:
		print("\n", test.get_method())
		await test.call()
	_world.queue_free()
	await get_tree().process_frame
	print("\n%s (%d lỗi)" % ["ĐẠT" if _failed == 0 else "HỎNG", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _check(what: String, ok: bool) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	_failed += int(not ok)


func _open_world() -> void:
	_state = WorldState.new()
	_state.world_seed = 1337
	_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	add_child(_world)
	_world.setup(_state)
	_harvest = Harvest.new()
	add_child(_harvest)
	_harvest.setup(_world, _state)
	_player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	add_child(_player)
	_player.global_position = _world.spawn_point()
	_player.setup(_world)
	_player.harvest = _harvest
	_player.intent_source = func() -> PlayerIntent: return PlayerIntent.new()
	_player.process_mode = Node.PROCESS_MODE_DISABLED # test tự gọi nhát rìu
	_world.set_focus(_player)
	await _settled()


func _settled() -> void:
	await get_tree().process_frame
	for i in 3000:
		await get_tree().process_frame
		if _world.stats().pending == 0:
			return
	_check("thế giới nạp xong", false)


func _until(done: Callable, seconds: float) -> bool:
	var left := seconds
	while left > 0.0:
		if done.call():
			return true
		await get_tree().process_frame
		left -= get_process_delta_time()
	return done.call()


func _find(id: StringName) -> PlantSpot:
	var here := _player.global_position
	var found := _world.plants_near(here, 200.0).filter(func(s: PlantSpot) -> bool: return s.id() == id and s.position.y > 2.0)
	found.sort_custom(func(a: PlantSpot, b: PlantSpot) -> bool: return a.position.distance_squared_to(here) < b.position.distance_squared_to(here))
	return found[0] if found else null


func _face(spot: PlantSpot, gap := 1.0) -> void:
	_player.global_position = spot.position + Vector3.BACK * (HarvestRules.girth(spot) + gap)
	_player.rotation.y = 0.0
	await _settled()
	await get_tree().physics_frame
	await get_tree().physics_frame


## Số nhát tới khi đổ.
func _chop(spot: PlantSpot) -> int:
	for i in 12:
		if not _harvest.strike(_player):
			return -1
		if not spot.is_live():
			return i + 1
	return 99


func _size_in_buffer(spot: PlantSpot) -> float:
	return (spot.chunk.kept[Vector2i(spot.record.slot, 0)] as PackedFloat32Array)[spot.record.index * 16 + 5]


func _test_mask() -> void:
	print("\n_test_mask")
	var ledger := PlantLedger.new(WorldState.new())
	_check("dọn sát góc chạm bốn chunk", ledger.clear(Vector2(0, 0), 1.5).size() == 4)
	_check("dọn trùng chỗ không báo đổi", ledger.clear(Vector2(0.1, 0.1), 1.0).is_empty())
	var mask := ledger.mask_of(Vector2i(0, 0))
	_check("trong vòng thì trống, ngoài thì không", ClearMask.covers(mask, 1.0, 0.5) and not ClearMask.covers(mask, 2.4, 0.5) and not ClearMask.covers(mask, 1.9, 1.9))
	var job := ChunkJob.new()
	ledger.brief(job)
	ledger.clear(Vector2(30, 30), 2.0)
	_check("bản chụp của luồng phụ không đổi theo", not ClearMask.covers(job.cleared, 30, 30) and ClearMask.covers(ledger.mask_of(Vector2i.ZERO), 30, 30))


## Nhà nhỏ 60 gỗ phải tốn 6-9 cây thông, bạch dương cỡ thường.
func _test_economy() -> void:
	print("\n_test_economy")
	var total := 0.0
	var kinds := 0
	for def: ScatterDef in (load("res://data/biomes/forest.tres") as BiomeDef).scatter:
		if def.id in [&"pine_a", &"pine_b", &"birch"]:
			total += float(HarvestRules.RULES[def.id].yield) * (def.scale_range.x + def.scale_range.y) * 0.5
			kinds += 1
	var trees := 60.0 / (total / kinds)
	_check("một căn nhà tốn %.1f cây" % trees, trees >= 6.0 and trees <= 9.0)


func _test_fell_tree() -> void:
	var spot := _find(&"pine_b")
	await _face(spot)
	var space := _player.get_world_3d().direct_space_state
	var chest := spot.position + Vector3.UP * 1.5
	var ray := PhysicsRayQueryParameters3D.create(chest + Vector3.BACK * 1.2, chest, Combat.WORLD_MASK)
	_check("cây có va chạm lúc còn đứng", not space.intersect_ray(ray).is_empty())
	_check("quay lưng thì không trúng", _harvest.aim(_player.global_position + Vector3.BACK, Vector3.BACK) != null == false or _harvest.aim(_player.global_position + Vector3.BACK, Vector3.BACK).record.key != spot.record.key)
	var need := HarvestRules.blows(spot)
	var hits := _chop(spot)
	_check("đổ đúng sau %d nhát (%d)" % [need, hits], hits == need and need >= 4)
	_check("ẩn khỏi bộ rải và ghi vào felled", _size_in_buffer(spot) == 0.0 and _state.felled.has(spot.record.key))
	await get_tree().physics_frame
	await get_tree().physics_frame
	for bark: StringName in [&"stump_pine", &"stump_birch"]:
		_check("%s: gốc nhô lên khỏi đất, mặt cắt thì phẳng" % bark, StumpField.mesh_of(bark).get_aabb().end.y > 0.9 and StumpField.part_of(bark, "cap").get_aabb().size.y < 0.2)
	_check("va chạm mất ngay", space.intersect_ray(ray).is_empty())
	var log_: FelledPlant = _harvest._falling.filter(func(p: FelledPlant) -> bool: return not p.is_idle())[0]
	_check("ngã ra xa người", log_.direction.dot(Vector3.FORWARD) > 0.95)
	var want := HarvestRules.amount(spot)
	_player.global_position = spot.position + Vector3.BACK * 30.0 # đứng xa để chưa nhặt
	_check("nằm xuống đất", await _until(func() -> bool: return log_.phase == FelledPlant.Phase.REST, 8.0))
	var tip := log_.along(log_.length * 0.7)
	_check("thân nằm sát đất (%.2f m)" % (tip.y - _world.height_at(tip.x, tip.z)), tip.y - _world.height_at(tip.x, tip.z) < 2.0)
	await _until(func() -> bool: return log_.is_idle() and _harvest.stats().drops == 0, 6.0)
	var piles := _pickups(&"wood")
	var sum: int = piles.reduce(func(total: int, p: Pickup) -> int: return total + p.count, 0)
	_check("nhả %d gỗ thành %d đống" % [sum, piles.size()], sum == want and piles.size() >= 2)
	await _until(func() -> bool: return piles.all(func(p: Pickup) -> bool: return p._phase == Pickup.Phase.LYING), 3.0)
	_check("gỗ nằm trên đất", piles.all(func(p: Pickup) -> bool: return absf(p.global_position.y - _world.height_at(p.global_position.x, p.global_position.z)) < 0.3))
	_gained.clear()
	var before := _player.state.count_of(&"wood")
	for pile in piles: # nhặt một đống có khi hút luôn đống bên cạnh: phần tử sau có thể đã bị xoá
		if is_instance_valid(pile):
			_player.global_position = pile.global_position + Vector3.RIGHT * 2.0
			var mark: int = pile.get_instance_id()
			await _until(func() -> bool: return not is_instance_id_valid(mark), 3.0)
	_check("lại gần là tự vào túi", _player.state.count_of(&"wood") - before == want and _gained.get(&"wood", 0) == want)


func _pickups(id: StringName) -> Array:
	return get_children().filter(func(n: Node) -> bool: return n is Pickup and n.id == id and not n.is_queued_for_deletion())


func _test_crush() -> void:
	var spot := _find(&"pine_a")
	await _face(spot)
	var foe: Node3D = load("res://src/magic/dev/dev_foe.gd").new()
	add_child(foe)
	var at := spot.position + Vector3.FORWARD * 3.0
	foe.global_position = Vector3(at.x, _world.height_at(at.x, at.z), at.z)
	var bystander: Node3D = load("res://src/magic/dev/dev_foe.gd").new()
	add_child(bystander)
	bystander.global_position = foe.global_position + Vector3.RIGHT * 6.0
	_chop(spot)
	await _until(func() -> bool: return not foe.taken.is_empty(), 6.0)
	_check("cây đè trúng kẻ đứng dưới", foe.taken.size() == 1 and foe.taken[0].damage.get(&"blunt", 0.0) > 40.0)
	_check("kẻ đứng ngoài không sao", bystander.taken.is_empty())
	foe.queue_free()
	bystander.queue_free()


func _test_rock_and_log() -> void:
	var low := _find(&"rock_b")
	var top := low.position + Vector3(0.15, 0.7, 0)
	var missed: Array[int] = []
	for turn in range(0, 360, 45): # đứng trên hòn đá: quay hướng nào bổ xuống cũng phải trúng
		if _harvest.aim(top, Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(turn))) == null:
			missed.append(turn)
	_check("đứng trên đá thì chém hướng nào cũng trúng (trượt %s)" % [missed], missed.is_empty())
	for id: StringName in [&"rock_a", &"log", &"pine_young"]:
		var spot := _find(id)
		await _face(spot, 0.6)
		var need := HarvestRules.blows(spot)
		var hits := _chop(spot)
		_check("%s: %d nhát" % [id, hits], hits == need and need >= (2 if id == &"pine_young" else 3))
		var what: StringName = HarvestRules.RULES[id].item
		var had := _player.state.count_of(what)
		_check("%s: vào túi %d %s" % [id, HarvestRules.amount(spot), what], await _gather(what, had + HarvestRules.amount(spot), spot.position))


func _gather(id: StringName, want: int, near: Vector3) -> bool:
	return await _until(func() -> bool:
		var left := _pickups(id).filter(func(p: Pickup) -> bool: return p.global_position.distance_to(near) < 14.0)
		if not left.is_empty():
			_player.global_position = left[0].global_position + Vector3.RIGHT
		return _player.state.count_of(id) >= want, 14.0)


func _test_shiver() -> void:
	var spot := _find(&"pine_a")
	await _face(spot)
	var before := (spot.chunk.kept[Vector2i(spot.record.slot, 0)] as PackedFloat32Array).duplicate()
	_harvest.strike(_player)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("cây rung khi trúng", spot.chunk.kept[Vector2i(spot.record.slot, 0)] != before)
	await _until(func() -> bool: return _harvest._shivers.is_empty(), 3.0)
	var after: PackedFloat32Array = spot.chunk.kept[Vector2i(spot.record.slot, 0)]
	var off := 0.0
	for i in before.size():
		off = maxf(off, absf(before[i] - after[i]))
	_check("rung xong đứng lại như cũ (lệch %.6f)" % off, off < 0.0001)


## Rời đi xa rồi quay lại, và nạp từ file lưu: cây đã đốn vẫn mất.
func _test_felled_stays() -> void:
	var gone := _state.felled.keys()
	var home := _player.global_position
	_player.global_position = Vector3(2000, 0, 2000)
	await _settled()
	_check("rời đảo thì bỏ hết chunk", _world.stats().chunks == 0)
	_player.global_position = home
	await _settled()
	var standing := _keys_near(home)
	_check("quay lại %d gốc vẫn mất" % gone.size(), gone.size() >= 5 and gone.all(func(k: Vector2i) -> bool: return not standing.has(k)))
	var loaded := WorldState.from_dict(JSON.parse_string(JSON.stringify(_state.to_dict())))
	var coord := Vector2i((Vector2(gone[0]) / 10.0 / ChunkBuilder.SIZE).floor())
	for lod in [0, 3]:
		var job := ChunkJob.new()
		job.coord = coord
		job.lod = lod
		job.with_coarse = true
		PlantLedger.new(loaded).brief(job)
		_world._streamer.builder.build(job)
		_check("nạp từ file lưu, LOD %d: cây thành gốc" % lod, job.stumps.any(func(s: Dictionary) -> bool: return s.key == gone[0])
			and not job.colliders.any(func(c: Dictionary) -> bool: return c.key == gone[0]))


func _keys_near(at: Vector3) -> Dictionary:
	var out := {}
	for spot in _world.plants_near(at, 200.0):
		out[spot.record.key] = true
	return out


## Cỏ, bụi còn hiện trong một vòng tròn.
func _greens(at: Vector3, radius: float) -> int:
	var total := 0
	for chunk: TerrainChunk in _world._streamer._chunks.values():
		for key: Vector2i in chunk.kept:
			var slot := _world._streamer.builder.slots[key.x]
			if not slot.is_fine() and not slot.is_shrub():
				continue
			var buffer: PackedFloat32Array = chunk.kept[key]
			for i in range(0, buffer.size(), 16):
				if buffer[i + 5] != 0.0 and Vector2(chunk.position.x + buffer[i + 3] - at.x, chunk.position.z + buffer[i + 11] - at.z).length() < radius:
					total += 1
	return total


func _test_clear() -> void:
	var at := _player.global_position
	var before := _greens(at, 3.0)
	var around := _greens(at, 8.0) - _greens(at, 5.0)
	var plants := _world.plants_near(at, 30.0).filter(func(s: PlantSpot) -> bool: return s.slot.def.collision_radius > 0.0).size()
	var start := Time.get_ticks_usec()
	_world.clear_plants(at, 3.0)
	var cost := Time.get_ticks_usec() - start
	start = Time.get_ticks_usec()
	for i in 20:
		_world.clear_plants(at + Vector3(0.1, 0, 0), 2.5)
	var again := (Time.get_ticks_usec() - start) / 20
	_check("một lần gọi %d µs, gọi trùng %d µs" % [cost, again], cost < 1000 and again < 300)
	var frames := 0
	while _greens(at, 3.0) > 0 and frames < 200:
		await get_tree().process_frame
		frames += 1
	_check("%d khóm biến mất sau %d khung" % [before, frames], before > 20 and frames < 30)
	_check("cỏ xung quanh còn nguyên", _greens(at, 8.0) - _greens(at, 5.0) == around)
	_check("cây và đá còn nguyên", _world.plants_near(at, 30.0).filter(func(s: PlantSpot) -> bool: return s.slot.def.collision_radius > 0.0).size() == plants)
	_player.global_position = Vector3(2000, 0, 2000)
	await _settled()
	_player.global_position = at
	await _settled()
	_check("chunk nạp lại vẫn trống", _greens(at, 3.0) == 0)
	# Dọn đúng lúc luồng phụ đang dựng.
	_player.global_position = Vector3(2000, 0, 2000)
	await _settled()
	_player.global_position = at
	var other := at + Vector3(9, 0, 4)
	for i in 6:
		await get_tree().process_frame
		_world.clear_plants(other + Vector3(i, 0, 0), 2.0)
	await _settled()
	_check("dọn giữa lúc đang nạp cũng sạch", _greens(other, 2.0) + _greens(other + Vector3(5, 0, 0), 2.0) == 0)


func _test_regrow() -> void:
	var gone := _state.felled.keys()
	var home := _player.global_position
	_state.day += 5
	await get_tree().create_timer(12.0).timeout
	_check("ở gần thì không mọc lại", _state.felled.size() == gone.size())
	var kept := _world._streamer.ledger
	kept.clear(Vector2(gone[0]) / 10.0, 1.5) # nhà dựng trên gốc này
	_player.global_position = home + Vector3(-home.x, 0, -home.z).normalized() * 330.0
	await _settled()
	await _until(func() -> bool: return _state.felled.size() <= 1, 20.0)
	await _settled()
	_check("đi xa đủ ngày thì mọc lại, trừ dưới nền nhà (%d còn)" % _state.felled.size(), _state.felled.size() == 1 and _state.felled.has(gone[0]))
	_player.global_position = home
	await _settled()
	var standing := _keys_near(home)
	_check("quay về thấy cây đứng đó", gone.slice(1).all(func(k: Vector2i) -> bool: return standing.has(k)) and not standing.has(gone[0]))


func _test_items() -> void:
	var at := _player.global_position + Vector3(0, 0.5, 6.0)
	for id in ItemCatalog.ORDER:
		Pickup.drop(self, id, at)
	await get_tree().process_frame
	_check("mọi vật phẩm có model", get_children().filter(func(n: Node) -> bool: return n is Pickup and n._model.get_child_count() > 0).size() >= ItemCatalog.ORDER.size())
	var meat := Pickup.drop(self, &"meat", at)
	_check("món ăn vẫn bấm E", meat.is_in_group(Interactor.GROUP) and meat.interact_prompt() != "")
	var had := _player.state.count_of(&"meat")
	meat.interact(_player)
	_check("nhặt món ăn", _player.state.count_of(&"meat") == had + 1)
	for id: StringName in [&"draugr", &"skeleton_archer"]:
		_check("%s rơi xương" % id, (load("res://data/creatures/%s.tres" % id) as CreatureDef).drops.has(&"bone"))


func _test_panel() -> void:
	InputBindings.ensure()
	var hud: Hud = (load("res://scenes/hud.tscn") as PackedScene).instantiate()
	add_child(hud)
	var panel: SatchelPanel = hud._satchel
	panel.player = _player
	hud._vitals.player = _player # không có thì Hud coi như còn đang nạp và bỏ qua Esc
	await _press(&"satchel")
	_check("Tab mở túi, game vẫn chạy", panel.is_open() and not get_tree().paused)
	await _press(&"pause")
	_check("Esc chỉ đóng túi", not panel.is_open() and not get_tree().paused)
	Events.item_gained.emit(&"wood", 3)
	Events.item_gained.emit(&"stone", 2)
	Events.item_gained.emit(&"wood", 2)
	_check("dòng báo gộp lại: %s" % [panel._toasts.texts()], panel._toasts.texts() == (["+5 Gỗ", "+2 Đá"] as Array[String]))
	await _press(&"satchel")
	await _press(&"satchel")
	_check("Tab đóng túi", not panel.is_open())
	hud.queue_free()


func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	get_viewport().push_input(event)
	await get_tree().process_frame
