extends Node
## Chạy Main thật qua các hoàn cảnh và ghi lại bus Master, để đo rằng nhạc có tiếng và không vỡ.
## GD_TIMEOUT=170 tools/dev/gd_gpu.sh res://src/audio/dev/music_probe.tscn -- --probe=THƯ_MỤC [--seed=N] [--time=GIỜ]
## Sau bộ ghi có một bộ giảm 80 dB: loa của máy đang chạy vẫn im.

static var _recorder: AudioEffectRecord
static var _started := 0
static var _second_life := false

var _main: Node
var _dir := ""
var _music: MusicDirector
var _said := ""
var _worst := 0.0
var _last_usec := 0
var _immortal := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_dir = String(DevArgs.parse().get("probe", ""))
	if _dir == "" or DevArgs.parse().has("save"):
		push_error("cần --probe=THƯ_MỤC và không được có --save")
		get_tree().quit(1)
		return
	MusicDirector.settings_path = _dir.path_join("audio.cfg")
	if _recorder == null:
		MusicDirector.set_volume(1.0) # to nhất có thể: chỗ dễ vỡ tiếng nhất
		_recorder = AudioEffectRecord.new()
		var hush := AudioEffectAmplify.new()
		hush.volume_db = -80.0
		AudioServer.add_bus_effect(0, _recorder)
		AudioServer.add_bus_effect(0, hush)
		_recorder.set_recording_active(true)
		_started = Time.get_ticks_msec()
		print("trình phát %s, %d Hz, thiết bị %s" % [AudioServer.get_driver_name(), AudioServer.get_mix_rate(), AudioServer.output_device])
	_main = load("res://scenes/main.tscn").instantiate()
	_main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_main)
	Events.player_spawned.connect(func(_who: Node3D) -> void: _play(), CONNECT_ONE_SHOT)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	_worst = maxf(_worst, (now - _last_usec) / 1000.0) if _last_usec else 0.0
	_last_usec = now
	_music = MusicDirector.running()
	if _music == null:
		return
	var line := "%s | %s%s | tắt dần %s | nạp %s" % [_music.mood, _music.front.track.id if _music.front.track else &"-", "" if _music.front.is_on() else " (tắt)",
		_music.back.track.id if _music.back.track else &"-", _music._loading.get_file()]
	if line != _said:
		_said = line
		_say(line + "  @%.0f  khung chậm nhất từ dòng trước %.1f ms" % [_music.front.at, _worst])
		_worst = 0.0
	if _immortal and _main and _main.player and _main.player.is_alive():
		_main.player.state.health = _main.player.state.max_health()


func _say(text: String) -> void:
	print("[%6.2f] %s" % [(Time.get_ticks_msec() - _started) / 1000.0, text])


func _play() -> void:
	var player: Player = _main.player
	player.intent_source = func() -> PlayerIntent: return PlayerIntent.new()
	if _second_life:
		_say("== saga mới đã mở")
		await _seconds(9.0)
		_finish()
		return
	await _seconds(14.0)
	_say("== hai draugr")
	var foes: Array[Creature] = []
	for side: float in [-3.0, 3.0]:
		foes.append(_main.creatures.spawn(&"draugr", _main.creatures.ground.at(player.global_position + Vector3(side, 0, -9.0))))
	await _seconds(13.0)
	_say("== chúng tan đi")
	for foe in foes:
		if is_instance_valid(foe) and foe.is_alive():
			foe.dismiss()
	await _seconds(17.0)
	_say("== tạm dừng")
	_main.hud.set_paused(true)
	await _seconds(2.5)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_dir.path_join("pause.png"))
	_main.hud.set_paused(false)
	await _seconds(2.0)
	_say("== tới bãi đấu, gọi Hrímnir")
	var arena: BossArena = _main.arena
	arena.gate = Callable()
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.global_position = arena.global_position + Vector3(0, 0.3, 9.0)
	while not _main.world.is_solid_at(player.global_position):
		await get_tree().physics_frame
	player.process_mode = Node.PROCESS_MODE_INHERIT
	arena.summon()
	await _seconds(16.0)
	_say("== ngã xuống")
	_immortal = false
	player.state.health = 0.0
	while player.is_alive():
		await get_tree().process_frame
	_immortal = true
	await _seconds(20.0)
	_say("== bấm saga mới, mood %s" % _music.mood)
	_second_life = true
	_main.begin_anew()


func _seconds(time: float) -> void:
	await get_tree().create_timer(time, true, false, true).timeout


func _finish() -> void:
	_recorder.set_recording_active(false)
	var sound := _recorder.get_recording()
	sound.save_to_wav(_dir.path_join("master.wav"))
	print("GHI %.1f giây" % sound.get_length())
	get_tree().quit()
