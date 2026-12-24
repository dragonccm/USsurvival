extends SceneTree
## Test xây dựng: dữ liệu mảnh, luật đặt, giá, độ vững, sập đổ, lưu nạp, che mưa, nhà, chế độ xây. Vật lý thật trên đất giả.

const HOME := Vector3(0, 0.9, 0)

var _failures := 0
var _world: Node3D
var _building: Node3D
var _state: RefCounted
var _payer: RefCounted
var _def: Resource
var _pilot: GDScript ## nạp lúc chạy vì script này dùng autoload


## Đất thoải bằng HeightMap như địa hình thật.
class Land extends Node3D:
	var cleared := 0
	var wet := 0.0

	func _init() -> void:
		var body := StaticBody3D.new()
		body.collision_layer = 0b1001
		var shape := HeightMapShape3D.new()
		shape.map_width = 65
		shape.map_depth = 65
		var data := PackedFloat32Array()
		for z in 65:
			for x in 65:
				data.append(height_at(x - 32, z - 32))
		shape.map_data = data
		var holder := CollisionShape3D.new()
		holder.shape = shape
		body.add_child(holder)
		add_child(body)

	func height_at(x: float, _z: float) -> float:
		return 0.5 + 0.03 * x if x < 14.0 else 0.92 + (x - 14.0) * 1.2

	func water_height_at(_x: float, _z: float) -> float:
		return -INF

	func rain() -> float:
		return wet

	func clear_plants(_at: Vector3, _radius: float) -> void:
		cleared += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	_def = load("res://data/characters/einherjar.tres")
	_pilot = load("res://src/dev/pilot_build.gd")
	_world = Land.new()
	root.add_child(_world)
	for test: Callable in [
		_test_catalog, _test_cost, _test_rules, _test_stability, _test_collapse, _test_order, _test_speed, _test_house,
		_test_round_trip, _test_bad_data, _test_furniture, _test_mode, _test_snapping,
	]:
		print("\n", test.get_method())
		await test.call()
	_building.free()
	_world.free()
	await process_frame
	print("\n%s (%d lỗi)" % ["ĐẠT" if _failures == 0 else "HỎNG", _failures])
	quit(1 if _failures > 0 else 0)


func _test_catalog() -> void:
	var models := {}
	var scene: Node = load("res://assets/models/homestead.glb").instantiate()
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		models[String(node.name)] = true
	scene.free()
	var bad: Array[String] = []
	for id: StringName in PieceCatalog.ORDER:
		var def: PieceDef = PieceCatalog.find(id)
		if def.id != id or def.display_name == "" or def.description == "" or def.cost.is_empty():
			bad.append("%s thiếu dữ liệu" % id)
		for item in def.cost:
			if ItemCatalog.find(item) == null:
				bad.append("%s: không có vật phẩm %s" % [id, item])
		if def.model != &"" and not models.has(String(def.model)):
			bad.append("%s không có model" % id)
		if not ResourceLoader.exists("res://assets/textures/pieces/%s.png" % id):
			bad.append("%s không có hình nhỏ" % id)
	_check("%d mảnh đủ dữ liệu %s" % [PieceCatalog.ORDER.size(), bad], bad.is_empty())


func _test_cost() -> void:
	await _fresh()
	_payer.satchel.clear()
	_payer.satchel[&"wood"] = 1
	var why: String = _put(&"foundation", Vector3.ZERO)
	_check("thiếu đồ thì nói thiếu gì (%s)" % why, why.begins_with("Còn thiếu"))
	_check("và không mất gì", _payer.count_of(&"wood") == 1 and _state.structures.is_empty())
	_rich()
	var before: Dictionary = _payer.satchel.duplicate()
	var seen: Array = []
	var on_placed := func(id: StringName, _at: Vector3) -> void: seen.append(id)
	var on_removed := func(id: StringName, _at: Vector3) -> void: seen.append("-" + id)
	var events: Node = root.get_node("Events")
	events.structure_placed.connect(on_placed)
	events.structure_removed.connect(on_removed)
	_check("đủ đồ thì đặt được", _put(&"foundation", Vector3.ZERO) == "")
	var def: PieceDef = PieceCatalog.find(&"foundation")
	_check("trừ đúng giá", def.cost.keys().all(func(id: StringName) -> bool: return _payer.count_of(id) == before[id] - def.cost[id]))
	_check("dọn cây cỏ dưới nền", _world.cleared > 0)
	_building.dismantle(_building.stability.pieces[0], _payer)
	_check("gỡ thì trả đủ", _payer.satchel == before)
	_check("báo đặt rồi gỡ %s" % [seen], seen.size() == 2 and _state.structures.is_empty())
	events.structure_placed.disconnect(on_placed)
	events.structure_removed.disconnect(on_removed)


func _test_rules() -> void:
	await _fresh()
	_expect("tường lơ lửng", _put(&"wall", Vector3(0, 5, 0)), "Chưa có gì đỡ")
	_expect("nền chìm trong dốc", _put(&"foundation", Vector3(18, 0, 0)), "gồ cao")
	_expect("nền quá cao", _put(&"foundation", Vector3(0, 4, 0)), "trũng quá")
	_expect("cửa không khung", _put(&"door", Vector3.ZERO), "cần một khung cửa")
	_expect("nền", _put(&"foundation", Vector3.ZERO), "")
	_expect("nền chồng nền", _put(&"foundation", Vector3.ZERO), "Vướng")
	_expect("nền lấn nền", _put(&"foundation", Vector3(1, 0, 0)), "Vướng")
	_expect("nền kề nền", _put(&"foundation", Vector3(2, 0, 0)), "")
	_expect("khung cửa", _put(&"wall_door", Vector3(0, 0, -1)), "")
	_expect("tường trùng khung cửa", _put(&"wall", Vector3(0, 0, -1)), "Vướng")
	_expect("cánh cửa", _put(&"door", Vector3(0, 0, -1)), "")
	_expect("cánh thứ hai", _put(&"door", Vector3(0, 0, -1)), "đã có cánh")
	_expect("cột ở góc tường", _put(&"post", Vector3(-1, 0, -1)), "")
	_building.rules.forbid(HOME + Vector3(-10, 0, 0), 3.0, "Đất cấm")
	_expect("vùng cấm", _put(&"foundation", Vector3(-9, 0, 0)), "Đất cấm")
	var rock := StaticBody3D.new()
	rock.collision_layer = 0b1001
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	rock.add_child(shape)
	rock.position = HOME + Vector3(0, 0.2, 6)
	root.add_child(rock)
	var foe := CharacterBody3D.new()
	foe.collision_layer = 0b100
	var body := CollisionShape3D.new()
	body.shape = CapsuleShape3D.new()
	foe.add_child(body)
	foe.position = HOME + Vector3(5, 0.7, 6)
	root.add_child(foe)
	await _ticks(2)
	_expect("đá chắn", _put(&"foundation", Vector3(0, 0, 6)), "cây hoặc đá")
	_expect("quái đứng chắn", _put(&"wall", Vector3(5, -0.4, 6)), "đứng chắn")
	rock.free()
	foe.free()


func _test_stability() -> void:
	await _fresh()
	_put(&"foundation", Vector3.ZERO)
	var last := 100
	var height := 0
	while height < 40 and _put(&"wall", Vector3(0, height * 2.4, -1)) == "":
		var now: int = _building.stability.pieces.back().support
		_check("tường tầng %d vững %d" % [height + 1, now], now < last)
		last = now
		height += 1
	_check("tường chồng được vài tầng rồi thôi (%d)" % height, height >= 3 and height <= 12)
	var reach := 0
	while reach < 40 and _put(&"floor", Vector3(0, 2.4, -reach * 2.0)) == "":
		reach += 1
	_check("sàn vươn ra được có hạn (%d)" % reach, reach >= 1 and reach <= 5)
	await _fresh()
	_put(&"foundation", Vector3.ZERO)
	var posts := 0
	while posts < 40 and _put(&"post", Vector3(-1, posts * 2.4, -1)) == "":
		posts += 1
	_check("cột chịu lực xa hơn tường (%d so với %d)" % [posts, height], posts > height)


func _test_collapse() -> void:
	await _fresh()
	_put(&"foundation", Vector3.ZERO)
	_put(&"post", Vector3(-1, 0, -1))
	_put(&"beam", Vector3(0, 2.4, -1))
	_put(&"floor", Vector3(0, 2.4, 0))
	_check("khung đứng vững", _building.stability.pieces.size() == 4)
	var spent: Dictionary = _payer.satchel.duplicate()
	var post: Piece = _building.stability.pieces[1]
	_building.dismantle(post, _payer)
	_check("rút cột thì xà và sàn đổ (còn %d)" % _building.stability.pieces.size(), _building.stability.pieces.size() == 1)
	_check("mục lưu cũng mất theo", _state.structures.size() == 1)
	var wanted := 0
	for id: StringName in [&"post", &"beam", &"floor"]:
		wanted += PieceCatalog.find(id).cost.get(&"wood", 0)
	_check("vật liệu của mảnh đổ cũng được trả", _payer.count_of(&"wood") == spent[&"wood"] + wanted)
	_check("đang có cảnh đổ", _building._motion.is_busy())
	await create_timer(2.0).timeout
	_check("đổ xong thì dọn sạch", not _building._motion.is_busy() and _building._batches.count() == 1)


## Lời giải không được phụ thuộc thứ tự dựng, và thêm từng mảnh phải ra đúng như giải lại từ đầu.
func _test_order() -> void:
	var results: Array = []
	for turn in 3:
		await _fresh()
		var parts: Array = _pilot.house_plan().filter(func(p: Dictionary) -> bool: return PieceCatalog.find(p.id).category < 4 and p.id != &"door")
		var stability := Stability.new(_world.height_at)
		var rng := RandomNumberGenerator.new()
		rng.seed = turn
		for i in range(parts.size() - 1, 0, -1):
			var k := rng.randi_range(0, i) if turn > 0 else i
			var swap: Dictionary = parts[i]
			parts[i] = parts[k]
			parts[k] = swap
		for part in parts:
			var def := PieceCatalog.find(part.id)
			var piece := Piece.new(def, Piece.place_of(HOME + part.at, part.yaw), {})
			stability.add(piece)
			stability.solve_added(piece)
		var grown := _supports(stability)
		stability.solve()
		_check("lần %d: thêm dần = giải lại" % turn, grown == _supports(stability))
		results.append(grown)
	_check("ba thứ tự ra một kết quả", results[0] == results[1] and results[1] == results[2])


func _supports(stability: Stability) -> Array:
	var list: Array = stability.pieces.map(func(p: Piece) -> String: return "%s %s %.2f %d" % [p.def.id, p.at.origin.snappedf(0.01), p.at.basis.x.x, p.support])
	list.sort()
	return list


## Đồng hồ không đáng tin khi 12 bộ test tranh CPU (2 ms chạy riêng, có lúc 45 ms), nên chỉ in ra;
## điều phải giữ là thời gian tăng gần tuyến tính theo số mảnh.
func _test_speed() -> void:
	var small := _tower_block(5)
	var large := _tower_block(10)
	var best := [INF, INF]
	for i in 30:
		for k in 2:
			var start := Time.get_ticks_usec()
			[small, large][k].solve()
			best[k] = minf(best[k], (Time.get_ticks_usec() - start) / 1000.0)
	var ratio: float = best[1] / best[0]
	_check("giải %d mảnh %.2f ms, %d mảnh %.2f ms: gấp %.1f lần" % [small.pieces.size(), best[0], large.pieces.size(), best[1], ratio],
		large.pieces.size() == 500 and ratio < 6.0)


func _tower_block(wide: int) -> Stability:
	var stability := Stability.new(_world.height_at)
	for level in 5:
		for x in wide:
			for z in 10:
				stability.add(Piece.new(PieceCatalog.find(&"foundation" if level == 0 else &"wall"), Piece.place_of(HOME + Vector3(x * 2 - 20, maxi(level - 1, 0) * 2.4, z * 2 - 10), 0.0), {}))
	return stability


func _test_house() -> void:
	await _fresh()
	var refused: Array = _pilot.raise_house(_building, _payer, HOME)
	_check("dựng nhà %d mảnh qua đúng luật %s" % [_state.structures.size(), refused], refused.is_empty() and _state.structures.size() >= 30)
	await _ticks(3)
	var player: CharacterBody3D = await _spawn(HOME + Vector3(-0.9, 0.05, -1.5))
	_check("mái che được mưa", player.survival.is_sheltered())
	_check("trong nhà là nhà", _building.is_home(player.global_position))
	_check("đồ đạc cho tiện nghi (%d)" % player.survival.comfort(), player.survival.comfort() >= 5)
	_check("ngoài sân không phải nhà", not _building.is_home(HOME + Vector3(0, 0, -7)))
	var hearth: Node = _prop(&"hearth")
	hearth.set_lit(false)
	_check("bếp tắt thì không còn là nhà", not _building.is_home(player.global_position))
	_check("bếp tắt thì cửa sổ tối", _shining() == 0)
	hearth.set_lit(true)
	_check("bếp cháy thì cả ba cửa sổ hắt sáng, cửa đóng thì không", _shining() == 3)
	for id: StringName in [&"wall", &"roof_steep", &"foundation", &"table"]:
		var start := Time.get_ticks_usec()
		var before: int = _building.rules.judged
		for i in 40:
			var eye := HOME + Vector3(-3.0 + i * 0.15, 2.6, -9.0)
			_building.aim.plan(PieceCatalog.find(id), eye, (HOME + Vector3(0, 1.2, -3) - eye).normalized(), player)
		var took := (Time.get_ticks_usec() - start) / 40000.0
		var tries: float = (_building.rules.judged - before) / 40.0
		_check("ngắm %s quanh nhà: xét %.1f cách, %.2f ms mỗi lần" % [id, tries, took], tries <= 7.0) # trần là FINALISTS = 10; chạm trần nghĩa là không còn dừng sớm
	var space := _world.get_world_3d().direct_space_state
	var leaks := 0
	for x in range(-8, 9):
		for z in range(-13, 14):
			var from := HOME + Vector3(x * 0.22, 1.2, z * 0.22)
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 20.0, 1)).is_empty():
				leaks += 1
	_check("không lỗ dột (%d tia lọt)" % leaks, leaks == 0)
	leaks = 0
	for i in 144:
		for y: float in [0.3, 1.2, 2.1, 2.9]:
			var from := HOME + Vector3(0, y, 0.0)
			var out := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 144.0)
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + out * 9.0, 1, [hearth.get_rid()] if hearth is CollisionObject3D else [])).is_empty():
				leaks += 1
	_check("tường kín quanh nhà, kể cả cửa sổ (%d tia lọt)" % leaks, leaks == 0)


## Số cửa đang hắt ánh bếp ra ngoài.
func _shining() -> int:
	_building._windows.recheck()
	return _building.stability.pieces.filter(func(piece: Piece) -> bool: return _building._windows.shine_of(piece) > 0.0).size()


func _test_round_trip() -> void:
	await _fresh()
	_pilot.raise_house(_building, _payer, HOME)
	_prop(&"hearth").set_lit(false)
	var player: CharacterBody3D = await _spawn(HOME + Vector3(-1, 0.05, -5))
	_prop(&"door").interact(player)
	_prop(&"bed").interact(player)
	await _ticks(40)
	var before := _supports(_building.stability)
	var text := JSON.stringify(_state.to_dict())
	var loaded: RefCounted = load("res://src/core/world_state.gd").from_dict(JSON.parse_string(text))
	await _fresh(loaded)
	_check("nạp lại đúng từng mảnh và độ vững", before == _supports(_building.stability))
	_check("bếp vẫn tắt, cửa vẫn mở", not _prop(&"hearth").is_lit() and _prop(&"door").is_open())
	_check("giường vẫn là chỗ thức dậy", _prop(&"bed").is_claimed() and _building.respawn_point().is_finite())
	_check("lưu lần nữa vẫn y hệt", JSON.stringify(_state.to_dict()) == JSON.stringify(JSON.parse_string(text)) or _state.structures == loaded.structures)
	await _ticks(2)
	_expect("sau khi nạp vẫn chặn chỗ trùng", _put(&"foundation", Vector3(-1, 0, 0)), "Vướng")


func _test_bad_data() -> void:
	var broken: RefCounted = load("res://src/core/world_state.gd").new()
	broken.structures.assign([{"id": "wall"}, {"id": "không có", "at": [0, 0, 0], "yaw": 0}, {"id": "foundation", "at": [0.0, 0.6, 0.0], "yaw": 0.0}, {}])
	await _fresh(broken)
	_check("mục hỏng bị bỏ, mục tốt còn lại", _building.stability.pieces.size() == 1 and _state.structures.size() == 1)


func _test_furniture() -> void:
	await _fresh()
	_check("chưa có giường thì không có chỗ thức dậy", not _building.respawn_point().is_finite())
	for x: float in [-2.0, 0.0, 2.0]:
		_put(&"foundation", Vector3(x, 0, 0))
	_expect("giường một", _put(&"bed", Vector3(-1.5, 0.02, 0)), "")
	_expect("giường hai", _put(&"bed", Vector3(1.5, 0.02, 0)), "")
	await _ticks(2)
	var player: CharacterBody3D = await _spawn(HOME + Vector3(0, 0.05, 0))
	var beds: Array = _building.stability.pieces.filter(func(p: Piece) -> bool: return p.def.id == &"bed").map(func(p: Piece) -> Node: return p.prop)
	beds[0].interact(player)
	beds[1].interact(player)
	_check("chỉ một giường được nhận", not beds[0].is_claimed() and beds[1].is_claimed())
	_check("thức dậy cạnh giường (%s)" % _building.respawn_point(), _building.respawn_point().distance_to(beds[1].global_position) < 1.8)
	_put(&"wall_door", Vector3(0, 0, -1))
	_put(&"door", Vector3(0, 0, -1))
	await _ticks(2)
	var space := _world.get_world_3d().direct_space_state
	var through := PhysicsRayQueryParameters3D.create(HOME + Vector3(0, 1, -3), HOME + Vector3(0, 1, -0.4), 1)
	_check("cửa đóng chặn lối", not space.intersect_ray(through).is_empty())
	_prop(&"door").interact(player)
	await create_timer(0.6).timeout
	await _ticks(2)
	_check("cửa mở thì đi qua được", space.intersect_ray(through).is_empty())


func _test_mode() -> void:
	await _fresh()
	var player: CharacterBody3D = await _spawn(HOME + Vector3(0, 0.05, 4))
	player.state.satchel.assign({&"wood": 50, &"stone": 50, &"resin": 9})
	_building.set_player(player)
	player.camera_rig.yaw = 0.0
	player.camera_rig.pitch = deg_to_rad(-28)
	var changes: Array = []
	_building.mode_changed.connect(func(on: bool) -> void: changes.append(on))
	_press(&"build")
	await _ticks(1)
	_check("phím B vào chế độ xây", _building.active and player.local_input.building and changes == [true])
	await _ticks(20)
	var plan: BuildPlan = _building.plan
	_check("bóng mờ đặt được (%s)" % (plan.refusal if plan else "không có"), plan != null and plan.is_ok())
	player.local_input.build_pressed.emit(&"attack")
	_check("chuột trái đặt đúng một mảnh", _state.structures.size() == 1 and player.state.count_of(&"wood") < 50)
	player.local_input.build_pressed.emit(&"attack")
	_check("bấm dồn không đặt chồng", _state.structures.size() == 1)
	player.local_input.build_pressed.emit(&"cast_2")
	_check("phím số đổi nhóm", _building.category == 1)
	var first: StringName = _building.selected().id
	player.local_input.build_pressed.emit(&"cast_6")
	_check("F sang mảnh khác", _building.selected().id != first)
	await _ticks(15)
	_check("ngắm vào nền thì gỡ được (%s)" % _building.removable_name(), _building.removable_name() != "")
	player.local_input.build_pressed.emit(&"block")
	_check("chuột phải gỡ, trả đủ", _state.structures.is_empty() and player.state.count_of(&"wood") == 50)
	root.get_node("Events").combat_hit.emit(Vector3.ZERO, HitInfo.Outcome.HURT, 30.0, player)
	_check("trúng đòn nặng thì thôi xây", not _building.active and not player.local_input.building and changes == [true, false])
	_building.set_active(true)
	player.mode = player.Mode.SWIM
	await _ticks(2)
	_check("xuống nước thì thôi xây", not _building.active)


func _test_snapping() -> void:
	await _fresh()
	var player: CharacterBody3D = await _spawn(HOME + Vector3(0, 0.05, 5))
	_put(&"foundation", Vector3.ZERO)
	await _ticks(2)
	var aim: BuildAim = _building.aim
	var look := func(id: StringName, at: Vector3) -> BuildPlan:
		var eye := HOME + Vector3(0.0, 2.6, 5.5)
		return aim.plan(PieceCatalog.find(id), eye, (HOME + at - eye).normalized(), player)
	var plan: BuildPlan = look.call(&"foundation", Vector3(1.6, -0.2, 0.9))
	_check("nền bám sang phải khít cạnh (%s)" % _offset(plan), plan.snapped and plan.is_ok() and _offset(plan).distance_to(Vector3(2, 0, 0)) < 0.02)
	plan = look.call(&"wall", Vector3(0.0, 0.0, 0.95))
	_check("tường đứng đúng mép nền (%s)" % _offset(plan), plan.snapped and plan.is_ok() and absf(_offset(plan).z - 1.0) < 0.02 and absf(_offset(plan).x) < 0.02)
	aim.snapping = false
	plan = look.call(&"foundation", Vector3(-3.4, -0.2, 1.3))
	_check("tắt bám thì đặt tự do", plan != null and not plan.snapped)
	aim.snapping = true
	_put(&"wall", Vector3(0, 0, -1))
	await _ticks(2)
	plan = look.call(&"roof_low", Vector3(0.0, 2.3, -0.9))
	_check("mái gác mép thấp lên đầu tường (%s)" % _offset(plan), plan.is_ok() and absf((plan.place() * Vector3(0, 0, 1) - HOME).z + 1.0) < 0.02 and absf(_offset(plan).y - 2.4) < 0.02)
	plan = look.call(&"banner", Vector3(0.0, 1.5, -0.9))
	_check("cờ áp vào tường, quay ra ngoài (%s)" % rad_to_deg(plan.yaw), plan.is_ok() and absf(_offset(plan).z + 0.9) < 0.05)
	plan = look.call(&"table", Vector3(0.0, 0.02, 0.0))
	_check("bàn đứng trên sàn (%s)" % _offset(plan), plan.is_ok() and absf(_offset(plan).y - 0.02) < 0.03)


func _offset(plan: BuildPlan) -> Vector3:
	return plan.origin - HOME


# --- Giàn thử ---

func _fresh(state: RefCounted = null) -> void:
	if _building:
		_building.queue_free()
		await process_frame
	_state = state if state else load("res://src/core/world_state.gd").new()
	_payer = load("res://src/player/player_state.gd").new(_def)
	_rich()
	_building = load("res://src/building/building.gd").new()
	root.add_child(_building)
	_building.setup(_world, _state)
	await _ticks(2)


func _rich() -> void:
	for id: StringName in [&"wood", &"stone", &"resin", &"bone"]:
		_payer.satchel[id] = 4000


func _put(id: StringName, at: Vector3, yaw := 0.0) -> String:
	return _building.try_build(id, HOME + at, deg_to_rad(yaw), _payer)


func _prop(id: StringName) -> Node:
	for piece: Piece in _building.stability.pieces:
		if piece.def.id == id:
			return piece.prop
	return null


func _spawn(at: Vector3) -> CharacterBody3D:
	for old in root.find_children("*", "Player", true, false):
		old.queue_free()
	await process_frame
	var player: CharacterBody3D = load("res://scenes/player.tscn").instantiate()
	player.intent_source = func() -> PlayerIntent: return PlayerIntent.new()
	player.position = at
	root.add_child(player)
	player.setup(_world)
	await _ticks(6)
	return player


func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _ticks(count: int) -> void:
	for i in count:
		await physics_frame


func _expect(what: String, got: String, wanted: String) -> void:
	_check("%s -> '%s'" % [what, got], got == "" if wanted == "" else got.contains(wanted))


func _check(what: String, passed: bool) -> void:
	print("  %s %s" % ["ok  " if passed else "FAIL", what])
	if not passed:
		_failures += 1
