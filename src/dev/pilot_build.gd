class_name PilotBuild
extends Node
## Dựng nhà bằng đúng đường đi của người chơi (luật, giá, độ vững) rồi đặt máy ảnh để chụp.
## --house (một nhà dài trên chỗ đất phẳng gần điểm xuất phát)  --homes=N (thêm N-1 nhà nữa để đo tải)
## --view=front|side|inside|gable|top|far (máy ảnh riêng) hoặc --view=door|room (camera người chơi, đứng trước cửa hoặc trong nhà)
## --unseen (ẩn mọi mảnh, để so chi phí cùng một chỗ đứng)
## --ghost=wall (vào chế độ xây, chọn mảnh; ngắm theo --pitch=ĐỘ --turn=ĐỘ)  --smash (gỡ một nền để xem sập)  --door (mở cửa)

const VIEWS := {
	"front": [Vector3(-5.5, 2.6, -11.0), Vector3(0, 2.0, 0)], "side": [Vector3(11.5, 3.6, -7.0), Vector3(0, 1.8, 0)],
	"inside": [Vector3(-1.4, 1.75, -2.5), Vector3(0.45, 1.1, 1.6)], "gable": [Vector3(0.9, 3.2, -8.5), Vector3(0, 3.3, 0)],
	"top": [Vector3(7.0, 9.5, 8.5), Vector3(0, 1.5, 0)], "far": [Vector3(-26, 8, -34), Vector3(0, 2, 0)],
}

var _main: Node
var _args: Dictionary
var _home := Transform3D()


func run(main: Node, args: Dictionary) -> void:
	_main = main
	_args = args
	for id: StringName in [&"wood", &"stone", &"resin", &"bone"]:
		_main.player.state.add_to_satchel(id, 5000)
	Events.notice.connect(func(text: String) -> void: print("NOTICE ", text))
	for i in int(args.get("homes", 1)):
		var spot := find_spot(_main.world, _main.building, _main.world.spawn_point(), i)
		if not spot.is_finite():
			print("HOUSE hết chỗ phẳng")
			break
		if i == 0:
			_home = Transform3D(Basis(), spot)
			await _walk_to(spot + Vector3(0, 0.5, -7))
		var start := Time.get_ticks_usec()
		var refused := raise_house(_main.building, _main.player.state, spot)
		print("HOUSE %d at=%s pieces=%d refused=%s %.1f ms" % [i, spot.round(), _main.building.stability.pieces.size(), refused, (Time.get_ticks_usec() - start) / 1000.0])
	await get_tree().create_timer(0.6).timeout
	if args.has("door"):
		for piece: Piece in _main.building.stability.pieces:
			if piece.prop is PieceDoor:
				piece.prop.interact(_main.player)
	if args.has("smash"):
		await _smash()
	if args.has("unseen"):
		_main.building.hide()
	_look(String(args.get("view", "front")))
	if args.has("ghost"):
		await _aim_ghost()


## Nhà dài 4 x 6 m. Trả về các mảnh bị từ chối.
static func raise_house(building: Building, payer: PlayerState, at: Vector3) -> Array[String]:
	var refused: Array[String] = []
	for part in house_plan():
		var why := building.try_build(part.id, at + part.at, part.yaw, payer)
		if why != "":
			refused.append("%s: %s" % [part.id, why])
	return refused


## Cửa quay về -Z. Toạ độ tính từ giữa mặt sàn.
static func house_plan() -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	var put := func(id: StringName, x: float, y: float, z: float, yaw := 0.0) -> void:
		parts.append({"id": id, "at": Vector3(x, y, z), "yaw": deg_to_rad(yaw)})
	for z: float in [-2.0, 0.0, 2.0]:
		for x: float in [-1.0, 1.0]:
			put.call(&"foundation", x, 0.0, z)
	for x: float in [-2.0, 2.0]:
		for z: float in [-3.0, 3.0]:
			put.call(&"post", x, 0.0, z)
	for z: float in [-2.0, 0.0, 2.0]:
		put.call(&"wall_window" if z == 0.0 else &"wall", -2.0, 0.0, z, 90.0)
		put.call(&"wall_window" if z == 0.0 else &"wall", 2.0, 0.0, z, -90.0)
	put.call(&"wall_door", -1.0, 0.0, -3.0)
	put.call(&"door", -1.0, 0.0, -3.0)
	put.call(&"wall_window", 1.0, 0.0, -3.0)
	put.call(&"wall", -1.0, 0.0, 3.0)
	put.call(&"wall", 1.0, 0.0, 3.0)
	for z: float in [-1.0, 1.0]:
		for x: float in [-1.0, 1.0]:
			put.call(&"beam", x, 2.4, z)
	for z: float in [-3.0, 3.0]:
		put.call(&"gable_steep", -1.0, 2.4, z)
		put.call(&"gable_steep", 1.0, 2.4, z, 180.0)
	for z: float in [-2.0, 0.0, 2.0]:
		put.call(&"roof_steep", -1.0, 2.4, z, -90.0)
		put.call(&"roof_steep", 1.0, 2.4, z, 90.0)
	for z: float in [-2.0, 0.0, 2.0]:
		put.call(&"roof_ridge", 0.0, 4.8, z, 90.0)
	put.call(&"dragon_head", 0.0, 4.8, -3.0)
	put.call(&"dragon_head", 0.0, 4.8, 3.0, 180.0)
	put.call(&"hearth", 0.0, 0.02, 0.5)
	put.call(&"bed", 1.2, 0.02, 1.75, 180.0)
	put.call(&"table", -1.4, 0.02, 1.9, 90.0)
	put.call(&"bench", -0.65, 0.02, 1.95, 90.0)
	put.call(&"torch", 1.55, 0.02, -2.5)
	put.call(&"banner", -0.9, 1.55, 2.9)
	return parts


## Chỗ đất thoải, trống, được phép dựng, gần điểm cho trước nhất.
static func find_spot(world: Node, building: Building, around: Vector3, skip := 0) -> Vector3:
	var def := PieceCatalog.find(&"foundation")
	for ring in 40:
		for i in 24:
			var flat := Vector2(around.x, around.z) + Vector2.from_angle(i * TAU / 24.0) * (16.0 + ring * 3.0)
			var low := INF
			var high := -INF
			for x: float in [-2.0, 0.0, 2.0]:
				for z: float in [-3.0, -1.0, 1.0, 3.0]:
					var height: float = world.height_at(flat.x + x, flat.y + z)
					low = minf(low, height)
					high = maxf(high, height)
			if low < 1.5 or high - low > 0.9:
				continue
			var spot := Vector3(flat.x, high + 0.12, flat.y)
			if building.rules.zones.any(func(zone: Dictionary) -> bool: return flat.distance_to(zone.at) < zone.radius + 5.0):
				continue
			if house_plan().any(func(part: Dictionary) -> bool:
					return part.id == def.id and building.rules.judge(BuildPlan.make(def, spot + part.at, 0.0)).refusal != ""):
				continue
			if skip == 0:
				return spot
			skip -= 1
	return Vector3.INF


func _walk_to(at: Vector3) -> void:
	var player: Player = _main.player
	at.y = _main.world.height_at(at.x, at.z) + 0.1
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.global_position = at
	while not _main.world.is_solid_at(at) or _main.world.stats().pending > 0:
		await get_tree().process_frame
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.reset_physics_interpolation()
	await get_tree().physics_frame


func _look(view: String) -> void:
	var player: Player = _main.player
	if VIEWS.has(view):
		var camera := Camera3D.new()
		camera.fov = 72.0 if view == "inside" else 55.0
		_main.add_child(camera)
		camera.look_at_from_position(_home * VIEWS[view][0], _home * VIEWS[view][1])
		camera.make_current()
		if view == "inside":
			player.global_position = _home * Vector3(-0.2, 0.1, -1.7)
			_face(player, PI)
	elif view == "room":
		player.global_position = _home * Vector3(-0.9, 0.1, -1.9)
		_face(player, PI + 0.35)
	else:
		player.global_position = _home * Vector3(-0.6, 0.6, -7.5)
		_face(player, PI)
	player.reset_physics_interpolation()


func _face(player: Player, yaw: float) -> void:
	yaw += deg_to_rad(float(_args.get("turn", 0)))
	player.rotation.y = yaw
	player.camera_rig.yaw = yaw
	player.camera_rig.pitch = deg_to_rad(float(_args.get("pitch", -10)))
	_args["yaw"] = rad_to_deg(yaw)
	get_parent()._yaw = yaw


func _aim_ghost() -> void:
	await get_tree().create_timer(0.8).timeout
	var building: Building = _main.building
	building.select(StringName(_args.ghost))
	building.set_active(true)
	await get_tree().create_timer(0.6).timeout
	var plan := building.plan
	var view: Transform3D = _main.player.camera_rig.camera.global_transform
	var start := Time.get_ticks_usec()
	for i in 50:
		building.aim.plan(building.selected(), view.origin, -view.basis.z, _main.player)
	print("AIM %.2f ms mỗi tick" % ((Time.get_ticks_usec() - start) / 50000.0))
	print("GHOST %s" % ("không" if plan == null else "%s at=%s yaw=%.0f snapped=%s support=%d '%s'" % [
		plan.def.id, (plan.origin - _home.origin).snappedf(0.01), rad_to_deg(plan.yaw), plan.snapped, plan.support, plan.refusal]))


func _smash() -> void:
	var building: Building = _main.building
	for piece: Piece in building.stability.pieces.duplicate():
		if piece.def.category < 3 and piece.def.id != &"foundation" and piece.at.origin.x > _home.origin.x and piece.batch:
			building.dismantle(piece, _main.player.state)
	print("SMASH còn %d mảnh" % building.stability.pieces.size())
	await get_tree().create_timer(float(_args.get("fall", 0.35))).timeout
