class_name BossArena
extends Node3D
## Bàn tế và bãi đấu với Hrímnir: chọn chỗ, dựng cảnh, gọi boss, giữ trận trong vòng băng, trả mọi thứ về như cũ.

signal defeated

enum Stage { QUIET, RISING, FIGHT, FALLEN }

const RADIUS := 20.0
const DEF := "res://data/creatures/jotunn.tres"
const GLOOM := &"fimbul" ## trời lúc gọi boss
const STORM := &"fimbul_storm" ## từ giai đoạn hai
const LEAVE := 8.0 ## m ngoài vòng: coi như bỏ trận (chỉ xảy ra khi hồi sinh ở nhà)
const INSIDE := 19.5 ## m: xa hơn thế lúc tường băng dựng lên là bị nhốt bên ngoài
const EMERGE := 2.9 ## giây từ lúc đặt rune tới lúc bàn tay thò lên
const QUIET_TIME := 9.0 ## giây sau chiến thắng rồi tế đàn mới trồi lại
const VICTORY_SKY := 45.0 ## cực quang mừng chiến thắng
const SKY_SHIFT := 5.0
const HEART := &"giant_heart"

var gate: Callable ## () -> String: lý do chưa gọi được, "" là được. Saga gán.
var boss: Jotunn
var stage := Stage.QUIET
var fx: BossFx
var hazards: BossHazards

var _world: World
var _player: Player
var _creatures: Creatures
var _altar := BossAltar.new()
var _wall := IceWall.new()
var _set := ArenaStage.new()
var _orb: HeartOrb
var _old_weather := &"clear"
var _sky := &"" ## trời trận đấu đang đòi; "" là trả lại cho thế giới
var _time := 0.0
var _minions: Array[Creature] = []
var _restore_in := 0.0
var _outside := 0.0 ## giây người chơi ở ngoài tường trong lúc đánh
var _aurora_left := 0.0


## Tìm chỗ, san nền, dọn cây. Gọi sau World.setup() và trước Creatures.setup().
func setup(world: World) -> void:
	_world = world
	var spawn := world.spawn_point()
	var at := ArenaSite.find(world.generator, spawn)
	world.level_ground(at, ArenaSite.FLAT)
	world.add_clearing(at, ArenaSite.FLAT + 3.0)
	at.y = world.height_at(at.x, at.z)
	position = at
	# Lưu đúng lúc đang đánh thì nạp lại không được kẹt trong bão của boss.
	if world.state.weather_id in [GLOOM, STORM]:
		world.state.weather_id = &"clear"
	var vfx := Vfx.of(self)
	add_child(_set)
	_set.build(world, at, world.generator.world_seed)
	_altar.build(vfx)
	_altar.gate = _ask_gate
	_altar.offered.connect(summon)
	_altar.rotation.y = atan2(at.x - spawn.x, at.z - spawn.z) # mặt trước nhìn về phía người chơi tới
	add_child(_altar)
	add_child(_wall)
	fx = BossFx.new(vfx)
	add_child(fx)
	hazards = BossHazards.new(fx)
	add_child(hazards)
	_orb = HeartOrb.new(fx)
	add_child(_orb)
	_orb.arrived.connect(_grant_heart)
	boss = Jotunn.new()
	add_child(boss)
	boss.build(load(DEF) as JotunnDef, fx)
	hazards.source = boss
	boss.moves.hazards = hazards
	boss.moves.minions = _call_minions
	boss.moves.on_storm = _on_phase_roar
	boss.roared.connect(_on_first_roar)
	boss.fallen.connect(_on_fallen)
	boss.shattered.connect(_on_shattered)
	boss.view.prepare_warm()
	fx.warm()
	hazards.warm()
	_set.warm(vfx)
	vfx.warm(boss.view)
	vfx.warm(_wall.view())
	vfx.warm(_orb)
	Events.weather_changed.connect(_on_weather_changed)


func set_player(player: Player, creatures: Creatures) -> void:
	_player = player
	_creatures = creatures


## Đặt đủ rune: trời sầm xuống, tế đàn chìm, gã khổng lồ trồi lên.
func summon(_who: Node3D = null) -> void:
	if stage != Stage.QUIET or _player == null:
		return
	stage = Stage.RISING
	_time = 0.0
	_restore_in = 0.0
	_old_weather = _world.state.weather_id if _world.state.weather_id != Saga.CROWN_SKY else &"clear"
	_outside = 0.0
	_set_sky(GLOOM)
	_altar.ignite()
	_set.wake(true)
	if _creatures and _creatures.night:
		_creatures.night.paused = true


func is_active() -> bool:
	return stage != Stage.QUIET


func _physics_process(delta: float) -> void:
	_time += delta
	if _aurora_left > 0.0:
		_aurora_left -= delta
		if _aurora_left <= 0.0:
			_set.aurora(0.0)
	if _restore_in > 0.0:
		_restore_in -= delta
		if _restore_in <= 0.0:
			_finish_quiet()
	match stage:
		Stage.RISING: _tick_rising(delta)
		Stage.FIGHT:
			_outside = _outside + delta if _distance() > IceWall.RADIUS + 0.9 else 0.0
			if not _player.is_alive() or _distance() > RADIUS + LEAVE or _outside > 1.0:
				_reset()


func _tick_rising(delta: float) -> void:
	if not _player.is_alive() or _distance() > RADIUS + LEAVE:
		_reset()
		return
	if boss.mode == Jotunn.Mode.HIDDEN:
		# Đất rung mạnh dần; đẩy người chơi khỏi tâm để không bị gã trồi lên trúng.
		_player.shake(0.05 + 0.10 * _time / EMERGE)
		if _time > EMERGE * 0.5 and _distance() < 5.0:
			var out := _player.global_position - global_position
			out.y = 0.0
			out = out.normalized() if out.length() > 0.1 else Vector3.FORWARD
			_player.velocity += out * 26.0 * delta
		if _time >= EMERGE:
			_break_ice()
	elif boss.is_fighting():
		stage = Stage.FIGHT


func _break_ice() -> void:
	if _distance() > INSIDE:
		Events.notice.emit("Ngươi lùi khỏi vòng đá, Hrímnir lại chìm vào băng. Hãy đứng trong vòng khi gọi hắn")
		_reset()
		return
	var to := _player.global_position - global_position
	boss.rise(_player, global_position, RADIUS, atan2(-to.x, -to.z))
	_wall.raise(true)
	fx.impact(global_position, 1.4)
	fx.cluster(global_position, 2.6, 4.5)
	_player.shake(0.9)
	Events.boss_started.emit(boss)


func _on_first_roar() -> void:
	fx.roar(boss.view.bone_point(&"head"), global_position)
	_player.shake(1.1)


func _on_phase_roar(phase: int) -> void:
	_set_sky(STORM)
	if phase == 3:
		_set.rage(true)
		_set.aurora(1.0)


func _call_minions(count: int) -> void:
	if _creatures == null:
		return
	for i in count:
		var side := boss.forward().rotated(Vector3.UP, PI * 0.5 + (i + 0.5) * PI / count) * 9.0
		var at := global_position + side
		var foe := _creatures.spawn(&"draugr", Vector3(at.x, global_position.y, at.z))
		if foe:
			foe.senses.provoke(_player)
			_minions.append(foe)
			fx.vfx.bolt(at + Vector3.UP * 26.0, at, Color(0.55, 0.45, 1.0), 0.3, 1.2, 0.0, 0.4)


## Người chơi ngã hoặc bỏ đi: boss chìm lại, gọi lần sau từ đầu.
func _reset() -> void:
	var shown := boss.mode != Jotunn.Mode.HIDDEN
	var at := boss.global_position
	boss.banish()
	_clean_up()
	if shown:
		fx.impact(at, 1.2)
		Events.boss_ended.emit(boss, false)
	_set_sky(&"")
	_set.aurora(0.0)
	stage = Stage.QUIET
	_restore_in = 2.0


func _on_fallen() -> void:
	stage = Stage.FALLEN
	_clean_up()
	_player.shake(1.0)
	_set.aurora(1.6)
	_aurora_left = VICTORY_SKY
	Events.boss_ended.emit(boss, true)


func _on_shattered() -> void:
	_player.shake(1.2)
	_set_sky(&"")
	_orb.fly(fx.shards.last_center() + Vector3.UP * 0.8, _player)


func _grant_heart() -> void:
	_player.state.add_to_satchel(HEART)
	Events.item_gained.emit(HEART, 1)
	stage = Stage.QUIET
	_restore_in = QUIET_TIME
	defeated.emit()


## Mọi thứ còn gây hại hoặc chắn đường đều biến mất ngay.
func _clean_up() -> void:
	hazards.clear()
	_wall.raise(false)
	_set.wake(false)
	_set.rage(false)
	for foe in _minions:
		if is_instance_valid(foe) and foe.is_alive():
			foe.dismiss()
	_minions.clear()
	if _creatures and _creatures.night:
		_creatures.night.paused = false


## Tế đàn chỉ trồi lên khi không ai đứng trên chỗ đó.
func _finish_quiet() -> void:
	if stage != Stage.QUIET:
		return
	if _distance() < 3.5 and _player.is_alive():
		_restore_in = 0.5
		return
	_altar.restore()


func _ask_gate() -> String:
	return gate.call() if gate.is_valid() else ""


func _distance() -> float:
	return Vector2(_player.global_position.x - global_position.x, _player.global_position.z - global_position.z).length()


func _set_sky(id: StringName) -> void:
	_sky = id
	_world.set_weather(id if id != &"" else _old_weather, false, SKY_SHIFT if id != &"" else SKY_SHIFT * 2.0)


## Đồng hồ thời tiết vẫn chạy trong lúc đánh: nhớ thứ nó muốn, trả lại sau trận.
func _on_weather_changed(id: StringName) -> void:
	if _sky == &"" or id == _sky:
		return
	_old_weather = id
	_world.set_weather.call_deferred(_sky, false, SKY_SHIFT)
