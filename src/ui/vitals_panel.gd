class_name VitalsPanel
extends Control
## Góc trái dưới: huy hiệu khiên có nút triquetra và ba thanh máu, thể lực, aether.

const HEIGHT := 120.0
const HUB := Vector2(56, 60)
const HUB_RADIUS := 48.0
const BARS := [
	{"key": "health", "at": Vector2(92, 22), "size": Vector2(380, 26), "color": Color(0.56, 0.13, 0.1)},
	{"key": "stamina", "at": Vector2(100, 55), "size": Vector2(310, 18), "color": Color(0.55, 0.5, 0.2)},
	{"key": "aether", "at": Vector2(92, 80), "size": Vector2(250, 16), "color": Color(0.24, 0.44, 0.56)},
]

var player: Player:
	set(value):
		player = value
		player.state.refused.connect(func(stat: StringName) -> void: _bars[stat].flash())

var _bars: Dictionary[String, StatBar] = {}
var _health_text: Label


func _ready() -> void:
	custom_minimum_size = Vector2(480, HEIGHT)
	for spec: Dictionary in BARS:
		var bar := StatBar.new()
		bar.position = spec.at
		bar.size = spec.size
		bar.color = spec.color
		bar.show_behind_parent = true # huy hiệu đè lên gốc thanh
		add_child(bar)
		_bars[spec.key] = bar
	_health_text = NorseStyle.label(20, NorseStyle.BONE)
	_health_text.position = Vector2(114, 19)
	add_child(_health_text)


func _process(_delta: float) -> void:
	if player == null:
		return
	var s := player.state
	_bars["health"].set_ratio(s.health / s.max_health())
	_bars["health"].overlay = s.ward / s.max_health()
	_bars["stamina"].set_ratio(s.stamina / s.max_stamina())
	_bars["aether"].set_ratio(s.aether / s.max_aether())
	_bars["stamina"].warning = s.exhausted
	_health_text.text = "%d / %d" % [mini(ceili(s.health), roundi(s.max_health())), roundi(s.max_health())]
	if s.ward > 0.0:
		_health_text.text += "   +%d" % ceili(s.ward)


func _draw() -> void:
	draw_circle(HUB, HUB_RADIUS + 3, NorseStyle.SHADOW)
	draw_circle(HUB, HUB_RADIUS, NorseStyle.IRON_EDGE.darkened(0.45))
	draw_circle(HUB, HUB_RADIUS - 9, NorseStyle.IRON)
	draw_arc(HUB, HUB_RADIUS - 1, 0, TAU, 64, NorseStyle.GOLD, 2.0, true)
	draw_arc(HUB, HUB_RADIUS - 9, 0, TAU, 64, NorseStyle.GOLD_DARK, 2.0, true)
	for i in 8:
		draw_circle(HUB + Vector2.from_angle(TAU * i / 8.0) * (HUB_RADIUS - 5), 2.2, NorseStyle.GOLD)
	_draw_triquetra(HUB + Vector2(0, 3), 9.6)


## Nút ba thuỳ khép kín. Vẽ cả sợi trước, rồi vẽ lại ba đoạn nằm trên kèm viền tối để thấy chỗ đan.
func _draw_triquetra(center: Vector2, unit: float) -> void:
	_draw_strand(center, unit, 0.0, TAU, 72)
	for i in 3:
		var crossing := PI / 2.0 + TAU * i / 3.0
		_draw_strand(center, unit, crossing - 0.3, crossing + 0.3, 8)


func _draw_strand(center: Vector2, unit: float, from: float, to: float, steps: int) -> void:
	var points := PackedVector2Array()
	for i in steps + 1:
		var t := lerpf(from, to, float(i) / steps)
		points.append(center + Vector2(sin(t) + 2.0 * sin(2.0 * t), -cos(t) + 2.0 * cos(2.0 * t)) * unit)
	draw_polyline(points, NorseStyle.IRON, 9.0, true)
	draw_polyline(points, NorseStyle.GOLD, 4.2, true)
