extends SceneTree
## Test thức ăn, túi đồ, khiên rune, Ướt và Nghỉ Ngơi. Phần lớn là dữ liệu thuần nên không cần chờ vật lý.

var _failures := 0
var _def: CharacterDef


## Thế giới giả: chỉnh được mưa.
class FakeSky extends Node3D:
	var wet := 0.0

	func rain() -> float:
		return wet

	func water_height_at(_x: float, _z: float) -> float:
		return -INF


class Fire extends Node3D:
	var lit := true

	func is_lit() -> bool:
		return lit


class Furniture extends Node3D:
	var comfort_kind: StringName
	var comfort_points: int


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	_def = load("res://data/characters/einherjar.tres")
	for test: Callable in [
		_test_catalog, _test_food_caps, _test_proportion, _test_fade_and_expiry, _test_three_slots, _test_refresh,
		_test_regen, _test_ward, _test_aether, _test_round_trip, _test_bad_data, _test_revive, _test_effects,
		_test_shelter_and_wet, _test_rested,
	]:
		print("\n", test.get_method())
		await test.call()
	print("\n%s (%d lỗi)" % ["ĐẠT" if _failures == 0 else "HỎNG", _failures])
	quit(1 if _failures > 0 else 0)


func _state() -> PlayerState:
	var s := PlayerState.new(_def)
	for id in FoodCatalog.ORDER:
		s.satchel[id] = 5
	return s


func _pass(s: PlayerState, seconds: float, step := 0.5) -> void:
	for i in roundi(seconds / step):
		s.tick(step)


func _test_catalog() -> void:
	for id in FoodCatalog.ORDER:
		var food := FoodCatalog.find(id)
		_check("món %s đủ dữ liệu" % id, food != null and food.id == id and food.display_name != "" and food.duration > 0.0)
		_check("món %s có model" % id, ResourceLoader.exists("res://assets/models/food_%s.glb" % id))
	_check("món lạ", FoodCatalog.find(&"../../x") == null)
	_check("túi khởi đầu có vài món", PlayerState.new(_def).satchel.values().reduce(func(a: int, b: int) -> int: return a + b) >= 4)


func _test_food_caps() -> void:
	var s := _state()
	var meat := FoodCatalog.find(&"meat")
	_check("ăn được", s.eat(&"meat"))
	_near("giới hạn máu", s.max_health(), _def.max_health + meat.max_health, 0.001)
	_near("giới hạn thể lực", s.max_stamina(), _def.max_stamina + meat.max_stamina, 0.001)
	_check("bớt một món trong túi", s.satchel[&"meat"] == 4)
	s.satchel[&"honey"] = 0
	_check("hết trong túi thì không ăn được", not s.eat(&"honey") and s.satchel[&"honey"] == 0)


func _test_proportion() -> void:
	var s := _state()
	s.health = _def.max_health * 0.5
	s.eat(&"meat")
	_near("nửa máu vẫn là nửa máu", s.health / s.max_health(), 0.5, 0.001)
	s.health = 0.0
	_check("người chết không ăn", not s.eat(&"honey") and s.foods.size() == 1)


func _test_fade_and_expiry() -> void:
	var s := _state()
	s.eat(&"meat")
	var meat := FoodCatalog.find(&"meat")
	var full := s.max_health()
	_pass(s, meat.duration * 0.74)
	_near("ba phần tư đầu còn nguyên", s.max_health(), full, 0.001)
	var last := s.max_health()
	var biggest := 0.0
	while not s.foods.is_empty():
		s.tick(0.5)
		biggest = maxf(biggest, last - s.max_health())
		_failures += int(s.health > s.max_health() + 0.001)
		last = s.max_health()
	_check("nhạt dần, không tụt bậc (lớn nhất %.2f)" % biggest, biggest > 0.0 and biggest < 0.5)
	_near("hết hạn thì về gốc", s.max_health(), _def.max_health, 0.001)
	_near("máu đầy vẫn đầy", s.health, _def.max_health, 0.1)


func _test_three_slots() -> void:
	var s := _state()
	_check("ba món khác nhau", s.eat(&"meat") and s.eat(&"honey") and s.eat(&"soup"))
	_check("món thứ tư bị từ chối, không mất đồ", not s.eat(&"mead") and s.satchel[&"mead"] == 5 and s.foods.size() == 3)
	_pass(s, FoodCatalog.find(&"soup").duration + 1.0)
	_check("có chỗ thì lại ăn được", s.eat(&"mead"))


func _test_refresh() -> void:
	var s := _state()
	s.eat(&"honey")
	var honey := FoodCatalog.find(&"honey")
	_check("vừa ăn xong thì chưa ăn lại", not s.eat(&"honey"))
	_pass(s, honey.duration * 0.49)
	_check("quá nửa vẫn chưa", not s.eat(&"honey"))
	_pass(s, honey.duration * 0.03)
	_check("dưới nửa thì được, không chiếm thêm ô", s.eat(&"honey") and s.foods.size() == 1)
	_near("thời gian đầy lại", s.foods[0].left, honey.duration, 0.001)


func _test_regen() -> void:
	var plain := _state()
	var fed := _state()
	fed.eat(&"soup")
	plain.health = 10.0
	fed.health = 10.0
	_pass(plain, 5.0)
	_pass(fed, 5.0)
	_near("súp hồi máu thêm", fed.health - plain.health, FoodCatalog.find(&"soup").health_regen * 5.0, 0.01)
	var wet := _state()
	wet.status.apply(load("res://data/effects/wet.tres"))
	wet.stamina = 10.0
	wet.tick(1.0)
	_near("ướt thì thể lực hồi một nửa", wet.stamina - 10.0, _def.stamina_regen * 0.5, 0.01)


func _test_ward() -> void:
	var s := _state()
	s.ward = 20.0
	s.ward_time = 1.0
	_near("khiên rune chịu trước", s.absorb(12.0), 0.0, 0.0)
	_near("còn lại", s.ward, 8.0, 0.001)
	_pass(s, 1.0)
	_check("hết giờ thì tan", s.ward == 0.0 and s.ward_time == 0.0)


func _test_aether() -> void:
	var s := _state()
	_check("đủ aether", s.try_spend_aether(_def.max_aether))
	_check("thiếu thì từ chối, không trừ", not s.try_spend_aether(1.0) and s.aether == 0.0)


func _test_round_trip() -> void:
	var s := _state()
	s.eat(&"meat")
	s.eat(&"mushroom")
	_pass(s, 30.0)
	s.status.apply(load("res://data/effects/rested.tres"), 300.0)
	s.ward = 14.5
	s.ward_time = 6.25
	s.health = 33.0
	s.try_spend_aether(4.0)
	var copy := PlayerState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())), _def)
	_check("khứ hồi qua JSON", copy.to_dict() == s.to_dict())
	_near("giới hạn từ thức ăn còn nguyên", copy.max_aether(), s.max_aether(), 0.001)
	_near("trạng thái còn nguyên", copy.status.time_left(&"rested"), 300.0, 0.001)


func _test_bad_data() -> void:
	var s := PlayerState.from_dict({
		"health": 9999, "ward": -5, "foods": {"meat": 99999.0, "gold": 5.0, "honey": -3.0},
		"satchel": {"meat": -2, "../x": 4}, "status": {"../wet": 3.0},
	}, _def)
	_check("món lạ và món hết hạn bị bỏ", s.foods.size() == 1 and s.foods[0].left == s.foods[0].def.duration)
	_near("máu bị kẹp", s.health, s.max_health(), 0.0)
	_check("túi và khiên không âm", s.satchel == {&"meat": 0} and s.ward == 0.0 and s.status.defs().is_empty())


func _test_revive() -> void:
	var s := _state()
	s.eat(&"meat")
	s.health = 0.0
	s.ward = 5.0
	s.revive()
	_check("sống lại với bụng rỗng", s.foods.is_empty() and s.ward == 0.0 and s.health == _def.max_health)
	_check("túi đồ giữ nguyên", s.satchel[&"meat"] == 4)


func _test_effects() -> void:
	var wet: EffectDef = load("res://data/effects/wet.tres")
	_check("Ướt: lửa yếu, sét mạnh", wet.modifiers[&"resist_fire"] == 0.75 and wet.modifiers[&"resist_lightning"] == 1.35)
	for file in ResourceLoader.list_directory("res://data/effects"):
		var def := load("res://data/effects/" + file) as EffectDef
		_check("%s nạp lại được theo id" % file, def != null and String(def.id) + ".tres" == file)


func _test_shelter_and_wet() -> void:
	var sky := FakeSky.new()
	var player: CharacterBody3D = await _place(sky)
	_scan(player)
	_check("trời quang thì khô", not player.state.status.has(&"wet"))
	sky.wet = 0.8
	_scan(player)
	_check("mưa không mái thì ướt", player.state.status.has(&"wet"))
	player.state.status.remove(&"wet")
	var roof := _roof(sky)
	await physics_frame
	await physics_frame
	_check("nhận ra mái che dù có lỗ khói", player.survival.is_sheltered())
	_scan(player)
	_check("dưới mái thì không ướt", not player.state.status.has(&"wet"))
	roof.free()
	player.mode = player.Mode.SWIM
	sky.wet = 0.0
	_scan(player)
	_check("bơi thì ướt", player.state.status.has(&"wet"))
	sky.queue_free()


func _test_rested() -> void:
	var sky := FakeSky.new()
	var player: CharacterBody3D = await _place(sky)
	var fire := Fire.new()
	fire.add_to_group(&"hearth")
	fire.position = Vector3(1.5, 0, 0)
	sky.add_child(fire)
	_scan(player)
	_check("có lửa mà không mái thì chưa nghỉ", not player.state.status.has(&"rested"))
	_roof(sky)
	await physics_frame
	await physics_frame
	fire.lit = false
	_scan(player)
	_check("lửa tắt thì chưa nghỉ", not player.state.status.has(&"rested"))
	fire.lit = true
	player.state.status.apply(load("res://data/effects/wet.tres"))
	_scan(player)
	_near("nghỉ cơ bản", player.state.status.time_left(&"rested"), 240.0, 0.001)
	_check("lửa hong khô", not player.state.status.has(&"wet"))
	for spec: Array in [[&"bed", 1, 2.0], [&"bed", 2, 3.0], [&"table", 1, 2.0], [&"trophy", 5, 30.0]]:
		var item := Furniture.new()
		item.comfort_kind = spec[0]
		item.comfort_points = spec[1]
		item.position = Vector3(0, 0, spec[2])
		item.add_to_group(&"comfort")
		sky.add_child(item)
	_check("mỗi loại tính một lần, xa quá không tính", player.survival.comfort() == 3)
	_scan(player)
	_near("tiện nghi kéo dài thời gian", player.state.status.time_left(&"rested"), 240.0 + 180.0, 0.001)
	sky.queue_free()


func _place(sky: Node3D) -> CharacterBody3D:
	root.add_child(sky)
	var player: CharacterBody3D = load("res://scenes/player.tscn").instantiate()
	player.is_local = false
	sky.add_child(player)
	player.set_physics_process(false) # tự gọi survival.tick để không phụ thuộc nhịp vật lý
	player.setup(sky)
	await physics_frame
	return player


func _scan(player: CharacterBody3D) -> void:
	player.survival.tick(1.0)


## Mái 6 x 6 m có lỗ khói 0,6 m ở giữa.
func _roof(sky: Node3D) -> StaticBody3D:
	var roof := StaticBody3D.new()
	for side: float in [-1.0, 1.0]:
		for along: Array in [[Vector3(side * 1.65, 3, 0), Vector3(2.7, 0.1, 6)], [Vector3(0, 3, side * 1.65), Vector3(0.6, 0.1, 2.7)]]:
			var collider := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = along[1]
			collider.shape = box
			collider.position = along[0]
			roof.add_child(collider)
	sky.add_child(roof)
	return roof


func _near(what: String, value: float, expected: float, tolerance: float) -> void:
	_check("%s: %.3f (mong %.3f ± %.3f)" % [what, value, expected, tolerance], absf(value - expected) <= tolerance)


func _check(what: String, passed: bool) -> void:
	print("  %s %s" % ["ok  " if passed else "FAIL", what])
	if not passed:
		_failures += 1
