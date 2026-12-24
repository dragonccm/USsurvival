class_name SagaCard
extends Control
## Thẻ lớn giữa màn hình: khúc saga vừa mở, hoặc lời völva. Không khung, không chặn phím; lần lượt từng thẻ.

const FADE_IN := 0.9
const FADE_OUT := 1.1
const HOLD_BASE := 3.4
const HOLD_PER_LETTER := 0.034
const WIDTH := 1040.0
const TOP := 0.235 ## phần chiều cao màn hình: dưới thông báo, trên đầu nhân vật
const TITLE := 58
const VERSE := 27
const VOICE := 30
const VOICE_INK := Color(0.62, 0.98, 0.92)

var _queue: Array[Dictionary] = [] ## {step: SagaStep, gift} hoặc {voice: String, hold}
var _card: Dictionary = {}
var _age := 0.0
var _hold := 0.0
var _haze := GradientTexture2D.new()


func _ready() -> void:
	_haze.gradient = Gradient.new()
	_haze.gradient.set_color(0, Color.BLACK)
	_haze.gradient.set_color(1, Color(0, 0, 0, 0))
	_haze.fill = GradientTexture2D.FILL_RADIAL
	_haze.fill_from = Vector2(0.5, 0.5)
	_haze.fill_to = Vector2(1.0, 0.5)
	hide()


func open_chapter(step: SagaStep, gift: String) -> void:
	# Hai khúc xong liền nhau thì chỉ giữ khúc mới nhất, gộp phần thưởng.
	var waiting := _queue.filter(func(card: Dictionary) -> bool: return card.has("step"))
	for card: Dictionary in waiting:
		_queue.erase(card)
		gift = card.gift if gift == "" else gift
	_queue.append({"step": step, "gift": gift})


## Lời bà cắt ngang mọi thẻ đang hiện: người chơi vừa bấm để nghe.
func say(text: String, seconds: float) -> void:
	_card = {"voice": text}
	_age = 0.0
	_hold = seconds
	show()


func is_busy() -> bool:
	return not _card.is_empty()


## Chữ đang hiện, để kiểm thử.
func shown_title() -> String:
	return _card.step.title if _card.has("step") else String(_card.get("voice", ""))


func _process(delta: float) -> void:
	if _card.is_empty():
		if _queue.is_empty():
			hide()
			return
		_card = _queue.pop_front()
		_age = 0.0
		_hold = HOLD_BASE + (_card.step as SagaStep).verse.length() * HOLD_PER_LETTER
		show()
	if modulate.a <= 0.0: # đang nhường chỗ cho bảng khác: đứng chờ
		return
	_age += delta
	if _age >= FADE_IN + _hold + FADE_OUT:
		_card = {}
	queue_redraw()


func _draw() -> void:
	if _card.is_empty():
		return
	var alpha := smoothstep(0.0, FADE_IN, _age) * (1.0 - smoothstep(FADE_IN + _hold, FADE_IN + _hold + FADE_OUT, _age))
	var middle := size.x * 0.5
	var y := size.y * TOP
	draw_texture_rect(_haze, Rect2(middle - WIDTH * 0.62, y - 90, WIDTH * 1.24, 380), false, Color(1, 1, 1, 0.58 * alpha))
	if _card.has("voice"):
		_draw_voice(middle, y + 24, alpha)
	else:
		_draw_chapter(_card.step, _card.gift, middle, y, alpha)


func _draw_chapter(step: SagaStep, gift: String, middle: float, y: float, alpha: float) -> void:
	var reveal := smoothstep(0.0, 1.0, _age / 1.5)
	NorseStyle.draw_centered(self, Vector2(middle, y), step.chapter, 24, Color(NorseStyle.GOLD, alpha), 6, Color(NorseStyle.SHADOW, alpha * 0.85))
	_line(NorseStyle.TITLE_FONT, step.title, middle, y + 66, TITLE, Color(NorseStyle.GOLD_BRIGHT, alpha))
	NorseStyle.draw_braid(self, Vector2(middle, y + 94), 60 + 200 * reveal, 7.0, Color(NorseStyle.GOLD, alpha))
	var row := y + 142
	for i in step.verse.split("\n").size(): # từng câu thơ hiện sau câu trước
		var late := smoothstep(0.7 + i * 0.7, 1.5 + i * 0.7, _age)
		_line(NorseStyle.BODY_FONT, step.verse.split("\n")[i], middle, row, VERSE, Color(NorseStyle.BONE, alpha * late))
		row += 38
	if gift != "":
		_line(NorseStyle.BODY_FONT, gift, middle, row + 16, 25, Color(1.0, 0.86, 0.5, alpha * smoothstep(2.2, 3.0, _age)))


func _draw_voice(middle: float, y: float, alpha: float) -> void:
	var lines: PackedStringArray = _card.voice.split("\n")
	for i in lines.size():
		var late := smoothstep(i * 1.1, i * 1.1 + 0.8, _age)
		_line(NorseStyle.TITLE_FONT, lines[i], middle, y + i * 46, VOICE, Color(VOICE_INK, alpha * late))


func _line(font: Font, text: String, middle: float, baseline: float, font_size: int, color: Color) -> void:
	var at := Vector2(middle - font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x * 0.5, baseline)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 9, Color(NorseStyle.SHADOW, color.a * 0.85))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
