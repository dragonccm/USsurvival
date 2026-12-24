class_name DebugOverlay
extends MarginContainer
## F3: số đo hiệu năng. Chỉ gom số liệu khi đang mở.

const WINDOW := 240 ## số khung gần nhất dùng để tính 1% thấp nhất
const REFRESH := 0.25

var player: Player

var _frames := PackedFloat32Array()
var _cursor := 0
var _wait := 0.0
var _text: Label


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right", "top", "bottom"]:
		add_theme_constant_override("margin_" + side, 14)
	_text = NorseStyle.label(20, NorseStyle.BONE)
	add_child(_text)


func _process(delta: float) -> void:
	if not visible:
		return
	if _frames.size() < WINDOW:
		_frames.append(delta)
	else:
		_frames[_cursor] = delta
		_cursor = (_cursor + 1) % WINDOW
	_wait -= delta
	if _wait <= 0.0:
		_wait = REFRESH
		_text.text = _report()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.03, 0.72))
	draw_rect(Rect2(Vector2.ZERO, size), NorseStyle.GOLD_DARK, false, 1.0)


func _report() -> String:
	var total := 0.0
	for frame in _frames:
		total += frame
	var sorted := _frames.duplicate()
	sorted.sort()
	var worst := sorted[int((sorted.size() - 1) * 0.99)]
	var lines: Array[String] = [
		"FPS %d   1%% thấp %d" % [roundi(_frames.size() / total), roundi(1.0 / worst)],
		"Draw call %d" % Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"VRAM %d MB" % (Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0),
		"Đồ hoạ %s" % PauseMenu.PRESET_NAMES[Graphics.preset],
	]
	if player:
		var p := player.global_position
		lines.append("Vị trí %.1f  %.1f  %.1f" % [p.x, p.y, p.z])
		lines.append("%s   %.1f m/s" % [Player.Mode.find_key(player.mode), player.ground_speed()])
	return "\n".join(lines)
