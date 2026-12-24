class_name BossPilot
extends RefCounted
## Dựng cảnh trận boss để chụp ảnh, đo khung hình và tự đánh. Autopilot gọi run() rồi mới chụp/đo.
## --boss=altar | rise | 1 | 2 | 3 | win   tới đấu trường; số là giai đoạn cần xem
## --range=MÉT  --bearing=ĐỘ   chỗ đứng quanh tế đàn     --move=slam|sweep|stomp|throw|spikes|beam|stars   ép đòn
## --at=GIÂY   dừng khi đòn (hoặc clip rise) chạy tới giây này để chụp với --wait=0
## --spell=gungnir|fimbulvetr   học và tung phép trước mặt, --at tính từ lúc phép bật ra
## --duel=SỐ_TRẬN --skill=0..1 --feed=meat,soup  máy tự đánh, in thời gian và số lần trúng đòn     --cost   so chi phí yên và giao tranh     --hitch   khung hình chậm nhất lúc boss hiện ra

var _main: Node
var _args: Dictionary
var _pilot: Node
var _tree: SceneTree


func _init(main: Node, args: Dictionary, pilot: Node) -> void:
	_main = main
	_args = args
	_pilot = pilot
	_tree = main.get_tree()
	pilot.set_meta(&"boss_pilot", self) # giữ mình sống sau run(): _heal còn chạy trong lúc đo khung hình


func run() -> void:
	var arena: BossArena = _main.arena
	if _args.has("boss") or _args.has("duel"):
		arena.gate = Callable()
		await _go(float(_args.get("range", 9.0)), deg_to_rad(float(_args.get("bearing", 0))))
	if _args.has("duel"):
		await _duel(int(_args.duel), float(_args.get("skill", 0.6)))
		_tree.quit() # chạy không GPU thì không có ảnh để chụp: thoát ngay, đừng giữ khoá
		await _tree.process_frame
	elif _args.has("boss") and _args.boss != "altar":
		await _start(String(_args.boss))
	if _args.has("spell"):
		await _cast(StringName(_args.spell))


func _go(away: float, bearing: float) -> void:
	var arena: BossArena = _main.arena
	var yaw := arena._altar.rotation.y + bearing
	var out := Vector3(-sin(yaw), 0, -cos(yaw))
	_pilot._place(arena.global_position + out * away, yaw + PI)
	await _pilot._wait_for_ground()
	while _main.world.stats().pending > 0:
		await _tree.process_frame
	await _seconds(0.6)


func _start(what: String) -> void:
	var arena: BossArena = _main.arena
	if _args.has("hitch"):
		await _measure(arena)
		return
	if _args.has("cost"):
		await _seconds(3.0)
		await _cost("yên")
	arena.summon()
	while arena.boss.mode == Jotunn.Mode.HIDDEN:
		await _tree.process_frame
	if what == "rise":
		await _seconds(float(_args.get("at", 2.2)))
		return
	while not arena.boss.is_fighting():
		await _tree.process_frame
	_immortal()
	var phase := 3 if what == "win" else int(what)
	for step in range(2, phase + 1):
		arena.boss.vitals.health = arena.boss.def.max_health * (0.655 if step == 2 else 0.325)
		while arena.boss.phase < step or arena.boss.moves.is_transition():
			await _tree.process_frame
	if _args.has("cost"):
		await _seconds(1.0)
		await _cost("giai đoạn %d" % phase)
		for off: Array in [["boss", [arena.boss]], ["quái", arena._minions], ["đấu trường", [arena._set, arena._wall]]]:
			for node: Node3D in off[1]:
				node.visible = false
			await _cost("ẩn thêm " + off[0])
	if what == "win":
		var hit := HitInfo.create(_main.player, _main.player.faction, {&"spirit": 99999.0})
		arena.boss.take_hit(hit)
		await _seconds(float(_args.get("at", 3.0)))
		return
	if _args.has("move"):
		var moves := arena.boss.moves
		moves.forced = StringName(_args.move)
		var at := float(_args.get("at", 1.0))
		while moves.current == null or moves.current.id != moves.forced or moves._time < at:
			await _tree.process_frame
	elif _args.has("kneel"):
		arena.boss.vitals.begin_stagger()
		arena.boss._kneel()
		await _seconds(float(_args.get("at", 1.5)))


func _immortal() -> void:
	_heal.call_deferred()


func _heal() -> void:
	while is_instance_valid(_main) and _main.player.is_alive():
		_main.player.state.health = _main.player.state.max_health()
		if _args.has("bench") or _args.has("hitch") or _args.has("cost"): # vài đòn dồn một khung vẫn giết được 50 máu, số đo sẽ thành cảnh ở trại
			_main.player.state.ward = 9999.0
			_main.player.state.ward_time = 9.0
		await _tree.physics_frame


func _cast(id: StringName) -> void:
	var player: Player = _main.player
	player.caster.learn(id)
	var slot := -1
	for i in player.caster.slots.size():
		if player.caster.slots[i].id == id:
			slot = i
	player.state.aether = player.state.max_aether()
	player.camera_rig.pitch = deg_to_rad(float(_args.get("pitch", -12)))
	_pilot._act = "cast%d" % slot
	while not player.caster.is_casting():
		await _tree.process_frame
	_pilot._act = "idle"
	while player.caster.is_casting():
		await _tree.process_frame
	await _seconds(float(_args.get("at", 0.5)))


## So khung hình chậm nhất trước và trong lúc boss hiện ra.
func _measure(arena: BossArena) -> void:
	RenderingServer.viewport_set_measure_render_time(_main.get_viewport().get_viewport_rid(), true)
	await _seconds(3.0)
	var before := await _worst(8.0)
	var built := [_pipelines()]
	arena.summon()
	var rising := await _worst(8.0)
	built.append(_pipelines())
	_immortal()
	arena.boss.vitals.health = arena.boss.def.max_health * 0.655
	var second := await _worst(6.0)
	built.append(_pipelines())
	arena.boss.vitals.health = arena.boss.def.max_health * 0.325
	var third := await _worst(9.0)
	built.append(_pipelines())
	print("BOSS_HITCH pipeline (mesh, surface, draw) trước/trồi/gđ2/gđ3: ", built) # surface và draw tăng là có khung phải chờ biên dịch
	print("BOSS_HITCH alive=%s in_fight=%s" % [_main.player.is_alive(), arena.boss.is_fighting()])
	print("BOSS_HITCH before=%.1fms rise=%.1fms phase2=%.1fms phase3=%.1fms" % [before, rising, second, third])


## Trung vị từng phần của khung hình; đo yên và giao tranh trong cùng một lần chạy để cùng chịu một mức tải máy.
func _cost(label: String) -> void:
	var vp := _main.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var rows: Array[PackedFloat32Array] = [[], [], [], [], []]
	var last := Time.get_ticks_usec()
	for i in 400:
		await _tree.process_frame
		var now := Time.get_ticks_usec()
		var values: Array[float] = [(now - last) / 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
			RenderingServer.viewport_get_measured_render_time_cpu(vp), RenderingServer.viewport_get_measured_render_time_gpu(vp)]
		for k in 5:
			rows[k].append(values[k])
		last = now
	var mid: Array[float] = []
	for row in rows:
		row.sort()
		mid.append(row[row.size() / 2])
	print("BOSS_COST %s: khung=%.1f process=%.1f physics=%.1f render_cpu=%.1f gpu=%.1f ms draws=%d" % ([label] + mid + [int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))]))


func _pipelines() -> Vector3i:
	return Vector3i(int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH)), int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE)),
		int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)))


func _worst(seconds: float) -> float:
	var worst := 0.0
	var boss: Jotunn = _main.arena.boss
	var built := _pipelines()
	var last := Time.get_ticks_usec()
	var start := last
	var end := last + int(seconds * 1e6)
	while last < end:
		await _tree.process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		if now - last > 16000 or built != _pipelines(): # nói rõ khung chậm rơi vào lúc nào
			print("BOSS_HITCH  %.1fms lúc %.2fs mode=%s đòn=%s t=%.2f render=%.1f gpu=%.1f chunk=%s pipeline+%s" % [(now - last) / 1000.0, (now - start) / 1e6, Jotunn.Mode.keys()[boss.mode],
				boss.moves.current.id if boss.moves.current else &"-", boss.moves._time, RenderingServer.viewport_get_measured_render_time_cpu(_main.get_viewport().get_viewport_rid()),
				RenderingServer.viewport_get_measured_render_time_gpu(_main.get_viewport().get_viewport_rid()), _main.world.stats().pending, _pipelines() - built])
			built = _pipelines()
		last = now
	return worst


func _duel(rounds: int, skill: float) -> void:
	Engine.time_scale = float(_args.get("speed", 1.0))
	Engine.physics_ticks_per_second = roundi(60.0 * Engine.time_scale) # bước vật lý vẫn là 1/60 giây game
	Engine.max_physics_steps_per_frame = 64
	for i in rounds:
		var fighter := BossFighter.new(_main, skill)
		await _until_alive()
		await _go(9.0, 0.0)
		_main.player.state.revive()
		_main.player.mode = Player.Mode.GROUND
		for food in _args.get("feed", "").split(",", false):
			_main.player.state.foods.append(ActiveFood.new(load("res://data/foods/%s.tres" % food), 1200.0))
		_main.player.state.health = _main.player.state.max_health()
		_main.arena._restore_in = 0.0
		_main.arena.stage = BossArena.Stage.QUIET
		_main.arena.summon()
		_main.player.intent_source = fighter.intent
		await fighter.fight()
		print("DUEL %d %s" % [i + 1, fighter.report()])
		_main.player.intent_source = _pilot._intent
		_main.arena._reset()
		await _seconds(4.0)
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60


## Chết thì để Main đưa về nhà xong đã, kẻo nó kéo người chơi đi giữa trận sau.
func _until_alive() -> void:
	while not _main.player.is_alive():
		await _tree.process_frame
	await _seconds(1.0)


func _seconds(time: float) -> void:
	await _tree.create_timer(time).timeout
