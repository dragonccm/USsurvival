class_name SkyDial
extends Control
## Góc phải trên: vòm trời với mặt trời hoặc mặt trăng đang đi, kèm ngày, giờ và thời tiết.

const WEATHER_PATH := "res://data/weather/%s.tres"
const RADIUS := 58.0
const CENTER := Vector2(340, 78)
const PERIODS := [
	[4.0, "Đêm khuya"], [6.5, "Rạng đông"], [11.0, "Buổi sáng"], [13.0, "Giữa trưa"],
	[17.0, "Buổi chiều"], [19.5, "Hoàng hôn"], [24.0, "Đêm"],
]

var state: WorldState

var _shade: GradientTexture2D ## quầng tối mờ để chữ đọc được trên tán lá sáng
var _day: Label
var _clock: Label
var _weather: Label
var _shown_minute := -1
var _shown_weather := &""


func _ready() -> void:
	_shade = _soft_shade()
	custom_minimum_size = Vector2(420, 120)
	_day = _line(-4, 34, NorseStyle.GOLD_BRIGHT, NorseStyle.TITLE_FONT)
	_clock = _line(42, 23, NorseStyle.BONE, NorseStyle.BODY_FONT)
	_weather = _line(72, 21, NorseStyle.BONE.darkened(0.12), NorseStyle.BODY_FONT)


func _process(_delta: float) -> void:
	if state == null:
		return
	var minute := int(state.time_of_day * 60.0)
	if minute != _shown_minute:
		_shown_minute = minute
		_day.text = "Ngày %d" % state.day
		_clock.text = "%02d:%02d · %s" % [minute / 60, minute % 60, _period(state.time_of_day)]
		queue_redraw()
	if state.weather_id != _shown_weather:
		_shown_weather = state.weather_id
		_weather.text = _weather_name(state.weather_id)


func _draw() -> void:
	if state == null:
		return
	draw_texture_rect(_shade, Rect2(20, -50, 440, 210), false)
	var hour := state.time_of_day
	var is_day := hour >= 6.0 and hour < 18.0
	var progress := fposmod(hour - 6.0, 12.0) / 12.0
	draw_arc(CENTER, RADIUS, PI, TAU, 48, NorseStyle.SHADOW, 7.0, true)
	draw_arc(CENTER, RADIUS, PI, TAU, 48, NorseStyle.GOLD_DARK, 3.0, true)
	for i in 7:
		var ray := Vector2.from_angle(PI + PI * i / 6.0)
		var inner := RADIUS - (11.0 if i % 3 == 0 else 7.0)
		draw_line(CENTER + ray * inner, CENTER + ray * (RADIUS - 3), NorseStyle.GOLD, 2.0, true)
	var body := CENTER + Vector2.from_angle(PI + PI * progress) * RADIUS
	draw_circle(body, 13, NorseStyle.SHADOW)
	if is_day:
		draw_circle(body, 9, Color(0.93, 0.74, 0.4))
		draw_arc(body, 11.5, 0, TAU, 24, NorseStyle.GOLD, 1.5, true)
	else:
		draw_circle(body, 9, Color(0.74, 0.8, 0.86))
		draw_circle(body + Vector2(4, -2.5), 7.5, NorseStyle.IRON)
	NorseStyle.draw_braid(self, CENTER + Vector2(0, 10), RADIUS + 14, 6.0, NorseStyle.GOLD)


func _line(y: float, font_size: int, color: Color, font: Font) -> Label:
	var l := NorseStyle.label(font_size, color, font)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.position = Vector2(0, y)
	l.size = Vector2(CENTER.x - RADIUS - 26, 30)
	add_child(l)
	return l


static func _soft_shade() -> GradientTexture2D:
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(0.02, 0.03, 0.06, 0.5), Color(0.02, 0.03, 0.06, 0.36), Color(0.02, 0.03, 0.06, 0.0)])
	fade.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var texture := GradientTexture2D.new()
	texture.gradient = fade
	texture.width = 128
	texture.height = 64
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


static func _period(hour: float) -> String:
	for entry: Array in PERIODS:
		if hour < entry[0]:
			return entry[1]
	return PERIODS[-1][1]


static func _weather_name(id: StringName) -> String:
	var path := WEATHER_PATH % id
	if not ResourceLoader.exists(path):
		return String(id)
	return (load(path) as WeatherDef).display_name
