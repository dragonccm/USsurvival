class_name Autopilot
extends Node
## Tự lái nhân vật qua PlayerIntent để chụp ảnh hoặc đo hiệu năng trên đúng game thật.
## --bench=GIÂY  --shot=đường_dẫn.png  --wait=GIÂY  --act=idle|run|sprint|dodge|jump|attack  --yaw=ĐỘ  --preset=medium  --rune (tới bia gần nhất rồi đọc)
## --camp (đứng trước trại)  --foe=draugr,skeleton_archer (gọi quái trước mặt)  --act=...|combo|block|eat|cast0..cast3|battle
## --animal=stag,deer,deer (gọi một bầy thú trước mặt, cách --range mét, lệch phải --side mét; con đầu dẫn đàn)  --birds (chim đậu trước mặt rồi bay lên)
## --closeup=MÉT (chụp bằng máy ảnh riêng đứng cách thú/chim vừa gọi chừng ấy mét)  --hitch (chờ yên rồi mới gọi thú, in khung hình chậm nhất)
## --tour=THƯ_MỤC (đi 10 chỗ cố định trên đảo, chụp từng chỗ và in phần trăm khung hình là trời và là đất trơ không cây cỏ che)
## --die[=mét] (chết, có thể ở xa trại, để quái giết rồi in kết quả hồi sinh)

var _main: Node
var _args: Dictionary
var _time := 0.0
var _act := "idle"
var _yaw := 0.0
var _called: AnimalPack


func setup(main: Node, args: Dictionary) -> void:
	_main = main
	_args = args
	_yaw = deg_to_rad(float(args.get("yaw", 0)))
	_act = args.get("act", "sprint" if args.has("bench") else "idle")
	if args.has("preset"):
		Graphics.set_preset(StringName(args.preset), false)


func _ready() -> void:
	_main.player.intent_source = _intent
	if _args.has("yaw"):
		_main.player.camera_rig.yaw = _yaw
	if _args.has("rune"):
		await _read_rune()
	if _args.has("camp"):
		_go_to_camp()
	if _args.has("foe"):
		_call_foes()
	if _args.has("animal"):
		if _args.has("hitch"):
			await _measure_first_meeting()
		else:
			_call_animals()
	if _args.has("birds"):
		_call_birds()
	if _args.has("harvest") or _args.has("satchel"): # xem pilot_harvest.gd
		var axe := PilotHarvest.new()
		add_child(axe)
		await axe.run(_main, _args)
	if _args.has("house"): # xem pilot_build.gd
		var mason := PilotBuild.new()
		add_child(mason)
		await mason.run(_main, _args)
	if SagaPilot.wants(_args): # xem saga_pilot.gd
		var skald := SagaPilot.new()
		add_child(skald)
		skald.setup(_main, _args)
		await skald.run()
	if _args.has("tour"):
		await _tour(String(_args.tour))
	if _args.has("die"):
		await _die_and_return()
	for part in String(_args.get("without", "")).split(",", false): # tắt một hệ thống để so chi phí
		var off: Node = {"wildlife": _main.wildlife, "air": _main.world._air}[part]
		off.process_mode = Node.PROCESS_MODE_DISABLED
		off.hide()
	if _args.has("boss") or _args.has("duel") or _args.has("spell"): # xem src/dev/boss_pilot.gd
		await BossPilot.new(_main, _args, self).run()
	if _args.has("bench"):
		await _bench(float(_args.bench))
	if _args.get("shot", "none") != "none": # --shot=none: chạy bot trên máy không màn hình
		await get_tree().create_timer(float(_args.get("wait", 2))).timeout
		if _args.has("closeup"):
			await _close_up(float(_args.closeup))
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_args.shot)
		print("SHOT ", _args.shot)
	_main.save() # chỉ ghi khi có --save=đường_dẫn
	get_tree().quit()


func _process(delta: float) -> void:
	_time += delta


func _intent() -> PlayerIntent:
	var i := PlayerIntent.new()
	i.look_yaw = _yaw
	if _args.has("bench"):
		i.look_yaw += sin(_time * 0.25) * 1.2
	if _act in ["run", "sprint", "dodge", "jump", "walk"]:
		i.move = Vector2(0, -1)
	i.sprint = _act == "sprint"
	i.jump = _act == "jump"
	i.dodge = _act == "dodge"
	i.attack = _act == "attack" or (_act in ["combo", "battle"] and Engine.get_physics_frames() % 12 == 0)
	i.block = _act == "block"
	i.eat_slot = 0 if _act == "eat" else -1
	if _act.begins_with("cast"):
		i.cast_slot = int(_act.trim_prefix("cast"))
	elif _act == "battle":
		_main.player.state.aether = _main.player.state.max_aether() # đo tải nặng nhất
		_main.player.state.health = _main.player.state.max_health()
		i.cast_slot = (Engine.get_physics_frames() / 40) % 4
	i.interact = _act == "read"
	return i


func _place(at: Vector3, yaw: float) -> void:
	at.y = _main.world.height_at(at.x, at.z) + 0.1
	_main.player.global_position = at
	_main.player.rotation.y = yaw
	_main.player.reset_physics_interpolation()
	_yaw = yaw
	_main.player.camera_rig.yaw = yaw


## Đất chỗ mới chưa có va chạm: giữ người đứng yên tới khi có, kẻo rơi xuyên.
func _wait_for_ground() -> void:
	_main.player.process_mode = Node.PROCESS_MODE_DISABLED
	while not _main.world.is_solid_at(_main.player.global_position):
		await get_tree().process_frame
	_main.player.process_mode = Node.PROCESS_MODE_INHERIT


func _go_to_camp() -> void:
	var out: Vector3 = -_main.camp.global_basis.z
	_place(_main.camp.global_position + out * 7.5, atan2(out.x, out.z))


func _call_foes() -> void:
	var ids := String(_args.foe).split(",")
	for i in ids.size():
		var away := Vector3(0, 0, -float(_args.get("range", 4.0))).rotated(Vector3.UP, _yaw + (i - (ids.size() - 1) * 0.5) * 0.5)
		var at: Vector3 = _main.player.global_position + away
		at.y = _main.world.height_at(at.x, at.z)
		_main.creatures.spawn_quiet(StringName(ids[i]), at)


func _ahead(meters: float) -> Vector3:
	var at: Vector3 = _main.player.global_position + Vector3(float(_args.get("side", 0)), 0, -meters).rotated(Vector3.UP, _yaw)
	at.y = _main.world.height_at(at.x, at.z)
	return at


func _call_animals() -> void:
	var ids: Array[StringName] = []
	for id in String(_args.animal).split(","):
		ids.append(StringName(id))
	_called = _main.wildlife.spawn_pack(ids, _ahead(float(_args.get("range", 14.0))), ids[0] == &"wolf")


## So khung hình chậm nhất trong nửa giây trước và sau lúc bầy thú đầu tiên hiện ra.
func _measure_first_meeting() -> void:
	await get_tree().create_timer(4.0).timeout
	var worst: Array[float] = [0.0, 0.0]
	var spawn := 0.0
	for part in 2:
		if part == 1:
			var start := Time.get_ticks_usec()
			_call_animals()
			spawn = (Time.get_ticks_usec() - start) / 1000.0
		var last := Time.get_ticks_usec()
		for i in 60:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			worst[part] = maxf(worst[part], (now - last) / 1000.0)
			last = now
	print("HITCH spawn=%.2fms worst_before=%.1fms worst_after=%.1fms %s" % [spawn, worst[0], worst[1], _main.wildlife.stats()])


func _close_up(meters: float) -> void:
	var target := _ahead(6.0) + Vector3.UP * 0.8
	var facing := _yaw
	if _args.has("birds"):
		var life: AmbientLife = _main.wildlife.ambient
		life.songbirds.startle(0, _main.player.global_position)
		life.crows.startle(0, _main.player.global_position)
		await get_tree().create_timer(0.75).timeout
		target = _ahead(9.5) + Vector3.UP * 2.6
	if _called and not _called.members.is_empty():
		target = _called.leader().aim_point()
		facing = _called.leader().rotation.y + PI
	var camera := Camera3D.new()
	camera.fov = 45.0
	_main.add_child(camera)
	camera.global_position = target + Vector3(0.75, 0.25, 0.65).normalized().rotated(Vector3.UP, facing) * meters
	camera.global_position.y = maxf(camera.global_position.y, _main.world.height_at(camera.global_position.x, camera.global_position.z) + 0.5)
	camera.look_at(target)
	camera.make_current()
	await get_tree().process_frame
	await get_tree().process_frame


func _call_birds() -> void:
	var life: AmbientLife = _main.wildlife.ambient
	life.songbirds.settle(0, _ahead(6.0))
	life.crows.settle(0, _ahead(9.0))


func _die_and_return() -> void:
	var p: Player = _main.player
	var away := float(_args.die) if str(_args.die).is_valid_float() else 0.0
	if away > 0.0: # chết xa trại: đất ở trại lúc đó không còn va chạm
		var camp_at: Vector3 = _main.camp.respawn_point()
		var out := Vector3(-camp_at.x, 0.0, -camp_at.z).normalized() * away
		p.global_position = _main.world.height_at(camp_at.x + out.x, camp_at.z + out.z) * Vector3.UP + Vector3(camp_at.x + out.x, 0.5, camp_at.z + out.z)
		await _wait_for_ground()
		await get_tree().create_timer(5.0).timeout
		print("AWAY %.0f m, camp solid=%s" % [p.global_position.distance_to(camp_at), _main.world.is_solid_at(camp_at)])
	Events.notice.connect(func(text: String) -> void: print("NOTICE ", text))
	_main.player.state.health = 0.0
	await Events.player_died
	print("DIED at ", p.global_position, " creatures ", _main.creatures.active().size())
	await get_tree().create_timer(2.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://captures/h_dead.png")
	while not p.is_alive():
		await get_tree().physics_frame
	await get_tree().create_timer(2.0).timeout
	print("BACK hp=%.0f/%.0f rested=%s to_camp=%.1fm floor=%s" % [p.state.health, p.state.max_health(),
		p.state.status.has(&"rested"), p.global_position.distance_to(_main.camp.respawn_point()), p.is_on_floor()])


func _read_rune() -> void:
	var stone: Node3D = get_tree().get_nodes_in_group(&"interactable")[0]
	var ahead := Vector3(IslandGenerator.TREE_DIR.x, 0, IslandGenerator.TREE_DIR.y)
	var at := stone.global_position - ahead * 1.6
	at.y = _main.world.height_at(at.x, at.z) + 0.1
	_main.player.global_position = at
	_main.player.reset_physics_interpolation()
	_yaw = atan2(-ahead.x, -ahead.z)
	await get_tree().create_timer(1.0).timeout
	_act = "read"
	await get_tree().create_timer(0.2).timeout
	_act = "idle"


## Đo độ trống của khung nhìn: cùng một loạt chỗ đứng và hướng nhìn, góc camera mặc định của game.
func _tour(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	_act = "idle"
	var fresh := CameraRig.new()
	var pitch: float = fresh.pitch
	fresh.free()
	var total := Vector2.ZERO
	var spots: Array[Vector2] = []
	var facings: Array[float] = []
	var spawn: Vector3 = _main.world.spawn_point()
	spots.append(Vector2(spawn.x, spawn.z))
	facings.append(atan2(-IslandGenerator.TREE_DIR.x, -IslandGenerator.TREE_DIR.y))
	for i in 9:
		var at := Vector2.from_angle(i * 2.4) * (70.0 + 19.0 * i)
		while _main.world.height_at(at.x, at.y) < 3.0 and at.length() > 10.0:
			at *= 0.93
		spots.append(at)
		facings.append(i * 1.7)
	for i in spots.size():
		_place(Vector3(spots[i].x, 0, spots[i].y), facings[i])
		await _wait_for_ground()
		_main.player.camera_rig.pitch = pitch
		await get_tree().create_timer(1.0).timeout
		while _main.world.stats().pending > 0:
			await get_tree().process_frame
		await get_tree().create_timer(0.4).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%d.png" % [folder, i])
		var share := await _empty_share()
		total += share
		print("TOUR %d at=%s sky=%.1f%% bare=%.1f%%" % [i, spots[i].round(), share.x, share.y])
	print("TOUR mean sky=%.1f%% bare=%.1f%%" % [total.x / spots.size(), total.y / spots.size()])


## Tô trời và mặt đất bằng màu phẳng, tắt sương, rồi đếm điểm ảnh. Trả về phần trăm (trời, đất trơ). Yggdrasil và mây thuộc shader trời nên cũng tính là trời.
func _empty_share() -> Vector2:
	var world_env: WorldEnvironment = _main.world.find_children("*", "WorldEnvironment", true, false)[0]
	var normal := world_env.environment
	var flat := Environment.new()
	flat.background_mode = Environment.BG_COLOR
	flat.background_color = Color(1, 0, 1)
	flat.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	flat.ambient_light_color = Color(0, 0.3, 0)
	world_env.environment = flat
	var ground: ShaderMaterial = _main.world._ground
	var shown := ground.shader
	var paint := Shader.new()
	paint.code = "shader_type spatial; render_mode unshaded; void fragment() { ALBEDO = vec3(0.0, 1.0, 1.0); }"
	ground.shader = paint
	_main.hud.hide()
	for i in 3:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	world_env.environment = normal
	ground.shader = shown
	_main.hud.show()
	image.resize(480, 270, Image.INTERPOLATE_NEAREST)
	var hits := Vector2.ZERO
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			hits.x += float(c.r > 0.9 and c.b > 0.9 and c.g < 0.15)
			hits.y += float(c.r < 0.15 and c.b > 0.9 and c.g > 0.9)
	return 100.0 * hits / (image.get_width() * image.get_height())


func _bench(seconds: float) -> void:
	await get_tree().create_timer(3.0).timeout # bỏ qua lúc biên dịch shader
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var frames := PackedFloat32Array()
	var gpu := 0.0
	var draws := 0
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	var notes: Array[String] = [] ## vì sao từng khung chậm
	var ticks := Engine.get_physics_frames()
	var animals: int = _main.wildlife.active().size()
	var last := Time.get_ticks_usec()
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		frames.append((now - last) / 1000.0)
		var here: int = _main.wildlife.active().size()
		notes.append("t=%.2f gpu=%.1f render=%.1f setup=%.1f ticks=%d wild=%.1f animals=%d%+d pending=%s" % [_time,
			RenderingServer.viewport_get_measured_render_time_gpu(vp), RenderingServer.viewport_get_measured_render_time_cpu(vp),
			RenderingServer.get_frame_setup_time_cpu(), Engine.get_physics_frames() - ticks, _main.wildlife.tick_usec / 1000.0, here, here - animals, _main.world.stats().pending])
		ticks = Engine.get_physics_frames()
		animals = here
		last = now
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		draws = maxi(draws, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	var total := 0.0
	for f in frames:
		total += f
	var sorted := frames.duplicate()
	sorted.sort()
	var n := frames.size()
	if _args.has("why"): # các khung chậm nhất và thứ đang chạy lúc đó
		var order := range(n)
		order.sort_custom(func(a: int, b: int) -> bool: return frames[a] > frames[b])
		for i: int in order.slice(0, 12):
			print("SLOW %.1fms %s" % [frames[i], notes[i]])
	print("BENCH preset=%s fps=%.1f low1=%.1f worst=%.1fms gpu=%.2fms draws_max=%d vram=%.0fMB ram=%.0fMB %s" % [
		Graphics.preset, n * 1000.0 / total, 1000.0 / sorted[int(n * 0.99)], sorted[n - 1], gpu / n, draws,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		OS.get_static_memory_usage() / 1048576.0, _main.world.stats()])
