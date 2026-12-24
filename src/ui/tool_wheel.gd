class_name ToolWheel
extends Control
## Vòng chọn đồ cầm tay: giữ X (hoặc nút D-pad trái), đưa chuột về món muốn cầm rồi nhả ra.

const RADIUS := 158.0
const INNER := 56.0
const SLOT := 74.0
const PICK := 150.0
const DIM := Color(0.04, 0.04, 0.05, 0.55)

var player: Player

var _open := false
var _hover := -1
var _tools: Array[StringName] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func bind(value: Player) -> void:
	player = value
	if player:
		Events.player_died.connect(func(who: Node3D) -> void:
			if who == player:
				_close(false))


func is_open() -> bool:
	return _open


func _input(event: InputEvent) -> void:
	if player == null or event.is_echo():
		return
	if not _open:
		if get_tree().paused or not player.is_alive():
			return
		if event.is_action_pressed(&"tool_wheel") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_open_wheel()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_released(&"tool_wheel"):
		_close(true)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"pause"):
		_close(false)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_close(true)
		get_viewport().set_input_as_handled()


func _open_wheel() -> void:
	_tools = player.state.tools()
	if _tools.is_empty():
		return
	_open = true
	visible = true
	_hover = maxi(_tools.find(player.state.tool), 0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.local_input.steering = false
	queue_redraw()


func _close(commit: bool) -> void:
	if not _open:
		return
	_open = false
	visible = false
	player.local_input.steering = true
	if commit and _hover >= 0 and _hover < _tools.size():
		player.local_input.ask_tool(_tools[_hover])
	if not get_tree().paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	queue_redraw()


func _process(_delta: float) -> void:
	if not _open:
		return
	if player == null or not player.is_alive() or get_tree().paused:
		_close(false)
		return
	var center := _center()
	var gap := get_viewport().get_mouse_position() - center
	if gap.length() >= INNER:
		var angle := gap.angle()
		var chosen := -1
		var best := INF
		for i in _tools.size():
			var at := center + _slot_center(i)
			var d := at.distance_to(get_viewport().get_mouse_position())
			if d < best:
				best = d
				chosen = i
		if chosen != _hover:
			_hover = chosen
			queue_redraw()


func _center() -> Vector2:
	return size * 0.5


func _slot_center(i: int) -> Vector2:
	var count := _tools.size()
	var angle := -PI * 0.5 + TAU * float(i) / maxf(float(count), 1.0)
	return Vector2.from_angle(angle) * PICK


func _draw() -> void:
	if not _open or _tools.is_empty():
		return
	var center := _center()
	draw_rect(Rect2(Vector2.ZERO, size), DIM)
	draw_circle(center, RADIUS, Color(0.03, 0.03, 0.04, 0.86))
	draw_arc(center, RADIUS, 0.0, TAU, 64, NorseStyle.GOLD_DARK, 2.0, true)
	draw_arc(center, INNER, 0.0, TAU, 48, NorseStyle.GOLD_DARK, 1.5, true)
	for i in _tools.size():
		var id := _tools[i]
		var at := center + _slot_center(i)
		var on := i == _hover
		var box := Rect2(at - Vector2(SLOT, SLOT) * 0.5, Vector2(SLOT, SLOT))
		draw_rect(box, Color(0.38, 0.28, 0.13, 0.95) if on else Color(0.10, 0.11, 0.13, 0.92))
		draw_rect(box, NorseStyle.GOLD_BRIGHT if on else NorseStyle.GOLD_DARK, false, 3.0 if on else 1.5)
		NorseIcons.draw(self, SatchelPanel.icon_of(id), at - Vector2(0, 4), SLOT * 0.32,
			SatchelPanel.tint_of(id) if on else SatchelPanel.tint_of(id).lerp(NorseStyle.BONE, 0.35))
		var item := ItemCatalog.find(id)
		NorseStyle.draw_centered(self, at + Vector2(0, SLOT * 0.5 + 20), item.display_name if item else String(id),
			15, NorseStyle.GOLD_BRIGHT if on else NorseStyle.BONE)
	var held := ItemCatalog.find(player.state.tool)
	NorseStyle.draw_centered(self, center + Vector2(0, 7), held.display_name if held else "Rìu", 21, NorseStyle.GOLD_BRIGHT)
	var hint_y := maxf(RADIUS + 38.0, PICK + SLOT * 0.5 + 52.0)
	NorseStyle.draw_centered(self, Vector2(center.x, center.y + hint_y), "Nhả X để cầm", 17, NorseStyle.BONE.darkened(0.2))
