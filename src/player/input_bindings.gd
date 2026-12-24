class_name InputBindings
extends RefCounted
## Khai báo phím mặc định bằng code. Hành động đã có trong InputMap thì giữ nguyên để người chơi đổi phím được.

const DEADZONE := 0.2
const KEYS := {
	&"move_forward": [KEY_W, KEY_UP], &"move_back": [KEY_S, KEY_DOWN],
	&"move_left": [KEY_A, KEY_LEFT], &"move_right": [KEY_D, KEY_RIGHT],
	&"sprint": [KEY_SHIFT], &"walk_toggle": [KEY_CTRL], &"jump": [KEY_SPACE],
	&"dodge": [KEY_Q], &"interact": [KEY_E], &"attack": [], &"block": [], &"pause": [KEY_ESCAPE],
	&"debug_overlay": [KEY_F3], &"cycle_graphics": [KEY_F4],
	&"look_left": [], &"look_right": [], &"look_up": [], &"look_down": [],
	&"zoom_in": [], &"zoom_out": [],
	&"cast_1": [KEY_1], &"cast_2": [KEY_2], &"cast_3": [KEY_3], &"cast_4": [KEY_4],
	&"cast_5": [KEY_R], &"cast_6": [KEY_F],
	&"build": [KEY_B], &"satchel": [KEY_TAB], &"craft": [KEY_C], &"tool_wheel": [KEY_X],
	&"eat_1": [KEY_5], &"eat_2": [KEY_6], &"eat_3": [KEY_7], &"eat_4": [KEY_8], &"eat_5": [KEY_9],
}
## Theo thứ tự ô, chỉ số trong mảng chính là cast_slot / eat_slot.
const CAST_ACTIONS: Array[StringName] = [&"cast_1", &"cast_2", &"cast_3", &"cast_4", &"cast_5", &"cast_6"]
const EAT_ACTIONS: Array[StringName] = [&"eat_1", &"eat_2", &"eat_3", &"eat_4", &"eat_5"]
const MOUSE := {
	&"attack": MOUSE_BUTTON_LEFT, &"block": MOUSE_BUTTON_RIGHT,
	&"zoom_in": MOUSE_BUTTON_WHEEL_UP, &"zoom_out": MOUSE_BUTTON_WHEEL_DOWN,
}
const PAD_BUTTONS := {
	&"jump": JOY_BUTTON_A, &"dodge": JOY_BUTTON_B, &"interact": JOY_BUTTON_X,
	&"attack": JOY_BUTTON_RIGHT_SHOULDER, &"sprint": JOY_BUTTON_LEFT_SHOULDER,
	&"walk_toggle": JOY_BUTTON_LEFT_STICK, &"pause": JOY_BUTTON_START,
	&"tool_wheel": JOY_BUTTON_DPAD_LEFT, &"craft": JOY_BUTTON_DPAD_RIGHT,
	&"zoom_in": JOY_BUTTON_DPAD_UP, &"zoom_out": JOY_BUTTON_DPAD_DOWN,
}
const PAD_AXES := {
	&"move_left": [JOY_AXIS_LEFT_X, -1.0], &"move_right": [JOY_AXIS_LEFT_X, 1.0],
	&"move_forward": [JOY_AXIS_LEFT_Y, -1.0], &"move_back": [JOY_AXIS_LEFT_Y, 1.0],
	&"block": [JOY_AXIS_TRIGGER_LEFT, 1.0],
	&"look_left": [JOY_AXIS_RIGHT_X, -1.0], &"look_right": [JOY_AXIS_RIGHT_X, 1.0],
	&"look_up": [JOY_AXIS_RIGHT_Y, -1.0], &"look_down": [JOY_AXIS_RIGHT_Y, 1.0],
}


static func ensure() -> void:
	for action: StringName in KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, DEADZONE)
		for event in _default_events(action):
			event.device = -1 # nhận mọi thiết bị
			InputMap.action_add_event(action, event)


static func _default_events(action: StringName) -> Array[InputEvent]:
	var events: Array[InputEvent] = []
	for code: Key in KEYS[action]:
		var key := InputEventKey.new()
		key.physical_keycode = code # theo vị trí phím, không phụ thuộc bố cục AZERTY/QWERTZ
		events.append(key)
	if MOUSE.has(action):
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE[action]
		events.append(mouse)
	if PAD_BUTTONS.has(action):
		var button := InputEventJoypadButton.new()
		button.button_index = PAD_BUTTONS[action]
		events.append(button)
	if PAD_AXES.has(action):
		var axis := InputEventJoypadMotion.new()
		axis.axis = PAD_AXES[action][0]
		axis.axis_value = PAD_AXES[action][1]
		events.append(axis)
	return events
