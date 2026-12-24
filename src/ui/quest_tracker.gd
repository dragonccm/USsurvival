class_name QuestTracker
extends Control
## Nhiệm vụ đang làm (góc trái trên, mờ đi khi lâu không đổi), la bàn và thẻ khúc saga.
## Tự nhường chỗ cho thanh boss, túi đồ, màn hình ngã xuống và bảng số đo.

const WIDTH := 350.0
const AT := Vector2(40, 40)
const BRIGHT_TIME := 9.0
const DIM := 0.5
const FADE := 1.6 ## phần alpha mỗi giây
const REFRESH := 0.4
const TITLE := 25
const TASK := 18
const PART := 17
const COMPASS_TOP := 12.0
const COMPASS_REST := 0.85
const PULSE := 0.6

var player: Player: set = _set_player
var main: Node: set = _set_main ## Main: harvest, building, arena, saga, state
var above: Control ## bảng F3 cùng góc: đang mở thì khung nhiệm vụ nằm xuống dưới nó
var boss_bar: BossBar
var satchel: SatchelPanel

var _panel := Control.new()
var _compass := CompassStrip.new()
var _card := SagaCard.new()
var _now: Dictionary = {}
var _bright := 0.0
var _wait := 0.0
var _pulse := 0.0


func _ready() -> void:
	add_child(_panel)
	_panel.position = AT
	_panel.size = Vector2(WIDTH, 160)
	_panel.modulate.a = 0.0
	_panel.draw.connect(_draw_panel)
	add_child(_compass)
	_compass.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	_compass.position.y = COMPASS_TOP
	add_child(_card)
	_card.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for part: Control in [_panel, _card]:
		part.mouse_filter = MOUSE_FILTER_IGNORE
	Events.saga_changed.connect(_on_changed)


func _set_player(value: Player) -> void:
	player = value
	_compass.player = value


func _set_main(value: Node) -> void:
	main = value
	if main and main.get(&"saga") is Saga:
		main.saga.chapter_opened.connect(_card.open_chapter)
		main.saga.voiced.connect(_card.say)
		_on_changed()


func _on_changed() -> void:
	_bright = BRIGHT_TIME
	_pulse = PULSE
	_wait = 0.0


func _process(delta: float) -> void:
	if main == null or player == null:
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = REFRESH
		_now = main.saga.current()
		_compass.targets.assign(_now.get("targets", []))
		_compass.targets = _compass.targets
		_compass.home = _home()
		_panel.queue_redraw()
	_bright = maxf(_bright - delta, 0.0)
	if _pulse > 0.0:
		_pulse = maxf(_pulse - delta, 0.0)
		_panel.queue_redraw()
	var alive := player.is_alive()
	var fighting := boss_bar != null and boss_bar.is_showing()
	var bag := satchel != null and satchel.is_open()
	var step := delta * FADE
	var wanted := 0.0 if _now.is_empty() or fighting or bag or not alive or _card.is_busy() else (1.0 if _bright > 0.0 else DIM)
	_panel.modulate.a = move_toward(_panel.modulate.a, wanted, step)
	_compass.modulate.a = move_toward(_compass.modulate.a, 0.0 if fighting or not alive else COMPASS_REST, step * 2.0)
	_card.modulate.a = move_toward(_card.modulate.a, 0.0 if bag or fighting or not alive else 1.0, step * 3.0)
	var top := AT.y + (above.size.y + 18.0 if above and above.visible else 0.0)
	_panel.position.y = lerpf(_panel.position.y, top, 1.0 - exp(-14.0 * delta))


## Giường, rồi tới bếp đầu tiên đã dựng, rồi tới trại khởi đầu.
func _home() -> Vector3:
	for spot: Vector3 in [main.building.respawn_point(), main.building.hearth_point()]:
		if spot.is_finite():
			return spot
	return main.camp.global_position


func _draw_panel() -> void:
	if _now.is_empty():
		return
	var room := WIDTH - 26.0
	var font := NorseStyle.BODY_FONT
	var tall := font.get_multiline_string_size(_now.text, HORIZONTAL_ALIGNMENT_LEFT, room, TASK).y
	var parts: Array = _now.parts.filter(func(part: Dictionary) -> bool: return part.label != "")
	var rows := ceili(parts.size() / 2.0)
	var height := 50.0 + tall + rows * 30.0 + (8.0 if rows else 0.0)
	var ink := Color(NorseStyle.SHADOW, 0.60)
	var clear := Color(NorseStyle.SHADOW, 0.0)
	_panel.draw_polygon([Vector2(0, -8), Vector2(WIDTH + 60, -8), Vector2(WIDTH + 60, height), Vector2(0, height)], [ink, clear, clear, ink])
	var glow := _pulse / PULSE
	_panel.draw_rect(Rect2(0, -8, 3, height + 8), NorseStyle.GOLD.lerp(Color.WHITE, glow * 0.7))
	NorseStyle.draw_diamond(_panel, Vector2(1.5, -8), 5.0 + 2.0 * glow, NorseStyle.GOLD_BRIGHT)
	_text(NorseStyle.TITLE_FONT, Vector2(18, 20), _now.title, TITLE, NorseStyle.GOLD_BRIGHT)
	_panel.draw_multiline_string_outline(font, Vector2(18, 50), _now.text, HORIZONTAL_ALIGNMENT_LEFT, room, TASK, -1, 5, NorseStyle.SHADOW)
	_panel.draw_multiline_string(font, Vector2(18, 50), _now.text, HORIZONTAL_ALIGNMENT_LEFT, room, TASK, -1, NorseStyle.BONE)
	for i in parts.size():
		var cell := Vector2(18 + (i % 2) * room * 0.5, 50 + tall + (i / 2) * 30.0)
		_draw_part(parts[i], cell, room * 0.5 - 16.0)


func _draw_part(part: Dictionary, at: Vector2, wide: float) -> void:
	var done: bool = part.have >= part.need
	var color := Color(0.62, 0.88, 0.52) if done else NorseStyle.BONE
	_text(NorseStyle.BODY_FONT, at + Vector2(0, 4), part.label, PART, color)
	var tally := "%d/%d" % [part.have, part.need]
	_text(NorseStyle.BODY_FONT, at + Vector2(wide - NorseStyle.BODY_FONT.get_string_size(tally, HORIZONTAL_ALIGNMENT_LEFT, -1, PART).x, 4), tally, PART, color)
	_panel.draw_rect(Rect2(at + Vector2(0, 11), Vector2(wide, 3)), Color(NorseStyle.SHADOW, 0.8))
	_panel.draw_rect(Rect2(at + Vector2(0, 11), Vector2(wide * part.have / maxf(part.need, 1.0), 3)), color if done else NorseStyle.GOLD)


func _text(font: Font, at: Vector2, text: String, font_size: int, color: Color) -> void:
	_panel.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, NorseStyle.SHADOW)
	_panel.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
