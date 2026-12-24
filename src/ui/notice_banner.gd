class_name NoticeBanner
extends Control
## Thông báo ngắn hiện lần lượt ở phía trên giữa màn hình.

const HOLD := 2.8
const FADE_IN := 0.35
const FADE_OUT := 0.8
const QUEUE_MAX := 4
const HOLD_PER_LETTER := 0.06 ## câu dài cần nhiều thời gian đọc hơn

var _queue: Array[String] = []
var _text: Label
var _busy := false
var _tween: Tween
var _haze := GradientTexture2D.new()


func _ready() -> void:
	_haze.gradient = Gradient.new()
	_haze.gradient.set_color(0, Color.BLACK)
	_haze.gradient.set_color(1, Color(0, 0, 0, 0))
	_haze.fill = GradientTexture2D.FILL_RADIAL
	_haze.fill_from = Vector2(0.5, 0.5)
	_haze.fill_to = Vector2(1.0, 0.5)
	modulate.a = 0.0
	custom_minimum_size = Vector2(900, 84)
	_text = NorseStyle.label(32, NorseStyle.GOLD_BRIGHT, NorseStyle.TITLE_FONT)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.resized.connect(queue_redraw)
	add_child(_text)
	Events.notice.connect(push)


func push(message: String) -> void:
	if (_busy and _queue.is_empty() and message == _text.text) or (not _queue.is_empty() and message == _queue[-1]):
		return
	if _queue.size() == QUEUE_MAX:
		_queue.pop_front()
	_queue.append(message)
	if not _busy:
		_show_next()


## Hiện ngay, bỏ những gì đang chờ (vd bấm F4 liên tục).
func replace(message: String) -> void:
	_queue.assign([message])
	if _tween:
		_tween.kill()
	_show_next()


func _show_next() -> void:
	_busy = not _queue.is_empty()
	if not _busy:
		return
	_text.text = _queue.pop_front()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, FADE_IN)
	_tween.tween_interval(maxf(HOLD, _text.text.length() * HOLD_PER_LETTER))
	_tween.tween_property(self, "modulate:a", 0.0, FADE_OUT)
	_tween.tween_callback(_show_next)


func _draw() -> void:
	# Vệt tối tan dần ra mọi phía thay cho khung, để chữ đọc được trên nền trời sáng.
	draw_texture_rect(_haze, Rect2(0, -36, size.x, _text.size.y + 84), false, Color(1, 1, 1, 0.42))
	NorseStyle.draw_braid(self, Vector2(size.x * 0.5, _text.size.y + 24), 120, 6.0, NorseStyle.GOLD)
