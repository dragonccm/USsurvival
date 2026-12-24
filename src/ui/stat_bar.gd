class_name StatBar
extends Control
## Thanh chỉ số hình lưỡi giáo. Phần vừa mất nán lại một vệt nhạt rồi mới rút, để thấy mình mất bao nhiêu.

const TRAIL_DELAY := 0.45
const TRAIL_RATE := 3.5
const BORDER := 4.0
const FLASH_TIME := 0.35
const OVERLAY_COLOR := Color(0.36, 0.78, 0.95)

var color := Color.WHITE
var warning := false: ## ví dụ kiệt sức
	set(value):
		if warning != value:
			warning = value
			queue_redraw()

var overlay := 0.0: ## lớp phủ, tính theo cùng thang với thanh (khiên rune trên máu)
	set(value):
		value = clampf(value, 0.0, 1.0)
		if not is_equal_approx(overlay, value):
			overlay = value
			queue_redraw()

var _flash := 0.0
var _ratio := 1.0
var _trail := 1.0
var _trail_wait := 0.0


func set_ratio(value: float) -> void:
	value = clampf(value, 0.0, 1.0)
	if value < _ratio - 0.004:
		_trail_wait = TRAIL_DELAY
	if not is_equal_approx(value, _ratio):
		_ratio = value
		queue_redraw()


## Nháy viền khi người chơi đòi nhiều hơn số đang có.
func flash() -> void:
	_flash = FLASH_TIME


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(_flash - delta, 0.0)
		queue_redraw()
	if _trail <= _ratio:
		_trail = _ratio
		return
	_trail_wait -= delta
	if _trail_wait <= 0.0:
		_trail = minf(move_toward(_trail, _ratio, 0.05 * delta), lerpf(_trail, _ratio, 1.0 - exp(-TRAIL_RATE * delta)))
		if _trail - _ratio < 0.002:
			_trail = _ratio
		queue_redraw()


func _draw() -> void:
	draw_colored_polygon(_blade(1.0, -2.0), NorseStyle.SHADOW)
	draw_colored_polygon(_blade(1.0, 0.0), NorseStyle.IRON_EDGE.darkened(0.35))
	draw_colored_polygon(_blade(1.0, BORDER), Color(0.025, 0.025, 0.03, 0.95))
	if _trail > _ratio:
		_fill(_trail, color.lerp(NorseStyle.BONE, 0.38))
	var tone := color.lerp(Color(0.3, 0.27, 0.24), 0.65) if warning else color
	if _ratio > 0.0:
		_fill(_ratio, tone)
	if overlay > 0.0:
		_fill(overlay, OVERLAY_COLOR, 0.72)
	for i in range(1, 4):
		var x := size.x * i / 4.0
		draw_line(Vector2(x, BORDER), Vector2(x, size.y - BORDER), Color(0, 0, 0, 0.4), 2.0)
	var rim := _blade(1.0, 1.0)
	rim.append(rim[0])
	var edge := Color(0.62, 0.25, 0.16) if warning else NorseStyle.GOLD_DARK.lightened(0.12)
	draw_polyline(rim, edge.lerp(Color(1.0, 0.5, 0.3), _flash / FLASH_TIME), 1.5 + 2.5 * _flash / FLASH_TIME, true)


## Sáng ở trên, tối ở dưới: đủ gợi khối mà không bóng loáng.
func _fill(ratio: float, tone: Color, opacity := 1.0) -> void:
	var shape := _blade(ratio, BORDER)
	var colors := PackedColorArray()
	for point in shape:
		colors.append(Color(tone.lightened(0.16).lerp(tone.darkened(0.5), point.y / size.y), opacity))
	draw_polygon(shape, colors)


func _blade(ratio: float, inset: float) -> PackedVector2Array:
	var left := inset
	var right := left + (size.x - inset * 2.0) * ratio
	var tip := minf(size.y * 0.5 - inset, (right - left))
	return [
		Vector2(left, inset), Vector2(right - tip, inset), Vector2(right, size.y * 0.5),
		Vector2(right - tip, size.y - inset), Vector2(left, size.y - inset),
	]
