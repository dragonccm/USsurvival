class_name BossBar
extends Control
## Trên giữa: tên boss, thanh máu có mốc giai đoạn và vệt máu vừa mất, dưới là thanh choáng.

const WIDTH := 780.0
const BAR := 22.0
const TOP := 62.0
const TITLE_SIZE := 30
const TITLE_Y := 48.0
const POISE_Y := 90.0
const POISE := 6.0
const FILL_TIME := 3.2 ## thanh dâng đầy lúc boss trồi lên
const FADE := 0.8
const TRAIL_WAIT := 0.55
const TRAIL_RATE := 2.6
const ICE := Color(0.30, 0.70, 0.92)
const ICE_DEEP := Color(0.10, 0.30, 0.55)
const HEART := Color(0.62, 0.42, 0.95) ## giai đoạn cuối
const TRAIL := Color(0.95, 0.93, 0.85)
const POISE_COLOR := Color(0.95, 0.72, 0.28)

var player: Player
var main: Node ## Main: harvest, building, arena, saga, state

var _boss: Node3D
var _age := 0.0
var _ratio := 1.0
var _trail := 1.0
var _wait := 0.0
var _alpha := 0.0
var _hit := 0.0
var _poise := 0.0
var _phase := 1
var _phase_flash := 0.0
var _ended := false


func _ready() -> void:
	Events.boss_started.connect(_on_started)
	Events.boss_ended.connect(_on_ended)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func is_open() -> bool:
	return _boss != null and not _ended


## Còn chiếm chỗ trên màn hình, kể cả lúc đang mờ dần sau trận.
func is_showing() -> bool:
	return visible and _boss != null


func _on_started(boss: Node3D) -> void:
	_boss = boss
	_age = 0.0
	_ratio = 1.0
	_trail = 1.0
	_phase = 1
	_poise = 0.0
	_ended = false
	show()


func _on_ended(_who: Node3D, won: bool) -> void:
	_ended = true
	if won:
		_ratio = 0.0
		_wait = 0.0


func _process(delta: float) -> void:
	if _boss == null: # Hud bật cả hàng mảnh lúc vào game, chưa có boss thì đứng yên
		return
	_age += delta
	_alpha = move_toward(_alpha, 0.0 if _ended and _trail - _ratio < 0.02 else 1.0, delta / FADE)
	if _ended and _alpha <= 0.0:
		hide()
		_boss = null
		return
	if not _ended and is_instance_valid(_boss):
		var now: float = _boss.health_ratio()
		if now < _ratio - 0.0005:
			_wait = TRAIL_WAIT
			_hit = 1.0
		_ratio = now
		_poise = lerpf(_poise, _boss.stagger_ratio() if _boss.has_method(&"stagger_ratio") else 0.0, 1.0 - exp(-12.0 * delta))
		if _boss.phase != _phase:
			_phase = _boss.phase
			_phase_flash = 1.0
	_wait -= delta
	if _wait <= 0.0:
		_trail = maxf(lerpf(_trail, _ratio, 1.0 - exp(-TRAIL_RATE * delta)), _ratio)
	_hit = maxf(_hit - delta * 5.0, 0.0)
	_phase_flash = maxf(_phase_flash - delta * 0.8, 0.0)
	modulate.a = _alpha
	queue_redraw()


func _draw() -> void:
	if _boss == null:
		return
	var middle := size.x * 0.5
	var left := middle - WIDTH * 0.5
	var fill := 1.0 - pow(1.0 - clampf(_age / FILL_TIME, 0.0, 1.0), 3.0)
	_draw_title(middle)
	var bar := Rect2(left, TOP, WIDTH, BAR)
	draw_colored_polygon(_blade(bar.grow(5), 1.0), NorseStyle.SHADOW)
	draw_colored_polygon(_blade(bar.grow(2), 1.0), NorseStyle.IRON_EDGE.darkened(0.3))
	draw_colored_polygon(_blade(bar, 1.0), Color(0.02, 0.03, 0.05, 0.96))
	if _trail > _ratio + 0.001:
		draw_colored_polygon(_blade(bar.grow(-3), _trail * fill), TRAIL)
	var tone := (HEART if _phase >= 3 else ICE).lerp(Color.WHITE, 0.55 * _hit + 0.45 * _phase_flash)
	if _ratio * fill > 0.002:
		_shade(_blade(bar.grow(-3), _ratio * fill), bar, tone)
	var rim := _blade(bar.grow(1), 1.0)
	rim.append(rim[0])
	draw_polyline(rim, NorseStyle.GOLD.lerp(NorseStyle.GOLD_BRIGHT, _phase_flash), 2.0, true)
	_draw_notches(bar)
	for side: float in [-1.0, 1.0]:
		NorseStyle.draw_diamond(self, Vector2(middle + side * (WIDTH * 0.5 + 9.0), TOP + BAR * 0.5), 10.0, NorseStyle.GOLD)
	_draw_poise(middle)


func _draw_title(middle: float) -> void:
	var text: String = _boss.display_title()
	var reveal := clampf(_age / 1.2, 0.0, 1.0)
	var font := NorseStyle.TITLE_FONT
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE).x
	var at := Vector2(middle - wide * 0.5, TITLE_Y)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE, 8, Color(NorseStyle.SHADOW, 0.9 * reveal))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE, Color(NorseStyle.GOLD_BRIGHT, reveal))
	for side: float in [-1.0, 1.0]:
		var near := middle + side * (wide * 0.5 + 22.0)
		var far := middle + side * lerpf(wide * 0.5 + 22.0, WIDTH * 0.5, reveal)
		if absf(far - near) > 10.0:
			NorseStyle.draw_braid(self, Vector2((near + far) * 0.5, TITLE_Y - 10.0), absf(far - near) * 0.5, 4.0, NorseStyle.GOLD)


## Mốc giai đoạn: đinh thoi, đã vượt qua thì tối đi.
func _draw_notches(bar: Rect2) -> void:
	if not _boss.has_method(&"phase_marks"):
		return
	var marks: Vector2 = _boss.phase_marks()
	for i in 2:
		var x := bar.position.x + 3.0 + (bar.size.x - 6.0) * (marks.x if i == 0 else marks.y)
		draw_line(Vector2(x, bar.position.y), Vector2(x, bar.end.y), NorseStyle.SHADOW, 4.0)
		NorseStyle.draw_diamond(self, Vector2(x, bar.end.y + 1.0), 7.0, NorseStyle.GOLD_BRIGHT if _phase < i + 2 else NorseStyle.GOLD_DARK)


func _draw_poise(middle: float) -> void:
	var half := WIDTH * 0.24
	var down: bool = _boss.has_method(&"is_staggered") and _boss.is_staggered()
	draw_rect(Rect2(middle - half - 2, POISE_Y - 2, half * 2 + 4, POISE + 4), Color(NorseStyle.SHADOW, 0.8))
	var tone := POISE_COLOR
	if down:
		tone = POISE_COLOR.lerp(Color.WHITE, 0.5 + 0.5 * sin(_age * 14.0))
	draw_rect(Rect2(middle - half * _poise, POISE_Y, half * 2 * _poise, POISE), tone)


func _shade(shape: PackedVector2Array, bar: Rect2, tone: Color) -> void:
	var colors := PackedColorArray()
	var deep := ICE_DEEP if _phase < 3 else Color(0.24, 0.12, 0.50)
	for point in shape:
		colors.append(tone.lightened(0.2).lerp(deep, (point.y - bar.position.y) / bar.size.y))
	draw_polygon(shape, colors)


## Hai đầu vát nhọn như lưỡi giáo; ratio cắt từ bên phải.
func _blade(box: Rect2, ratio: float) -> PackedVector2Array:
	var tip := box.size.y * 0.5
	var right := box.position.x + box.size.x * ratio
	var cut := minf(tip, maxf(right - box.position.x - tip, 0.0))
	var y := box.position.y
	return [Vector2(box.position.x, y + tip), Vector2(box.position.x + tip, y), Vector2(maxf(right - cut, box.position.x + tip), y),
		Vector2(maxf(right, box.position.x + tip + 0.5), y + tip), Vector2(maxf(right - cut, box.position.x + tip), y + box.size.y), Vector2(box.position.x + tip, y + box.size.y)]
