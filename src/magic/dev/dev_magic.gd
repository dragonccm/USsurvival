extends Node3D
## Bệ thử phép và trại trong thế giới thật, dùng Player thật.
## --cast=0..5 (4 Gungnir, 5 Fimbulvetr)  --swing (chém liền ba nhát)  --hit=parry|block|hurt|kill|ward  --shots=TIỀN_TỐ --frames=N --every=GIÂY --wait=GIÂY
## --bench=GIÂY  --spells=N (chỉ xoay vòng N phép đầu)  --first (đo khựng lần tung đầu)  --view=camp|camp_front|camp_spawn|camp_in|camp_back|camp_top|side|front|rig  --time=H --weather=id --seed=N --preset=medium
## --foes=N  --bare (không người chơi trong khung hình trại)

const AETHER := 100000.0

var _args := DevArgs.parse()
var _state := WorldState.new()
var _player: Player
var _camp: Camp
var _creatures: Creatures
var _cast := -1
var _swinging := false
var _frames := PackedFloat32Array()

@onready var _world: World = $World
@onready var _watcher: Camera3D = $Watcher


func _ready() -> void:
	_state.world_seed = int(_args.get("seed", "1337"))
	_state.time_of_day = float(_args.get("time", "21"))
	Graphics.set_preset(StringName(_args.get("preset", "medium")), false)
	_player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_world.setup(_state)
	_world.set_weather(StringName(_args.get("weather", "clear")), true)
	add_child(_player)
	_player.global_position = _world.spawn_point()
	_player.setup(_world)
	_player.intent_source = _intent
	_creatures = Creatures.new()
	add_child(_creatures)
	_creatures.setup(_world, _state)
	_creatures.set_focus(_player)
	_player.caster.creatures = _creatures
	_player.caster.world = _world
	var start := Time.get_ticks_usec()
	_camp = Camp.new()
	add_child(_camp)
	_camp.setup(_world)
	print("camp_setup_ms=%.1f at=%s spawn=%s" % [(Time.get_ticks_usec() - start) / 1000.0, _camp.position, _world.spawn_point()])
	_world.set_focus(_player)
	_world.ready_to_play.connect(_run, CONNECT_ONE_SHOT)


func _intent() -> PlayerIntent:
	var intent := PlayerIntent.new()
	intent.look_yaw = _yaw()
	intent.look_pitch = deg_to_rad(float(_args.get("pitch", "-4")))
	intent.cast_slot = _cast
	intent.attack = _swinging and Engine.get_physics_frames() % 6 == 0
	_cast = -1
	return intent


func _yaw() -> float:
	return deg_to_rad(float(_args.yaw)) if _args.has("yaw") else atan2(-IslandGenerator.TREE_DIR.x, -IslandGenerator.TREE_DIR.y)


func _ahead() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, _yaw())


func _run() -> void:
	_player.global_position = _world.spawn_point() + Vector3.UP * 0.1
	if _args.get("view", "") == "camp":
		_player.global_position = _camp.respawn_point()
	_player.reset_physics_interpolation()
	_player.camera_rig.yaw = _yaw()
	_player.rotation.y = _yaw()
	_player.process_mode = Node.PROCESS_MODE_INHERIT
	_place_foes()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	await get_tree().create_timer(float(_args.get("wait", "2.5"))).timeout
	_place_camera()
	for id: StringName in [&"gungnir", &"fimbulvetr"]:
		_player.caster.learn(id)
	_player.caster.tick(0.0)
	if _args.has("first"):
		await _measure_first_casts()
	if _args.has("bench"):
		await _bench(float(_args.bench))
	if _args.has("shots"):
		await _capture()
	get_tree().quit()


func _place_foes() -> void:
	var side := _ahead().cross(Vector3.UP)
	for i in int(_args.get("foes", "4")):
		var foe := DevFoe.new()
		foe.immortal = true
		add_child(foe)
		var at: Vector3 = _player.global_position + _ahead() * (7.0 + i * 2.2) + side * [0.0, 1.9, -1.8, 0.6][i % 4]
		at.y = _world.height_at(at.x, at.z)
		foe.global_position = at


func _place_camera() -> void:
	var at := _player.global_position
	var side := _ahead().cross(Vector3.UP)
	match _args.get("view", "rig"):
		"side": _look(at + side * 7.5 + _ahead() * 4.0 + Vector3.UP * 2.2, at + _ahead() * 4.0 + Vector3.UP)
		"front": _look(at + _ahead() * 3.6 + side * 0.8 + Vector3.UP * 1.5, at + Vector3.UP)
		"back": _look(at - _ahead() * 4.2 + side * 0.9 + Vector3.UP * 2.0, at + _ahead() * 5.0 + Vector3.UP * 0.8)
		"camp_front":
			_look(_camp.global_transform * Vector3(2.4, 2.0, -8.0), _camp.global_transform * Vector3(0, 1.1, 0))
		"camp_spawn": _look(_world.spawn_point() + Vector3.UP * 1.8, _camp.position + Vector3.UP * 1.2)
		"camp_in": _look(_camp.global_transform * Vector3(-1.3, 1.6, 2.0), _camp.global_transform * Vector3(0.2, 0.7, -1.4))
		"camp_back": _look(_camp.global_transform * Vector3(0.2, 1.9, -2.6), _camp.global_transform * Vector3(0, 0.6, 1.6))
		"camp_top": _look(_camp.global_transform * Vector3(6, 11, -9), _camp.global_transform * Vector3(0, 0.5, 0))


func _look(from: Vector3, to: Vector3) -> void:
	from.y = maxf(from.y, _world.height_at(from.x, from.z) + 0.6)
	_watcher.global_position = from
	_watcher.look_at(to)
	_watcher.make_current()


func _act() -> void:
	_player.state.aether = AETHER
	if _args.has("cast"):
		_cast = int(_args.cast)
	_swinging = _args.has("swing")
	match _args.get("hit", ""):
		"parry": Events.combat_hit.emit(_hit_point(), HitInfo.Outcome.PARRIED, 0.0, _player)
		"block": Events.combat_hit.emit(_hit_point(), HitInfo.Outcome.BLOCKED, 0.0, _player)
		"hurt": Events.combat_hit.emit(_hit_point(), HitInfo.Outcome.HURT, 35.0, _player)
		"kill": Events.combat_hit.emit(_hit_point(), HitInfo.Outcome.KILLED, 35.0, _player)
		"ward":
			for amount: float in [15.0, 60.0]:
				await get_tree().create_timer(1.2).timeout
				_player.take_hit(HitInfo.create(null, Combat.UNDEAD, {&"slash": amount}))
		"flare": _camp.hearth.interact(_player)
		"douse": _camp.hearth.set_lit(false)


func _hit_point() -> Vector3:
	return _player.aim_point() + _ahead() * 0.7


func _capture() -> void:
	_act()
	var every := float(_args.get("every", "0.1"))
	var due := float(_args.get("from", "0"))
	var clock := 0.0
	for i in int(_args.get("frames", "1")):
		while clock < due:
			await get_tree().process_frame
			clock += get_process_delta_time()
		due += every
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%02d.png" % [_args.shots, i])


## Khung hình dài nhất trong 1,2 giây sau lần tung đầu của từng phép.
func _measure_first_casts() -> void:
	var quiet := await _worst_frame(1.2)
	for slot in 6:
		_player.state.aether = AETHER
		_cast = slot
		var worst := await _worst_frame(1.8)
		print("first_cast slot=%d worst_ms=%.2f (nền %.2f)" % [slot, worst, quiet])
	for slot in 6:
		_player.caster._cooldowns.fill(0.0)
		_player.state.aether = AETHER
		_cast = slot
		print("second_cast slot=%d worst_ms=%.2f" % [slot, await _worst_frame(1.8)])


func _worst_frame(seconds: float) -> float:
	var worst := 0.0
	var last := Time.get_ticks_usec()
	var end := last + int(seconds * 1e6)
	while last < end:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
	return worst


func _bench(seconds: float) -> void:
	var vp := get_viewport().get_viewport_rid()
	for casting: bool in [false, true]:
		_frames.clear()
		var gpu := 0.0
		var draws := 0
		var lights := 0
		var casts := 0
		var last := Time.get_ticks_usec()
		var end := last + int(seconds * 1e6)
		while last < end:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			_frames.append((now - last) / 1000.0)
			last = now
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
			draws = maxi(draws, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
			lights = maxi(lights, Vfx.of(self).lights.active_count())
			if casting and not _player.caster.is_casting() and _cast < 0:
				_player.state.aether = AETHER
				_player.caster._cooldowns.fill(0.0)
				_cast = casts % int(_args.get("spells", "6"))
				casts += 1
		var sorted := _frames.duplicate()
		sorted.sort()
		var n := _frames.size()
		print("BENCH %s preset=%s fps=%.1f low1=%.1f worst=%.2fms gpu=%.2fms draws_max=%d lights_max=%d casts=%d" % [
			"spam" if casting else "nền", Graphics.preset, n / seconds, 1000.0 / sorted[int(n * 0.99)], sorted[n - 1], gpu / n, draws, lights, casts])
