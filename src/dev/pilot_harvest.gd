class_name PilotHarvest
extends Node
## Thử chặt cây trên game thật: --harvest=pine_b (hoặc log, rock_a, pine_old...; đứng cạnh cây gần nhất loại đó)
## --blows=N (dừng sau N nhát, mặc định chặt tới đổ)  --after=GIÂY (đợi sau nhát cuối rồi mới chụp)
## --sideview=MÉT (máy ảnh riêng nhìn ngang)  --keep (không nhặt: đứng lùi ra)  --satchel (mở túi, cho sẵn đồ)
## --dropview=MÉT (nhìn gần đống đồ rơi, đi với --keep)
## --stumpview=MÉT (nhìn gần gốc còn lại)
## Luôn in khung hình chậm nhất trước và trong lúc chặt.

const SLOW := 14.0 ## ms

var _main: Node
var _took: PackedFloat32Array = []
var _slow: Array[String] = [] ## khung chậm: lúc nào, bao lâu, CPU tốn mấy, Harvest đang làm gì


func run(main: Node, args: Dictionary) -> void:
	_main = main
	if args.has("harvest"):
		await _chop(args)
	if args.has("satchel"):
		await _open_satchel()


func _chop(args: Dictionary) -> void:
	var player: Player = _main.player
	var spot := _nearest(StringName(args.harvest), int(args.get("skip", 0)))
	if spot == null:
		print("HARVEST không thấy ", args.harvest)
		return
	var side := Vector3.BACK.rotated(Vector3.UP, deg_to_rad(float(args.from))) if args.has("from") else _level_side(spot)
	_stand(spot.position + side * (HarvestRules.girth(spot) + 0.95), spot.position)
	player.process_mode = Node.PROCESS_MODE_DISABLED
	while not _main.world.is_solid_at(player.global_position) or _main.world.stats().pending > 0:
		await get_tree().process_frame
	player.process_mode = Node.PROCESS_MODE_INHERIT
	spot = _nearest(StringName(args.harvest), 0)
	await get_tree().create_timer(2.5).timeout
	if args.has("sideview"):
		_side_camera(spot, -side, float(args.sideview))
		await get_tree().create_timer(0.5).timeout
	var idle := await _worst(5.0)
	print("SLOW trước khi chặt (%s): " % _spread(), _slow)
	_slow.clear()
	var blows := int(args.get("blows", 99))
	var hits := 0
	var start := Time.get_ticks_msec()
	var worst := 0.0
	while hits < blows and spot.is_live() and Time.get_ticks_msec() - start < 25000:
		player.state.stamina = player.state.max_stamina()
		player.combat.combo.press()
		worst = maxf(worst, await _worst(0.05))
		hits = int(_main.harvest._wounds.get(spot.record.key, Vector2.ZERO).x)
	var after := float(args.get("after", 6.0))
	if args.has("keep"):
		var away := spot.position + side * 9.0
		_stand(away, spot.position)
	worst = maxf(worst, await _worst(after))
	print("SLOW trong lúc chặt (%s): " % _spread(), _slow)
	if args.has("dropview"):
		_look_at_drops(float(args.dropview))
		await get_tree().create_timer(0.3).timeout
	if args.has("stumpview"):
		_look_from_above(spot.position, float(args.stumpview))
		await get_tree().create_timer(0.3).timeout
	print("HARVEST %s size=%.2f felled=%s wood=%d stone=%d worst_idle=%.1fms worst_chop=%.1fms" % [spot.id(), spot.size, not spot.is_live(),
		player.state.count_of(&"wood"), player.state.count_of(&"stone"), idle, worst])


func _open_satchel() -> void:
	for id: StringName in [&"wood", &"stone", &"bone", &"rune_fire", &"giant_heart"]:
		var count := 1 if ItemCatalog.find(id).quest else randi_range(3, 30)
		_main.player.state.add_to_satchel(id, count)
		Events.item_gained.emit(id, count)
	var press := InputEventAction.new()
	press.action = &"satchel"
	press.pressed = true
	Input.parse_input_event(press)
	await get_tree().create_timer(0.5).timeout


func _stand(at: Vector3, look: Vector3) -> void:
	var player: Player = _main.player
	at.y = _main.world.height_at(at.x, at.z) + 0.05
	var yaw := atan2(at.x - look.x, at.z - look.z)
	player.global_position = at
	player.rotation.y = yaw
	player.camera_rig.yaw = yaw
	player.intent_source = func() -> PlayerIntent:
		var intent := PlayerIntent.new()
		intent.look_yaw = yaw
		return intent
	player.reset_physics_interpolation()


## Đứng ở phía đất ngang với gốc nhất.
func _level_side(spot: PlantSpot) -> Vector3:
	var best := Vector3.BACK
	var least := INF
	for i in 16:
		var side := Vector3.BACK.rotated(Vector3.UP, i * TAU / 16.0)
		var rise := 0.0
		for far: float in [1.2, 2.2, 3.5]:
			rise += absf(_main.world.height_at(spot.position.x + side.x * far, spot.position.z + side.z * far) - spot.position.y)
		if rise < least:
			least = rise
			best = side
	return best


## Cây đầu tiên loại này theo khoảng cách, bỏ qua skip cây.
func _nearest(id: StringName, skip: int) -> PlantSpot:
	var here: Vector3 = _main.player.global_position
	var found: Array = _main.world.plants_near(here, 250.0).filter(func(s: PlantSpot) -> bool: return s.id() == id)
	found.sort_custom(func(a: PlantSpot, b: PlantSpot) -> bool: return a.position.distance_squared_to(here) < b.position.distance_squared_to(here))
	return found[skip] if found.size() > skip else null


func _side_camera(spot: PlantSpot, toward: Vector3, meters: float) -> void:
	var camera := Camera3D.new()
	camera.fov = 60.0
	_main.add_child(camera)
	var middle := spot.position + toward * meters * 0.22 + Vector3.UP * meters * 0.22
	var at := middle + toward.rotated(Vector3.UP, PI * 0.5) * meters
	at.y = maxf(at.y, _main.world.height_at(at.x, at.z) + 1.0)
	camera.look_at_from_position(at, middle)
	camera.make_current()


## --dropview=MÉT: nhìn đống đồ đầu tiên còn trên đất.
func _look_at_drops(meters: float) -> void:
	for node in _main.harvest.get_parent().get_children():
		if node is Pickup and node.item:
			_look_from_above(node.global_position, meters)
			return


func _look_from_above(at: Vector3, meters: float) -> void:
	var camera := Camera3D.new()
	_main.add_child(camera)
	camera.look_at_from_position(at + Vector3(0.75, 0.6, 0.75) * meters, at)
	camera.make_current()


## Cây đang đổ ở chặng nào, nghiêng bao nhiêu: để biết khung chậm rơi vào lúc nào.
func _falling() -> String:
	for plant: FelledPlant in _main.harvest._falling:
		if not plant.is_idle():
			return "%s nghiêng %.2f, %.2fs" % [FelledPlant.Phase.keys()[plant.phase], plant._lean, plant._clock]
	return "không đổ"


## Phân bố thời gian khung hình từ lần hỏi trước.
func _spread() -> String:
	_took.sort()
	var n := _took.size()
	var text := "%d khung, giữa %.1f, p95 %.1f, p99 %.1f ms" % [n, _took[n / 2], _took[int(n * 0.95)], _took[int(n * 0.99)]]
	_took.clear()
	return text


func _worst(seconds: float) -> float:
	var end := Time.get_ticks_usec() + int(seconds * 1e6)
	var last := Time.get_ticks_usec()
	var worst := 0.0
	while last < end:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var took := (now - last) / 1000.0
		worst = maxf(worst, took)
		_took.append(took)
		if took > SLOW:
			_slow.append("%.1fs: %.1fms (cpu %.1f, vật lý %.1f) %s" % [now / 1e6, took, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, _falling()])
		last = now
	return worst
