class_name CompassStrip
extends Control
## Dải la bàn mảnh trên cùng: bốn hướng, nơi saga đang gọi và nhà. Mục tiêu ngoài tầm nhìn thì dạt về mép có mũi tên.

const WIDTH := 640.0
const SPAN := deg_to_rad(80.0) ## góc từ giữa dải ra tới mép
const LINE := 26.0
const TICKS := 24
const EDGE := 26.0 ## chỗ dành cho mũi tên ở mép
const LETTERS := {0: "Bắc", 6: "Tây", 12: "Nam", 18: "Đông"} ## đếm ngược chiều kim đồng hồ từ -Z
const HOME_COLOR := Color(1.0, 0.72, 0.42)
const HOME_HIDE := 22.0 ## m
const TEXT := 17
const REDRAW_YAW := 0.002

var player: Player
var targets: Array[Dictionary] = []: ## xem Saga.targets()
	set(value):
		targets = value
		_dirty = true
var home := Vector3.INF

var _dirty := true
var _yaw := INF
var _at := Vector3.INF
var _taken: Array[Vector2] = [] ## (trái, phải) các dòng chữ đã vẽ, để chữ không đè nhau


func _init() -> void:
	custom_minimum_size = Vector2(WIDTH, 84)
	mouse_filter = MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	if player == null or modulate.a <= 0.0:
		return
	var yaw := player.camera_rig.yaw
	if _dirty or absf(angle_difference(yaw, _yaw)) > REDRAW_YAW or player.global_position.distance_squared_to(_at) > 0.25:
		_dirty = false
		_yaw = yaw
		_at = player.global_position
		queue_redraw()


## Chỗ trên dải của một hướng nhìn; ngoài ±1 là khuất.
func place(yaw: float) -> float:
	return -angle_difference(_yaw, yaw) / SPAN


func _draw() -> void:
	if player == null or _yaw == INF:
		return
	var middle := WIDTH * 0.5
	var ink := Color(NorseStyle.SHADOW, 0.72)
	var clear := Color(NorseStyle.SHADOW, 0.0)
	for side: float in [-1.0, 1.0]: # nền tối tan dần ra hai đầu
		var far := middle + side * middle
		draw_polygon([Vector2(middle, 4), Vector2(far, 4), Vector2(far, LINE + 12), Vector2(middle, LINE + 12)], [ink, clear, clear, ink])
		draw_polygon([Vector2(middle, LINE), Vector2(far, LINE), Vector2(far, LINE + 2), Vector2(middle, LINE + 2)],
			[NorseStyle.GOLD, Color(NorseStyle.GOLD, 0), Color(NorseStyle.GOLD, 0), NorseStyle.GOLD])
	for i in TICKS:
		var x := place(TAU * i / TICKS)
		if absf(x) > 1.0:
			continue
		var fade := 1.0 - pow(absf(x), 3.0)
		var spot := middle + x * (middle - EDGE)
		if LETTERS.has(i):
			NorseStyle.draw_centered(self, Vector2(spot, LINE - 6), LETTERS[i], 17, Color(NorseStyle.BONE, fade), 4, Color(NorseStyle.SHADOW, fade * 0.8))
		else:
			draw_line(Vector2(spot, LINE - (9 if i % 3 == 0 else 5)), Vector2(spot, LINE), Color(NorseStyle.GOLD, 0.75 * fade), 1.5)
	draw_colored_polygon([Vector2(middle - 6, 2), Vector2(middle + 6, 2), Vector2(middle, 11)], NorseStyle.GOLD_BRIGHT)
	_taken.clear()
	for i in targets.size():
		var label: String = targets[i].label + " · " if i == 0 else ""
		_mark(targets[i].at, targets[i].color, label, 9.0 if i == 0 else 7.0, false)
	if home.is_finite() and _flat(home) > HOME_HIDE:
		_mark(home, HOME_COLOR, "", 7.0, true)


func _mark(at: Vector3, color: Color, label: String, radius: float, is_home: bool) -> void:
	var to := at - _at
	var x := clampf(place(atan2(-to.x, -to.z)), -1.0, 1.0)
	var middle := WIDTH * 0.5
	var spot := Vector2(middle + x * (middle - EDGE), LINE + 1.0)
	if is_home:
		_house(spot, radius, color)
	else:
		draw_circle(spot, radius + 6.0, Color(color, 0.16))
		NorseStyle.draw_diamond(self, spot, radius, color)
	if absf(x) >= 1.0:
		var out := signf(x)
		draw_colored_polygon([spot + Vector2(out * (radius + 5), -6), spot + Vector2(out * (radius + 13), 0), spot + Vector2(out * (radius + 5), 6)], color)
	var text := "%s%d m" % [label, roundi(_flat(at))]
	var half := NorseStyle.BODY_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT).x * 0.5
	var center := clampf(spot.x, half, WIDTH - half)
	var room := Vector2(center - half - 8.0, center + half + 8.0)
	if _taken.any(func(other: Vector2) -> bool: return room.x < other.y and room.y > other.x):
		return
	_taken.append(room)
	NorseStyle.draw_centered(self, Vector2(center, LINE + 32), text, TEXT, color.lightened(0.45), 5)


func _house(at: Vector2, r: float, color: Color) -> void:
	var shape := PackedVector2Array([Vector2(-r, 0), Vector2(0, -r * 1.15), Vector2(r, 0), Vector2(r * 0.7, 0), Vector2(r * 0.7, r), Vector2(-r * 0.7, r), Vector2(-r * 0.7, 0)])
	draw_set_transform(at)
	var rim := shape.duplicate()
	rim.append(shape[0])
	draw_polyline(rim, NorseStyle.SHADOW, 4.0, true)
	draw_colored_polygon(shape, color)
	draw_rect(Rect2(-r * 0.2, r * 0.35, r * 0.4, r * 0.65), NorseStyle.IRON)
	draw_set_transform(Vector2.ZERO)


func _flat(at: Vector3) -> float:
	return Vector2(at.x - _at.x, at.z - _at.z).length()
