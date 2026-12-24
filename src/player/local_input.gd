class_name LocalInput
extends Node
## Nguồn nhập từ bàn phím, chuột, tay cầm của máy này. Mỗi tick vật lý Player gọi poll() một lần.

## Khi đang xây, chuột và phím số thuộc về Building. action: attack, block, interact, zoom_in, zoom_out, cast_1..6, eat_1..5.
signal build_pressed(action: StringName)

const BUILD_ACTIONS: Array[StringName] = [&"attack", &"block", &"interact", &"zoom_in", &"zoom_out"]
const SAVE_PATH := "user://controls.cfg"
const MOUSE_RADIANS_PER_PIXEL := 0.0022
const STICK_LOOK_SPEED := Vector2(3.4, 2.2) ## radian/giây khi gạt hết cỡ
const EDGE_ACTIONS: Array[StringName] = [&"jump", &"dodge", &"interact", &"attack"]

static var mouse_sensitivity := 1.0
static var camera_shake := 1.0 ## 0 = tắt rung

var camera: CameraRig
var building := false ## Building bật và tắt

var steering := true ## vòng chọn đồ nghề đang mở thì chuột chọn món, không xoay camera

var _walk := false
var _tool: StringName = &""
var _swap := false
## Lần bấm giữa hai tick được giữ lại ở đây, nếu chỉ hỏi is_action_just_pressed thì sẽ mất khi FPS cao.
var _pressed: Dictionary[StringName, bool] = {}


static func set_mouse_sensitivity(value: float) -> void:
	mouse_sensitivity = value
	_save()


static func set_camera_shake(value: float) -> void:
	camera_shake = value
	_save()


static func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("mouse", "sensitivity", mouse_sensitivity)
	cfg.set_value("camera", "shake", camera_shake)
	cfg.save(SAVE_PATH)


func _ready() -> void:
	InputBindings.ensure()
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		mouse_sensitivity = clampf(float(cfg.get_value("mouse", "sensitivity", 1.0)), 0.2, 3.0)
		camera_shake = clampf(float(cfg.get_value("camera", "shake", 1.0)), 0.0, 1.0)


## Chỉ nhân vật của máy này mới được giữ chuột và camera.
func activate(rig: CameraRig) -> void:
	camera = rig
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion:
		if captured:
			# screen_relative không bị co theo tỉ lệ cửa sổ, nên độ nhạy như nhau ở mọi độ phân giải.
			var motion := (event as InputEventMouseMotion).screen_relative
			if not steering:
				return
			camera.orbit(motion * MOUSE_RADIANS_PER_PIXEL * mouse_sensitivity)
		return
	if event is InputEventMouseButton and event.pressed and not captured:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED # cú bấm đầu chỉ để lấy lại chuột
		return
	if building:
		for action: StringName in BUILD_ACTIONS + InputBindings.CAST_ACTIONS + InputBindings.EAT_ACTIONS:
			if event.is_action_pressed(action):
				build_pressed.emit(action)
				return
	for action: StringName in EDGE_ACTIONS + InputBindings.CAST_ACTIONS + InputBindings.EAT_ACTIONS:
		if event.is_action_pressed(action):
			_pressed[action] = true
	if event.is_action_pressed(&"walk_toggle"):
		_walk = not _walk
	elif event.is_action_pressed(&"zoom_in"):
		camera.zoom(-1.0)
	elif event.is_action_pressed(&"zoom_out"):
		camera.zoom(1.0)


func _process(delta: float) -> void:
	var stick := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
	if stick != Vector2.ZERO:
		camera.orbit(stick * stick.length() * STICK_LOOK_SPEED * delta)


## Giao diện chọn đồ cầm tay; rỗng nghĩa là đổi lại món trước đó.
func ask_tool(id: StringName) -> void:
	_tool = id
	_swap = id == &""


func poll() -> PlayerIntent:
	var intent := PlayerIntent.new()
	intent.move = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	intent.look_yaw = camera.yaw
	intent.look_pitch = camera.pitch
	intent.sprint = Input.is_action_pressed(&"sprint")
	intent.walk = _walk
	intent.jump_held = Input.is_action_pressed(&"jump")
	intent.jump = _pressed.has(&"jump")
	intent.dodge = _pressed.has(&"dodge")
	intent.interact = _pressed.has(&"interact")
	intent.attack = _pressed.has(&"attack")
	# Cú bấm chuột đầu tiên chỉ để lấy lại con trỏ, không được giơ khiên.
	intent.block = not building and Input.is_action_pressed(&"block") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	intent.cast_slot = InputBindings.CAST_ACTIONS.find_custom(_was_pressed)
	intent.eat_slot = InputBindings.EAT_ACTIONS.find_custom(_was_pressed)
	intent.tool = _tool
	intent.swap_tool = _swap
	_tool = &""
	_swap = false
	_pressed.clear()
	return intent


func _notification(what: int) -> void:
	# Phím bấm trước khi mở menu không được bật ra lúc quay lại.
	if what == NOTIFICATION_UNPAUSED:
		_pressed.clear()


func _was_pressed(action: StringName) -> bool:
	return _pressed.has(action)
