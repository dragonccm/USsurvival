extends Node
## Thân của test_saga.gd. Main thật, bot chơi bằng ý định của người chơi (SagaPilot), sau mỗi khúc lưu rồi dựng lại cả cảnh.
## Chỉ hai chỗ được ăn gian: đi bộ thay bằng dịch chuyển, và Hrímnir chỉ còn 1 máu.

const HASTE := 8.0
const SEEDS: Array[int] = [1, 2, 3, 4, 5, 6, 7, 1337]
const SEED := 1337

var _failed := 0
var _main: Node
var _save := ""
var _notices: Array[String] = []


func _ready() -> void:
	# Main phải tưởng mình đang chạy thử, và phải ghi vào chỗ tạm: không bao giờ được chạm file lưu của người chơi.
	_save = OS.get_temp_dir().path_join("norse_saga_test_%d.json" % OS.get_process_id())
	SaveGame.path = _save
	DevArgs.forced = {"save": _save, "seed": str(SEED)}
	Events.notice.connect(func(text: String) -> void: _notices.append(text))
	seed(7)
	_test_data()
	_test_sites()
	_test_count_house()
	SagaPilot._haste(HASTE)
	await _open()
	_test_start()
	_test_locked()
	await _test_chain()
	await _test_free()
	await _test_broken_save()
	SagaPilot._haste(1.0)
	await _close()
	for tail: String in ["", ".bak", ".tmp", ".old"]:
		if FileAccess.file_exists(_save + tail):
			DirAccess.remove_absolute(_save + tail)
	print("\n%s (%d lỗi)" % ["ĐẠT" if _failed == 0 else "HỎNG", _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _check(what: String, ok: bool, detail: Variant = "") -> void:
	print("  %s %s %s" % ["ok  " if ok else "FAIL", what, detail])
	_failed += int(not ok)


func _test_data() -> void:
	print("\n_test_data")
	for id in Saga.ORDER:
		var step := Saga.load_step(id)
		var whole: bool = step.id == id and step.title != "" and step.chapter != "" and step.verse != "" and step.whisper != ""
		_check("khúc %s đủ lời" % id, whole and (id == &"free") == (step.task == "") and (id == &"free") == step.needs.is_empty())


## Mỗi seed: ba nơi khác nhau, đi bộ tới được, khô ráo, đất đủ phẳng, không dính đấu trường và đền; chạy lại ra y hệt.
func _test_sites() -> void:
	print("\n_test_sites")
	for s in SEEDS:
		var first := _sites(s)
		var ok: bool = first.sites.size() == 3 and str(first.sites) == str(_sites(s).sites)
		var generator: IslandGenerator = first.generator
		var notes: Array[String] = []
		for i: int in first.sites.size():
			var at: Vector3 = first.sites[i]
			var rough := RuneSites.roughness(generator, at)
			var arena := Vector2(at.x - first.arena.x, at.z - first.arena.z).length()
			var next: Vector3 = first.sites[(i + 1) % 3]
			var apart := Vector2(at.x - next.x, at.z - next.z).length()
			var walk := ArenaSite.is_reachable(generator, first.spawn, at, RuneSites.REACH)
			ok = ok and at.y > 1.5 and rough < RuneSites.ROUGH_LIMIT and arena > BossArena.RADIUS + 15.0 and apart > 55.0 and walk \
				and Vector2(at.x, at.z).distance_to(generator.ruin_center) > 40.0
			notes.append("%.0f m gồ ghề %.1f cao %.1f đấu trường %.0f kế %.0f đền %.0f đi được %s" % [Vector2(at.x - first.spawn.x, at.z - first.spawn.z).length(), rough, at.y, arena, apart, Vector2(at.x, at.z).distance_to(generator.ruin_center), walk])
		_check("seed %d" % s, ok, notes)


func _sites(s: int) -> Dictionary:
	var generator := IslandGenerator.new(s)
	var spawn := generator.spawn_point()
	# Cùng thứ tự với Main._ready(): trại khởi đầu, rồi đấu trường, rồi mới tới trại quái. _test_start so lại với game thật.
	var home: Vector3 = CampSite.find(generator).at
	generator.clearings.append(Vector3(home.x, home.z, Camp.CLEARING))
	generator.pads.append(Vector4(home.x, home.z, home.y, Camp.CLEARING))
	var arena := ArenaSite.find(generator, spawn)
	generator.pads.append(Vector4(arena.x, arena.z, arena.y, ArenaSite.FLAT))
	generator.clearings.append(Vector3(arena.x, arena.z, ArenaSite.FLAT + 3.0))
	var ground := GroundMap.new(Heights.new(generator))
	var camps := CampPlanner.plan(s, spawn, ground, generator)
	var sites: Array[Vector3] = []
	for id in RuneSites.pick(camps, generator, spawn):
		sites.append(camps[id].at)
	return {"generator": generator, "spawn": spawn, "arena": arena, "sites": sites}


## Thứ duy nhất GroundMap cần ở World.
class Heights extends Node:
	var generator: IslandGenerator

	func _init(from: IslandGenerator) -> void:
		generator = from

	func height_at(x: float, z: float) -> float:
		return generator.surface_height(x, z)


func _test_count_house() -> void:
	print("\n_test_count_house")
	var pieces: Array[Dictionary] = []
	for part in SagaPilot.small_house():
		pieces.append({"id": String(part.id)})
	var have := Saga.count_house(pieces)
	var need := Saga.load_step(&"house").needs
	_check("nhà nhỏ nhất đủ điều kiện", need.keys().all(func(id: StringName) -> bool: return have[id] >= need[id]), have)
	_check("mọi mảnh kể tên đều có thật", (Saga.FLOORS + Saga.WALLS + Saga.ROOFS).all(func(id: StringName) -> bool: return PieceCatalog.find(id) != null))


func _test_start() -> void:
	print("\n_test_start")
	var now: Dictionary = _main.saga.current()
	_check("bắt đầu ở völva, có nơi để tới", _main.saga.step() == &"volva" and now.target is Vector3 and now.title != "" and now.progress == [0, 1], now.progress)
	var planned: Array[Vector3] = _sites(SEED).sites
	_check("bệ đứng đúng chỗ phép tính của _test_sites", range(3).all(func(i: int) -> bool:
		return Vector2(planned[i].x, planned[i].z).is_equal_approx(Vector2(_main.saga.shrines[i].global_position.x, _main.saga.shrines[i].global_position.z))))
	_check("ba bệ rune ngủ yên", _main.saga.shrines.size() == 3 and _main.saga.shrines.all(func(s: RuneShrine) -> bool: return s.mode == RuneShrine.Mode.ASLEEP))
	var rich := PlayerState.new(_main.player.def)
	rich.add_to_satchel(&"stone", 50)
	rich.add_to_satchel(&"wood", 50)
	var why: String = _main.building.try_build(&"foundation", _main.saga.shrines[0].global_position, 0.0, rich)
	_check("không ai dựng nhà trên bệ rune", "Đất của người chết" in why and _main.state.structures.is_empty(), why)


## Chưa tới lượt thì rune không cho lấy, tế đàn không cho gọi.
func _test_locked() -> void:
	print("\n_test_locked")
	_notices.clear()
	_main.saga.shrines[0].interact(_main.player)
	_check("bệ ngủ chỉ nói, không cho rune", _main.player.state.count_of(&"rune_fire") == 0 and _notices.size() == 1, _notices)
	_check("tế đàn từ chối", _main.arena.gate.call() != "", _main.arena.gate.call())
	_main.player.state.add_to_satchel(&"rune_fire")
	_check("có rune trong túi nhưng sai khúc vẫn từ chối", _main.arena.gate.call() != "")
	_main.player.state.satchel.erase(&"rune_fire")


func _test_chain() -> void:
	print("\n_test_chain")
	SagaPilot.died = false
	for step in Saga.ORDER:
		if step == &"free":
			break
		if _main.saga.step() != step:
			_check("tới khúc %s" % step, false, _main.saga.step())
			return
		var pilot := SagaPilot.new()
		_main.add_child(pilot)
		pilot.setup(_main, {"weak_giant": ""})
		await pilot.play_step()
		_check("xong khúc %s" % step, pilot.failures.is_empty(), pilot.failures)
		if not pilot.failures.is_empty():
			return
		await _reopen()


## Dựng lại từ file lưu: đứng trên đất, nhà còn, túi còn, đúng khúc, đúng phép.
func _reopen() -> void:
	_main.save()
	var before := _summary()
	await _close()
	await _open()
	var after := _summary()
	_check("nạp lại ở %s y như lúc lưu" % before.step, str(before) == str(after), "" if str(before) == str(after) else "\n    %s\n    %s" % [before, after])
	var player: Player = _main.player
	var from := player.global_position
	var low := INF
	for i in 20: # nhìn suốt một giây, không chỉ lúc cuối: Player tự kéo người lọt đất lên lại
		await _seconds(0.05)
		var at := player.global_position
		low = minf(low, at.y - _main.world.height_at(at.x, at.z)) # đất NGAY DƯỚI CHÂN: lưu ở vách dốc thì có thể trượt xuống vài mét
	_check("đứng trên đất", low > -0.3 and low < 3.0, "thấp nhất %.2f m so với đất, trượt %.1f m" % [low, player.global_position.distance_to(from)])


func _summary() -> Dictionary:
	var satchel: Dictionary = _main.player.state.satchel.duplicate()
	satchel.sort()
	return {"step": _main.saga.step(), "satchel": satchel, "spells": _main.player.state.learned, "taken": _main.state.saga.taken,
		"pieces": _main.building.stability.pieces.size(), "felled": _main.state.felled.size(),
		"shrines": _main.saga.shrines.map(func(s: RuneShrine) -> int: return s.mode)}


func _test_free() -> void:
	print("\n_test_free")
	_check("saga khép lại, không còn nhiệm vụ", _main.saga.step() == &"free" and _main.saga.current().is_empty())
	_check("tán cây sáng mãi sau khi nạp lại", _main.world.blessing == 1.0 and _main.state.weather_id != &"crownlight")
	_check("gọi lại Hrímnir được", _main.arena.gate.call() == "")
	_check("còn giữ trái tim, ba rune, hai phép", _main.player.state.count_of(&"giant_heart") == 1 and _main.player.caster.slots.size() == 6)


## File lưu của bản cũ (saga rỗng) hay bị sửa hỏng vẫn vào được game.
func _test_broken_save() -> void:
	print("\n_test_broken_save")
	for bad: Dictionary in [{}, {"step": 5, "seen": [], "wood": "x", "stone": null, "slain": 3, "taken": "rune_fire"}, {"step": "runes", "taken": ["rune_frost", "gì đó"]}]:
		_main.state.saga = bad
		_main.player.state.satchel.erase(&"rune_frost")
		_main.save()
		await _close()
		await _open()
		var saga: Dictionary = _main.state.saga
		var wanted := &"runes" if bad.get("step") is String else &"volva"
		_check("sửa được %s" % [bad], _main.saga.step() == wanted and saga.taken is Array and saga.slain is Dictionary, saga)
	_check("rune đã nhận mà mất khỏi túi thì trả lại", _main.state.saga.taken == ["rune_frost"] and _main.player.state.count_of(&"rune_frost") == 1)
	_check("bệ đã trống vẫn trống", _main.saga.shrines[1].mode == RuneShrine.Mode.EMPTY and _main.saga.shrines[0].mode == RuneShrine.Mode.GUARDED)


# --- Đóng mở cảnh ---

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


func _seconds(time: float) -> void:
	await get_tree().create_timer(time, true, true).timeout
