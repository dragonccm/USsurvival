extends Node3D
## Sân tập có thể chơi tay hoặc chạy kịch bản để chụp ảnh:
## --act=walk|run|sprint|jump|dodge|swim|attack|run_attack|combo|block|block_walk|block_back|parry|hit|stagger|death|thrown|guard_break|wake|gather|cast|eat|idle|hurt|pause|debug  --shots=TIỀN_TỐ  --frames=N  --every=GIÂY
## --act=clip --clip=TÊN phát thẳng một clip của nhân vật
## --keys="0:w 1:wS 2: 2.5:db 3:x" (giây:phím; w a s d đi, S nước rút, W đi bộ, b khiên, j nhảy, q né, x chém, c phép, h trúng đòn, y90 xoay camera)
## --sheet=ảnh.png --cols=8 --count=16 --every=GIÂY (ghép khung liên tiếp vào một ảnh; chạy với --fixed-fps 60)
## --cam=side|front|back|rig  --at=x,y,z  --yaw=ĐỘ  --wait=GIÂY  --hud=0  --full (HUD có đủ món ăn, trạng thái, khiên rune)

const CAMERA_OFFSETS := {
	"side": Vector3(3.0, 0.9, 0.0), "front": Vector3(0.0, 1.1, -3.0), "back": Vector3(0.0, 1.2, 3.0),
	"front34": Vector3(1.6, 0.9, -2.7), "back34": Vector3(1.7, 1.2, 2.7),
	"grip": Vector3(1.5, 1.4, -1.2), "food": Vector3(2.2, 0.9, 1.2),
}

var _args := DevArgs.parse()
var _time := 0.0
var _act: String = _args.get("act", "idle")
var _tapped := false
var _struck := false
var _segment := -1
var _look := 0.0

@onready var player: Player = $Player
@onready var hud: Hud = $Hud
@onready var watcher: Camera3D = $Watcher


func _ready() -> void:
	var at: String = _args.get("at", "0,0.1,0")
	var p := at.split_floats(",")
	player.global_position = Vector3(p[0], p[1], p[2])
	player.reset_physics_interpolation()
	player.setup($Course)
	var state := WorldState.new()
	state.day = 3
	state.time_of_day = float(_args.get("time", 17.4))
	hud.bind(player, state)
	hud.visible = _args.get("hud", "1") == "1"
	if _args.has("full"):
		_fill_hud()
	if _act not in ["keys", "attack", "combo", "block", "parry", "hit", "stagger", "death", "thrown", "guard_break"]:
		$Dummy.queue_free()
	for i in FoodCatalog.ORDER.size():
		Pickup.drop($Course, FoodCatalog.ORDER[i], Vector3(1.0 + 0.6 * i, 0.5, -1.2))
	if _act == "gather":
		Pickup.drop($Course, FoodCatalog.ORDER[0], Vector3(0.15, 0.4, -0.9))
	if _args.has("shots") or _args.has("sheet"):
		player.intent_source = _scripted_intent
		player.camera_rig.yaw = deg_to_rad(float(_args.get("yaw", 0)))
		_capture()


func _process(delta: float) -> void:
	_time += delta
	var view: String = _args.get("cam", "rig")
	if CAMERA_OFFSETS.has(view):
		var yaw := deg_to_rad(float(_args.get("yaw", 0)))
		var target := player.get_global_transform_interpolated().origin
		watcher.make_current()
		watcher.global_position = target + CAMERA_OFFSETS[view].rotated(Vector3.UP, yaw)
		watcher.look_at(target + (Vector3(2.2, 0.1, -1.2) if view == "food" else Vector3.UP * 0.9))


## Đoạn phím đang giữ theo lịch --keys; động tác bấm một lần chỉ bật ở tick đầu của đoạn.
func _keyed_intent() -> PlayerIntent:
	var intent := PlayerIntent.new()
	var now := ""
	var index := -1
	var parts := String(_args.keys).split(" ", false)
	for i in parts.size():
		if float(parts[i].get_slice(":", 0)) <= _time:
			now = parts[i].get_slice(":", 1)
			index = i
	if now.contains("y"):
		_look = deg_to_rad(float(now.get_slice("y", 1)))
		now = now.get_slice("y", 0)
	intent.look_yaw = _look
	player.camera_rig.yaw = lerp_angle(player.camera_rig.yaw, _look, 0.15)
	intent.move = Vector2(float(now.contains("d")) - float(now.contains("a")), float(now.contains("s")) - float(now.contains("w")))
	intent.sprint = now.contains("S")
	if now.contains("W"):
		intent.walk = true
		intent.move.y = -1.0
	intent.block = now.contains("b")
	intent.jump_held = now.contains("j")
	if index != _segment:
		_segment = index
		intent.jump = now.contains("j")
		intent.dodge = now.contains("q")
		intent.attack = now.contains("x")
		intent.cast_slot = 1 if now.contains("c") else -1
		if now.contains("h"):
			$Dummy.attack(player, 5.0, 5.0)
	return intent


func _scripted_intent() -> PlayerIntent:
	if _args.has("keys"):
		return _keyed_intent()
	var intent := PlayerIntent.new()
	intent.look_yaw = deg_to_rad(float(_args.get("yaw", 0)))
	var moving := _act in ["walk", "run", "sprint", "dodge", "swim", "run_attack", "run_jump", "block_walk"]
	intent.move = Vector2(0, -1) if moving else Vector2.ZERO
	if _act == "block_back":
		intent.move = Vector2(0, 1)
	intent.walk = _act == "walk"
	intent.sprint = _act == "sprint"
	var start := float(_args.get("wait", 1.0))
	var due := _time >= start
	intent.jump = due and _act in ["jump", "run_jump"]
	intent.jump_held = intent.jump
	intent.dodge = due and _act == "dodge"
	intent.attack = _act == "combo" and due or _once(due and _act in ["attack", "run_attack"])
	intent.block = due and _act in ["block", "block_walk", "block_back", "parry", "guard_break"]
	intent.cast_slot = 1 if _once(due and _act == "cast") else -1
	intent.eat_slot = 0 if _once(due and _act == "eat") else -1
	intent.interact = _once(due and _act == "gather")
	if due and not _struck and _act == "clip":
		_struck = true
		player.avatar.animation.act(StringName(_args.clip), true)
	if due and not _struck and _act == "guard_break" and _time > start + 0.4:
		_struck = true
		player.state.stamina = 4.0
		$Dummy.attack(player, 20.0, 5.0)
	if due and not _struck and _act in ["thrown", "wake"]:
		_struck = true
		if _act == "wake":
			player.respawn(player.global_position)
		else:
			player.die(true)
	if due and not _struck and _act in ["parry", "hit", "stagger", "death"]:
		_struck = _act != "parry" or player.is_blocking()
		if _struck:
			$Dummy.attack(player, 999.0 if _act == "death" else 14.0, 99.0 if _act == "stagger" else 5.0)
	return intent


## Bấm đúng một lần khi tới giờ.
func _once(due: bool) -> bool:
	var fire := due and not _tapped
	_tapped = _tapped or due
	return fire


func _fill_hud() -> void:
	var s := player.state
	for id: StringName in [&"soup", &"mead", &"honey"]:
		s.satchel[id] = 3
		s.eat(id)
	s.satchel[&"mushroom"] = 0
	s.foods[1].left *= 0.4
	s.foods[2].left *= 0.15
	s.status.apply(Survival.RESTED, 412.0)
	s.status.apply(Survival.WET)
	s.status.apply(load("res://data/effects/burning.tres"), 60.0)
	s.status.apply(load("res://data/effects/chilled.tres"), 30.0)
	s.ward = 30.0
	s.ward_time = 60.0


func _capture() -> void:
	await get_tree().create_timer(float(_args.get("wait", 1.0))).timeout
	match _act:
		"hurt":
			player.state.health *= 0.45
			player.state.stamina *= 0.6
			player.state.regen_wait = 9.0
			Events.notice.emit("Bình minh ngày thứ 3 ló rạng trên Midgard")
			await get_tree().create_timer(0.6).timeout
		"pause": hud.set_paused(true)
		"debug":
			hud.toggle_debug()
			await get_tree().create_timer(1.2).timeout
	if _args.has("sheet"):
		await _contact_sheet()
		get_tree().quit()
		return
	for i in int(_args.get("frames", 1)):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%02d.png" % [_args.shots, i])
		await get_tree().create_timer(float(_args.get("every", 0.1))).timeout
	get_tree().quit()


func _contact_sheet() -> void:
	var fill := DirectionalLight3D.new() # đèn theo máy quay để thấy rõ tay chân
	fill.light_energy = 1.1
	watcher.add_child(fill)
	var count := int(_args.get("count", 16))
	var cols := int(_args.get("cols", 8))
	var cell := get_viewport().get_texture().get_image().get_size()
	var sheet := Image.create_empty(cell.x * cols, cell.y * ceili(float(count) / cols), false, Image.FORMAT_RGB8)
	var due := _time
	for i in count:
		while _time < due:
			await get_tree().process_frame
		due += float(_args.get("every", 0.05))
		await RenderingServer.frame_post_draw
		var shot := get_viewport().get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, shot.get_size()), Vector2i(i % cols, i / cols) * cell)
	sheet.save_png(_args.sheet)
