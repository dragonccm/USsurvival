extends Node
## Ghép thế giới, người chơi và HUD; giữ nhịp thời gian. Không chứa luật chơi.

const DEFAULT_SEED := 1337
const RESPAWN_DELAY := 4.0 ## đủ để đọc màn hình ngã xuống
const AUTOSAVE := 60.0 ## giây
const PLAYER_SCENE := preload("res://scenes/player.tscn")

var state := WorldState.new()
var player: Player
var weather: WeatherDirector
var camp: Camp
var creatures: Creatures
var wildlife: Wildlife
var harvest := Harvest.new()
var building := Building.new()
var arena := BossArena.new()
var saga := Saga.new()
var crafting := Crafting.new()
var nature := Nature.new()

var _persist := false ## chạy thử với tham số thì không đụng tới file lưu của người chơi
var _save_wait := AUTOSAVE
var _settled := false ## thế giới đã sẵn sàng: từ đây mới có gì đáng lưu
var _save_failed := false
var _anchor := Marker3D.new() ## chỗ sắp hồi sinh, để nạp đất trước

@onready var world: World = $World
@onready var hud: Hud = $Hud
@onready var loading: CanvasLayer = $Loading


func _ready() -> void:
	var args := DevArgs.parse()
	_persist = args.is_empty() or args.has("save")
	if args.has("save"):
		SaveGame.path = args.save
	var saved := SaveGame.read() if _persist else {}
	if saved:
		state = WorldState.from_dict(saved.world)
	else:
		state.world_seed = int(args.get("seed", DEFAULT_SEED))
		state.time_of_day = float(args.get("time", 8.5))
	weather = WeatherDirector.new(state.world_seed)

	player = PLAYER_SCENE.instantiate()
	# Đứng yên đến khi đất dưới chân có va chạm, nếu không sẽ rơi xuyên địa hình.
	player.process_mode = Node.PROCESS_MODE_DISABLED
	world.setup(state)
	camp = Camp.new()
	add_child(camp)
	camp.setup(world)
	add_child(arena)
	arena.setup(world)
	add_child(harvest)
	harvest.setup(world, state)
	add_child(building)
	building.setup(world, state)
	add_child(nature)
	nature.setup(world, state, building)
	nature.set_physics_process(false)
	add_child(_anchor)
	creatures = Creatures.new()
	add_child(creatures)
	creatures.set_physics_process(false) # chỉ khoá nhịp sống; việc dựng sẵn model vẫn chạy sau màn hình chờ
	creatures.setup(world, state)
	wildlife = Wildlife.new()
	add_child(wildlife)
	wildlife.set_physics_process(false)
	wildlife.setup(world, state, _no_wildlife())
	add_child(player)
	player.global_position = world.spawn_point()
	if saved:
		_restore_player(saved)
	player.setup(world)
	nature.set_player(player)
	player.caster.creatures = creatures
	player.caster.world = world
	world.set_focus(player)
	creatures.set_focus(player)
	wildlife.set_focus(player)
	player.harvest = harvest
	building.set_player(player)
	arena.set_player(player, creatures)
	add_child(crafting)
	crafting.setup(state, player)
	add_child(saga)
	saga.setup(self)
	_restore_loose()
	MusicDirector.attend(self)
	Events.player_died.connect(_on_player_died)
	world.set_weather(state.weather_id if saved else StringName(args.get("weather", "clear")), true)
	world.ready_to_play.connect(_on_world_ready.bind(args, not saved.is_empty()), CONNECT_ONE_SHOT)


func _process(delta: float) -> void:
	if player.process_mode == Node.PROCESS_MODE_DISABLED:
		return
	if state.advance(delta) > 0:
		Events.day_started.emit(state.day)
	_save_wait -= delta
	if _save_wait <= 0.0:
		save()
	var next := weather.advance(delta * WorldState.HOURS / state.day_length_sec, state.weather_id)
	if next != &"":
		world.set_weather(next)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PAUSED:
		save()


func save() -> void:
	_save_wait = AUTOSAVE
	if not _persist or not _settled:
		return
	# Đang ngã xuống thì lưu như đã hồi sinh ở nhà.
	var at := player.global_position if player.is_alive() else _home()
	state.loose = _loose_items()
	var saved := SaveGame.write(state, player.state.to_dict(), at, player.camera_rig.yaw)
	if not saved and not _save_failed:
		Events.notice.emit("Không ghi được file lưu. Hãy kiểm tra ổ đĩa còn trống không")
	_save_failed = not saved


## Đồ chưa kịp nhặt: đống trên đất, và gỗ của cây còn đang đổ.
func _loose_items() -> Array:
	var out := harvest.pending()
	for pickup: Pickup in get_tree().get_nodes_in_group(Pickup.LOOSE):
		if not pickup.is_queued_for_deletion():
			var at := pickup.global_position
			out.append([String(pickup.id), pickup.count, at.x, at.y, at.z])
	return out


func _restore_loose() -> void:
	for drop: Array in state.loose:
		var id := StringName(drop[0])
		if ItemCatalog.find(id) or FoodCatalog.find(id):
			Pickup.drop(self, id, Vector3(drop[2], maxf(drop[3], world.height_at(drop[2], drop[4])), drop[4]), drop[1])


## Bỏ saga đang chơi: bản lưu cũ đổi tên thành .old rồi nạp lại cả cảnh.
func begin_anew() -> void:
	if _persist: # chạy thử thì không được đụng tới file lưu của người chơi
		SaveGame.retire()
	_persist = false # cảnh cũ đang đóng lại: không cho nó ghi đè
	get_tree().paused = false
	Vfx.renew()
	get_tree().reload_current_scene.call_deferred()


func _restore_player(saved: Dictionary) -> void:
	player.state = PlayerState.from_dict(saved.player, player.def)
	if player.state.health <= 0.0:
		player.state.revive()
	var at: Array = saved.get("at", [])
	if at.size() == 3:
		var spot := Vector3(at[0], at[1], at[2])
		player.global_position = spot.max(Vector3(-INF, world.height_at(spot.x, spot.z) + 0.05, -INF))
	player.camera_rig.yaw = float(saved.get("yaw", 0.0))


func _home() -> Vector3:
	var bed := building.respawn_point()
	return bed if bed.is_finite() else camp.respawn_point()


func _on_world_ready(args: Dictionary, resumed: bool) -> void:
	if not resumed:
		player.global_position = world.spawn_point()
	player.reset_physics_interpolation()
	# Khung hình đầu tiên: nhìn qua cổng đền, thẳng tới Yggdrasil; hơi cúi để đất và rừng ôm lấy trời.
	if not resumed:
		player.camera_rig.yaw = atan2(-IslandGenerator.TREE_DIR.x, -IslandGenerator.TREE_DIR.y)
		player.camera_rig.pitch = deg_to_rad(-5.0)
	player.rotation.y = player.camera_rig.yaw
	player.process_mode = Node.PROCESS_MODE_INHERIT
	_settled = true
	creatures.set_physics_process(true)
	wildlife.set_physics_process(true)
	nature.set_physics_process(true)
	hud.bind(player, state, self)
	Events.player_spawned.emit(player)
	loading.queue_free()
	if args.has("shot") or args.has("bench") or args.has("tour"):
		var pilot := Autopilot.new()
		pilot.setup(self, args)
		add_child(pilot)


## (x, z, bán kính) nơi thú không ở: trại, tàn tích, trại quái.
func _no_wildlife() -> Array[Vector3]:
	var ruin := world.generator.ruin_center
	var zones: Array[Vector3] = [Vector3(camp.position.x, camp.position.z, 42.0), Vector3(ruin.x, ruin.y, 40.0),
		Vector3(arena.position.x, arena.position.z, BossArena.RADIUS + 20.0)]
	for lair in creatures.camps.camps:
		zones.append(Vector3(lair.at.x, lair.at.z, 34.0))
	return zones


func _on_player_died(who: Node3D) -> void:
	if who != player:
		return
	save()
	# process_always = false: mở menu tạm dừng thì đồng hồ hồi sinh cũng dừng.
	await get_tree().create_timer(RESPAWN_DELAY, false).timeout
	# Trại có thể ở xa: nạp đất ở đó sau màn hình ngã xuống rồi mới đặt người vào, kẻo rơi xuyên.
	player.process_mode = Node.PROCESS_MODE_DISABLED
	var home := _home()
	_anchor.global_position = home
	world.set_focus(_anchor)
	while not world.is_solid_at(home):
		await get_tree().process_frame
	player.respawn(home)
	player.process_mode = Node.PROCESS_MODE_INHERIT
	world.set_focus(player)
	if home != camp.respawn_point():
		return
	# Nhìn từ cửa lều vào bếp; hướng khác thì camera bị ép vào vách.
	var inward := camp.global_basis.z
	player.camera_rig.yaw = atan2(-inward.x, -inward.z)
	player.camera_rig.pitch = deg_to_rad(-8.0)
	player.rotation.y = player.camera_rig.yaw
