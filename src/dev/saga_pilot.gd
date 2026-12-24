class_name SagaPilot
extends Node
## Chơi saga bằng đúng đường đi của người chơi. Chỉ được dịch chuyển thay cho đi bộ và được hồi máu lúc đánh nhau.
## --saga                 chơi từ đầu tới cuối: nghe völva, chặt cây, dựng nhà, nghỉ, chết một lần, ba rune, boss, về đền
##   --save=ĐƯỜNG_DẪN     có thì lưu rồi nạp lại cả cảnh ở vài chỗ giữa chừng, soi xem mọi thứ còn đủ
##   --speed=N            bước nhanh gấp N (mặc định 6)
## --step=ID              nhảy tới một khúc để xem: volva gather house rest runes altar crown free
## --shrine=0|1|2         đứng trước bệ lửa, băng, sấm; --range=M --bearing=ĐỘ; --unseal, --take để xem lúc mở và lúc lấy; --at=GIÂY đợi thêm
## --volva                đứng cạnh bia rune; --speak bấm nghe    --crown=GIÂY  xem tán cây bừng sáng
## --ui=f3,satchel,build,pause,ask,notice,card,dead   mở các bảng để soi chồng lấn (W=1280 H=720 cho màn nhỏ)
## --hitch                khung hình chậm nhất quanh từng sự kiện của saga (nghe völva, mở bệ, lấy rune, sang khúc, cây sáng)
## --anew                 bấm "Bắt đầu saga mới" thật rồi xem ván mới; cần --save

const SCAN := 1.0 / 60.0
const RELOADS := {&"house": true, &"runes": true, &"altar": true} ## lưu và nạp lại ngay khi vào các khúc này
const WALKABLE := 0.7 ## độ dốc (cao/ngang); người trượt từ 46 độ
const MAX_SKIPS := 3
const PATIENCE := 240.0 ## giây game cho mỗi khúc

static var reloaded: Dictionary[StringName, bool] = {} ## sống qua lần nạp lại cảnh; false: đã nạp, chưa soi
static var died := false
static var renewed := false

var failures: Array[String] = []

var _main: Node
var _args: Dictionary
var _saga: Saga
var _intent := PlayerIntent.new()
var _skipped: Array[Vector3] = []


static func wants(args: Dictionary) -> bool:
	return ["saga", "step", "shrine", "volva", "crown", "anew", "ui", "hitch"].any(func(key: String) -> bool: return args.has(key))


func setup(main: Node, args: Dictionary) -> void:
	_main = main
	_args = args
	_saga = main.saga


func run() -> void:
	if _args.has("step"):
		await jump(StringName(_args.step))
	if _args.has("anew"):
		await _begin_anew()
	if _args.has("saga"):
		_haste(float(_args.get("speed", 6.0)))
		await play()
		_haste(1.0)
	if _args.has("volva"):
		await _visit_volva()
	if _args.has("crown"):
		await _crown(float(_args.crown))
	if _args.has("shrine"):
		await _visit_shrine(_saga.shrines[int(_args.shrine)])
	if _args.has("hitch") and not _args.has("boss"):
		await _measure_events()
	if _args.has("ui"):
		await _open_panels(String(_args.ui).split(","))


## true nếu cả chuỗi chạy trọn vẹn. Cảnh bị nạp lại giữa chừng thì hàm này không trở về: phi công của cảnh mới chơi tiếp.
func play() -> bool:
	_main.player.intent_source = func() -> PlayerIntent: return _intent
	await get_tree().physics_frame
	while _saga.step() != &"free" and failures.is_empty():
		var step := _saga.step()
		if RELOADS.has(step) and not reloaded.has(step) and _args.has("save"):
			await _reload(step)
			return false
		if reloaded.get(step, true) == false:
			_inspect(step)
		await play_step()
	_check("học đủ hai phép", _main.player.state.learned == [&"gungnir", &"fimbulvetr"])
	_check("giữ trái tim và ba rune", ([&"giant_heart"] + ItemCatalog.RUNES).all(func(id: StringName) -> bool: return _main.player.state.count_of(id) > 0))
	await _until(func() -> bool: return _main.world.blessing >= 1.0, 30.0)
	_check("tán cây đã sáng", _main.world.blessing >= 1.0)
	print("SAGA %s" % ("ĐẠT" if failures.is_empty() else "HỎNG " + "; ".join(failures)))
	return failures.is_empty()


## Chơi đúng một khúc đang mở, xong thì saga đã sang khúc sau.
func play_step() -> void:
	_main.player.intent_source = func() -> PlayerIntent: return _intent
	var step := _saga.step()
	_say("vào khúc %s" % step)
	match step:
		&"volva", &"crown": await _listen()
		&"gather": await _gather()
		&"house": await _build()
		&"rest": await _rest()
		&"runes": await _win_runes()
		&"altar": await _slay_giant()
	if not await _until(func() -> bool: return _saga.step() != step, 60.0):
		_fail("khúc %s không chịu xong: %s" % [step, _saga.current().get("parts")])


# --- Từng khúc ---

func _listen() -> void:
	var stone: Node3D = _saga._stone
	var ahead := Vector3(IslandGenerator.TREE_DIR.x, 0, IslandGenerator.TREE_DIR.y)
	await _go(stone.global_position - ahead * 1.2, stone.global_position)
	await _wait(0.4)
	await _press_interact()


func _gather() -> void:
	var guard := 0
	while _saga.step() == &"gather" and guard < 60 and failures.is_empty():
		guard += 1
		var parts: Array = _saga.current().get("parts", [])
		if parts.is_empty():
			return
		var want := &"wood" if parts[0].have < parts[0].need else &"stone"
		var spot := _nearest_plant(want)
		if spot == null:
			_fail("không còn cây hay đá quanh đây")
			return
		await _chop(spot)


func _chop(spot: PlantSpot) -> void:
	await _go(spot.position + _level_side(spot) * (HarvestRules.girth(spot) + 0.95), spot.position)
	var left := 9.0
	while spot.is_live() and left > 0.0:
		_main.player.state.stamina = _main.player.state.max_stamina()
		_face(spot.position)
		_intent.attack = Engine.get_physics_frames() % 8 == 0
		await get_tree().physics_frame
		left -= SCAN
	_intent.attack = false
	if spot.is_live(): # người chơi sẽ bỏ sang cây khác; bỏ quá nhiều thì là lỗi thật
		_skipped.append(spot.position)
		var here: Vector3 = _main.player.global_position
		_say("bỏ qua %s ở %s: chém không tới (hở %.1f m, tâm cao hơn chân %.1f m, bán kính %.1f)" % [spot.id(), spot.position.round(),
			Vector2(here.x - spot.position.x, here.z - spot.position.z).length() - HarvestRules.girth(spot), spot.position.y - here.y, HarvestRules.girth(spot)])
		_check("bỏ qua không quá %d cây đá (%d)" % [MAX_SKIPS, _skipped.size()], _skipped.size() <= MAX_SKIPS)
		return
	_say("đốn được %s" % spot.id())
	# Đồ rơi dọc thân cây: đi nhặt từng đống như người chơi.
	await _until(func() -> bool: return _main.harvest.stats().falling == 0 and _main.harvest.stats().drops == 0, 14.0)
	for turn in 10:
		var pile := _nearest_pile()
		if pile == null:
			break
		var mark := pile.get_instance_id() # đi tới nơi thì đống này có thể đã được hút vào túi
		await _go(pile.global_position + Vector3(0.6, 0, 0), pile.global_position)
		await _until(func() -> bool: return not is_instance_id_valid(mark), 4.0)


## Phía đất ngang gốc nhất: đứng lệch cao quá thì rìu không với tới.
func _level_side(spot: PlantSpot) -> Vector3:
	var best := Vector3.FORWARD
	var least := INF
	for i in 12:
		var side := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 12.0)
		var at := spot.position + side * (HarvestRules.girth(spot) + 0.95)
		var rise := absf(_main.world.height_at(at.x, at.z) - spot.position.y)
		if rise < least:
			least = rise
			best = side
	return best


## Đất cạnh gốc đủ thoải để đứng chém; dốc quá thì trượt xuống, người chơi cũng chẳng chọn cây đó.
func _can_stand_by(spot: PlantSpot) -> bool:
	var at := spot.position + _level_side(spot) * (HarvestRules.girth(spot) + 0.95)
	var h := func(x: float, z: float) -> float: return _main.world.height_at(x, z)
	var slope := Vector2(h.call(at.x + 0.6, at.z) - h.call(at.x - 0.6, at.z), h.call(at.x, at.z + 0.6) - h.call(at.x, at.z - 0.6)).length() / 1.2
	return slope < WALKABLE and absf(h.call(at.x, at.z) - spot.position.y) < 1.2


func _nearest_pile() -> Pickup:
	var best: Pickup
	for node in _main.get_children() + _main.harvest.get_children():
		if node is Pickup and node.item and not node.is_queued_for_deletion() and node.global_position.distance_to(_main.player.global_position) < 26.0:
			if best == null or node.global_position.distance_squared_to(_main.player.global_position) < best.global_position.distance_squared_to(_main.player.global_position):
				best = node
	return best


func _nearest_plant(what: StringName) -> PlantSpot:
	var here: Vector3 = _main.player.global_position
	var best: PlantSpot
	for spot: PlantSpot in _main.world.plants_near(here, 90.0):
		if not HarvestRules.RULES.has(spot.id()) or HarvestRules.RULES[spot.id()].item != what or spot.id() == &"pine_young" or spot.position in _skipped or not _can_stand_by(spot):
			continue
		if best == null or spot.position.distance_squared_to(here) < best.position.distance_squared_to(here):
			best = spot
	return best


## Nhà nhỏ nhất thoả khúc này: sàn 4 x 4 m, một cửa trống, mái dốc. Trả bằng đúng gỗ đá đang có, thiếu thì đi chặt thêm.
static func small_house() -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	var put := func(id: StringName, x: float, y: float, z: float, yaw := 0.0) -> void:
		parts.append({"id": id, "at": Vector3(x, y, z), "yaw": deg_to_rad(yaw)})
	for z: float in [-1.0, 1.0]:
		for x: float in [-1.0, 1.0]:
			put.call(&"foundation", x, 0.0, z)
	put.call(&"hearth", 0.0, 0.02, 0.4)
	for z: float in [-1.0, 1.0]:
		put.call(&"wall", -2.0, 0.0, z, 90.0)
		put.call(&"wall", 2.0, 0.0, z, -90.0)
	put.call(&"wall_door", -1.0, 0.0, -2.0)
	put.call(&"wall", 1.0, 0.0, -2.0)
	put.call(&"wall", -1.0, 0.0, 2.0)
	put.call(&"wall", 1.0, 0.0, 2.0)
	for z: float in [-1.0, 1.0]:
		put.call(&"roof_steep", -1.0, 2.4, z, -90.0)
		put.call(&"roof_steep", 1.0, 2.4, z, 90.0)
	return parts


func _build() -> void:
	var building: Building = _main.building
	var player: Player = _main.player
	var spot := PilotBuild.find_spot(_main.world, building, _main.world.spawn_point())
	await _go(spot + Vector3(0, 0, -6), spot)
	building.set_active(true)
	await _wait(0.3)
	_check("vào được chế độ xây", building.active and player.local_input.building)
	building.set_active(false)
	for part in small_house():
		var cost: Dictionary[StringName, int] = PieceCatalog.find(part.id).cost
		var tries := 0
		while not player.state.can_afford(cost) and tries < 12:
			tries += 1
			var what := &"wood" if player.state.count_of(&"wood") < cost.get(&"wood", 0) else &"stone"
			await _chop(_nearest_plant(what))
			if not failures.is_empty():
				return
		if player.global_position.distance_to(spot) > 9.0 or player.global_position.distance_to(spot) < 4.5:
			await _go(spot + Vector3(0, 0, -6), spot)
		var why := building.try_build(part.id, spot + part.at, part.yaw, player.state)
		for turn in 3: # cây hay đá chắn chỗ: đốn đi rồi dựng tiếp, đúng như lời nhắc trong game
			if why != "Vướng cây hoặc đá":
				break
			var near: Array[PlantSpot] = _main.world.plants_near(spot + part.at, 5.0).filter(func(p: PlantSpot) -> bool:
				return HarvestRules.RULES.has(p.id()) and p.is_live() and not p.position in _skipped)
			if near.is_empty():
				break
			near.sort_custom(func(a: PlantSpot, b: PlantSpot) -> bool:
				return a.position.distance_squared_to(spot + part.at) < b.position.distance_squared_to(spot + part.at))
			await _chop(near[0])
			why = building.try_build(part.id, spot + part.at, part.yaw, player.state)
		_check("dựng %s: %s" % [part.id, why], why == "")
	_say("nhà xong: %s, còn %d gỗ %d đá" % [Saga.count_house(_main.state.structures), player.state.count_of(&"wood"), player.state.count_of(&"stone")])


func _rest() -> void:
	var fire: Vector3 = _main.building.hearth_point()
	_main.player.process_mode = Node.PROCESS_MODE_DISABLED
	_main.player.global_position = fire + Vector3(0.1, 0.1, -1.6)
	_main.player.process_mode = Node.PROCESS_MODE_INHERIT
	_main.player.reset_physics_interpolation()
	await _wait(0.5)
	_check("mái nhà che kín", _main.building.is_home(_main.player.global_position))


func _win_runes() -> void:
	for shrine in _saga.shrines:
		if shrine.mode == RuneShrine.Mode.EMPTY:
			continue
		await _go(_front(shrine, 11.0), shrine.global_position)
		_check("%s: rune chưa lấy được khi còn lính" % shrine.kind.place, shrine.mode == RuneShrine.Mode.GUARDED)
		if not died: # ngã xuống một lần giữa trận, rồi quay lại đánh tiếp
			died = true
			await _die_here()
			await _go(_front(shrine, 11.0), shrine.global_position)
		if not await _clear_guards(shrine):
			_fail("không hạ hết lính gác ở %s, còn %d" % [shrine.kind.place, shrine.guards_left])
			return
		await _go(_front(shrine, 1.25), shrine.global_position)
		await _wait(0.4)
		await _press_interact()
		var id := shrine.rune()
		await _until(func() -> bool: return _main.player.state.count_of(id) > 0, 5.0)
		_check("cầm được %s" % ItemCatalog.name_of(id), _main.player.state.count_of(id) == 1 and shrine.mode == RuneShrine.Mode.EMPTY)
		_main.save()


## Đánh như người chơi: áp sát chém, ở xa thì ném lửa. Máu, sức và aether được hồi liên tục.
func _clear_guards(shrine: RuneShrine) -> bool:
	var left := PATIENCE
	while shrine.guards_left > 0 and left > 0.0:
		left -= SCAN
		_heal()
		var foe := _nearest_guard(shrine)
		_intent = PlayerIntent.new()
		if foe == null:
			_face(shrine.global_position)
			_intent.move = Vector2(0, -1) if _main.player.global_position.distance_to(shrine.global_position) > 7.0 else Vector2.ZERO
		else:
			_face(foe.global_position)
			var away: float = _main.player.global_position.distance_to(foe.global_position)
			_intent.move = Vector2(0, -1) if away > 1.7 else Vector2.ZERO
			_intent.sprint = away > 6.0
			_intent.attack = away < 2.4 and Engine.get_physics_frames() % 9 == 0
			_intent.cast_slot = 1 if away > 5.0 and Engine.get_physics_frames() % 90 == 0 else -1
			if fmod(left, 9.0) < SCAN and away > 8.0: # vướng đá hay cây: đi bộ được phép thay bằng dịch chuyển
				await _go(foe.global_position + Vector3(1.6, 0, 0), foe.global_position)
		await get_tree().physics_frame
	_intent = PlayerIntent.new()
	return shrine.guards_left == 0


func _nearest_guard(shrine: RuneShrine) -> Creature:
	var best: Creature
	for foe: Creature in _main.creatures.camps.present(shrine.camp_id):
		if foe.is_alive() and (best == null or foe.global_position.distance_squared_to(_main.player.global_position) < best.global_position.distance_squared_to(_main.player.global_position)):
			best = foe
	return best


func _slay_giant() -> void:
	var arena: BossArena = _main.arena
	var player: Player = _main.player
	_check("tế đàn chịu nhận rune", arena.gate.call() == "")
	var toward := Vector3(-sin(arena._altar.rotation.y), 0, -cos(arena._altar.rotation.y))
	await _go(arena.global_position + toward * 1.9, arena.global_position)
	await _wait(0.4)
	await _press_interact()
	_check("gã khổng lồ thức dậy", await _until(func() -> bool: return arena.is_active(), 4.0))
	if _args.has("weak_giant"): # test: chỉ cần đúng đường kết trận, không cần cả ba pha
		await _until(func() -> bool: return arena.boss.is_fighting(), 12.0)
		arena.boss.vitals.health = 1.0
	var fighter := BossFighter.new(_main, 0.85)
	player.intent_source = func() -> PlayerIntent:
		_heal()
		return fighter.intent()
	await fighter.fight()
	player.intent_source = func() -> PlayerIntent: return _intent
	_intent = PlayerIntent.new()
	_say(fighter.report())
	_check("hạ được Hrímnir", _main.state.saga.won)


func _die_here() -> void:
	var player: Player = _main.player
	player.state.health = 0.0
	await _until(func() -> bool: return not player.is_alive(), 3.0)
	_check("sống lại sau khi ngã", await _until(func() -> bool: return player.is_alive(), 20.0))
	await _wait(1.0)
	_check("không rơi xuyên đất", player.global_position.y > _main.world.height_at(player.global_position.x, player.global_position.z) - 0.3)
	_check("khúc saga không đổi sau khi ngã", _saga.step() == &"runes")


# --- Lưu và nạp lại giữa chừng ---

func _reload(step: StringName) -> void:
	reloaded[step] = false
	_main.save()
	_say("lưu ở khúc %s: %d mảnh nhà, %d cây đã đốn, đứng ở %s" % [step, _main.state.structures.size(), _main.state.felled.size(), _main.player.global_position.round()])
	Vfx.renew()
	get_tree().reload_current_scene.call_deferred()
	await get_tree().create_timer(3600.0).timeout


## Vừa nạp xong: đứng trên đất, nhà còn nguyên, tiến độ còn nguyên.
func _inspect(step: StringName) -> void:
	var player: Player = _main.player
	var saved := SaveGame.read()
	var ground: float = _main.world.height_at(player.global_position.x, player.global_position.z)
	_check("nạp lại ở %s: đứng trên đất (%.2f m)" % [step, player.global_position.y - ground], player.global_position.y > ground - 0.3)
	_check("nạp lại ở %s: đủ %d mảnh nhà" % [step, saved.world.structures.size()], _main.building.stability.pieces.size() == saved.world.structures.size())
	_check("nạp lại ở %s: đúng khúc" % step, _saga.step() == step)
	reloaded[step] = true


func _begin_anew() -> void:
	if renewed:
		var player: Player = _main.player
		_check("ván mới từ đầu", _saga.step() == &"volva" and _main.state.structures.is_empty() and player.state.learned.is_empty())
		_check("bản cũ còn .old", FileAccess.file_exists(SaveGame.path + ".old"))
		print("ANEW ", "ĐẠT" if failures.is_empty() else "HỎNG")
		return
	renewed = true
	_main.save()
	_main.hud.set_paused(true)
	await get_tree().create_timer(0.3).timeout
	_main.hud._pause._ask(true)
	await get_tree().create_timer(0.3).timeout
	_main.hud._pause.new_saga.emit()
	await get_tree().create_timer(3600.0).timeout


# --- Xem từng cảnh ---

func jump(id: StringName) -> void:
	var state: WorldState = _main.state
	state.saga.step = String(id)
	state.saga.seen = ""
	var before := Saga.ORDER.find(id)
	state.saga.won = before > Saga.ORDER.find(&"altar")
	if before > Saga.ORDER.find(&"runes"):
		state.saga.taken = ItemCatalog.RUNES.map(func(rune: StringName) -> String: return String(rune))
	_saga._settle_rewards()
	_saga._dress_shrines()
	_saga._hush = float(_args.get("hush", 0.5))
	_main.world.blessing = 1.0 if id == &"free" else 0.0
	Events.saga_changed.emit()


func _measure_events() -> void:
	await _visit_volva()
	await _worst("yên cạnh bia", func() -> void: pass)
	await _worst("völva nói", func() -> void: _saga._stone.interact(_main.player))
	await _worst("sang khúc", func() -> void: _saga._advance())
	await jump(&"runes")
	var shrine := _saga.shrines[0]
	await _stand_pilot(_front(shrine, 5.0), shrine.global_position)
	await _wait(2.0)
	await _worst("yên cạnh bệ", _heal)
	await _worst("mở bệ", func() -> void:
		for foe: Creature in _main.creatures.camps.present(shrine.camp_id):
			foe.take_hit(HitInfo.create(_main.player, _main.player.faction, {&"spirit": 9999.0})))
	await _worst("lấy rune", func() -> void: shrine.interact(_main.player))
	await jump(&"crown")
	await _visit_volva()
	await _worst("cây sáng", func() -> void: _saga._advance(), 6.0)


func _worst(what: String, event: Callable, seconds := 2.0) -> void:
	var frames: Array[float] = []
	var end := Time.get_ticks_usec() + int(seconds * 1e6)
	var last := Time.get_ticks_usec()
	event.call()
	var call_cost := (Time.get_ticks_usec() - last) / 1000.0
	while Time.get_ticks_usec() < end:
		await get_tree().process_frame
		frames.append((Time.get_ticks_usec() - last) / 1000.0)
		last = Time.get_ticks_usec()
	var first: float = frames.slice(0, 3).max()
	frames.sort()
	print("HITCH %-14s gọi=%.1fms ba khung đầu=%.1f chậm nhất=%.1f trung vị=%.1f" % [what, call_cost, first, frames[-1], frames[frames.size() / 2]])


func _open_panels(names: PackedStringArray) -> void:
	var hud: Hud = _main.hud
	await _wait(1.5) # để camera và cỏ cây yên chỗ đã
	for panel in names:
		match panel:
			"f3": hud.toggle_debug()
			"satchel": hud._satchel.toggle()
			"build": _main.building.set_active(true)
			"pause", "ask":
				hud.set_paused(true)
				hud._pause._ask(panel == "ask")
			"notice": Events.notice.emit(ItemCatalog.find(&"rune_fire").description)
			"card": _saga.chapter_opened.emit(Saga.load_step(&"altar"), "Đã học phép Gungnir, bấm R")
			"dead": _main.player.die()


func _visit_volva() -> void:
	var stone: Node3D = _saga._stone
	var ahead := Vector3(IslandGenerator.TREE_DIR.x, 0, IslandGenerator.TREE_DIR.y)
	await _stand_pilot(_saga.volva.global_position.lerp(stone.global_position, 0.7) - ahead * float(_args.get("range", 3.2)), _saga.volva.global_position.lerp(stone.global_position, 0.6))
	await _wait(3.0)
	if _args.has("speak"):
		stone.interact(_main.player)
	await _wait(float(_args.get("at", 2.5)))


func _crown(seconds: float) -> void:
	await jump(&"crown")
	await _visit_volva()
	_main.player.camera_rig.pitch = deg_to_rad(float(_args.get("pitch", 16)))
	_saga._heard = true
	_saga._hush = 0.0
	await _until(func() -> bool: return _saga.step() == &"free", 5.0)
	await _wait(seconds)


func _visit_shrine(shrine: RuneShrine) -> void:
	if not _args.has("step"):
		await jump(&"runes")
	var spot := _front(shrine, float(_args.get("range", 9.0)), deg_to_rad(float(_args.get("bearing", 0))))
	await _stand_pilot(spot, shrine.global_position)
	await _wait(1.5)
	if _args.has("unseal") or _args.has("take"):
		for foe: Creature in _main.creatures.camps.present(shrine.camp_id):
			foe.take_hit(HitInfo.create(_main.player, _main.player.faction, {&"spirit": 9999.0}))
		await _wait(0.3)
	if _args.has("take"):
		await _wait(2.0)
		shrine.interact(_main.player)
	await _wait(float(_args.get("at", 0.5)))


## Dành cho chụp ảnh: Autopilot giữ hướng nhìn.
func _stand_pilot(at: Vector3, look: Vector3) -> void:
	var pilot: Autopilot = get_parent()
	pilot._place(at, atan2(at.x - look.x, at.z - look.z))
	await pilot._wait_for_ground()
	while _main.world.stats().pending > 0:
		await get_tree().process_frame


# --- Đồ nghề ---

func _front(shrine: RuneShrine, meters: float, bearing := 0.0) -> Vector3:
	return shrine.global_position + Vector3.FORWARD.rotated(Vector3.UP, shrine.rotation.y + bearing) * meters


func _go(at: Vector3, look: Vector3) -> void:
	var player: Player = _main.player
	_intent = PlayerIntent.new()
	player.process_mode = Node.PROCESS_MODE_DISABLED
	var ground: float = _main.world.height_at(at.x, at.z) + 0.05
	player.global_position = Vector3(at.x, maxf(ground, at.y if absf(at.y - ground) < 1.6 else ground), at.z)
	player.velocity = Vector3.ZERO
	_main.creatures.set_physics_process(false) # người đang đứng hình chờ đất, đừng để lính gác chém
	while not _main.world.is_solid_at(at) or _main.world.stats().pending > 0:
		await get_tree().process_frame
	_main.creatures.set_physics_process(true)
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.reset_physics_interpolation()
	_face(look)
	player.rotation.y = _intent.look_yaw
	await get_tree().physics_frame


func _face(look: Vector3) -> void:
	var to: Vector3 = look - _main.player.global_position
	_intent.look_yaw = atan2(-to.x, -to.z)
	_main.player.camera_rig.yaw = _intent.look_yaw


func _press_interact() -> void:
	_intent.interact = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	_intent.interact = false


func _heal() -> void:
	var state: PlayerState = _main.player.state
	if state.health > 0.0:
		state.health = state.max_health()
	state.stamina = state.max_stamina()
	state.aether = state.max_aether()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, true).timeout


func _until(done: Callable, seconds: float) -> bool:
	var left := seconds
	while left > 0.0:
		if done.call():
			return true
		await get_tree().physics_frame
		left -= SCAN
	return done.call()


static func _haste(speed: float) -> void:
	Engine.time_scale = speed
	Engine.physics_ticks_per_second = roundi(60.0 * speed)
	Engine.max_physics_steps_per_frame = 64


func _check(what: String, ok: bool) -> void:
	print("SAGA ", "ok   " if ok else "FAIL ", what)
	if not ok:
		failures.append(what)


func _fail(what: String) -> void:
	_check(what, false)


func _say(what: String) -> void:
	print("SAGA %6.1fs %s" % [Time.get_ticks_msec() / 1000.0, what])
