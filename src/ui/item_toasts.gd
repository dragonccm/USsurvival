class_name ItemToasts
extends Control
## Dòng "+3 Gỗ" ở mép phải khi vừa có thêm đồ. Nhặt dồn dập thì cộng vào dòng đang hiện.

const ROW := 46.0
const WIDTH := 380.0
const ICON := 15.0
const HOLD := 3.0
const FADE := 0.5
const SLIDE := 0.22
const PULSE := 0.25
const ROWS_MAX := 6

var player: Player

var _rows: Array[Dictionary] = [] ## {id, count, age, pulse, shift}: dòng mới nằm dưới cùng


func _ready() -> void:
	custom_minimum_size = Vector2(WIDTH, ROW * ROWS_MAX)
	Events.item_gained.connect(push)


func push(id: StringName, count: int) -> void:
	for row in _rows:
		if row.id == id and row.age < HOLD:
			row.count += count
			row.age = minf(row.age, SLIDE)
			row.pulse = PULSE
			return
	if _rows.size() == ROWS_MAX:
		_rows.pop_front()
	_rows.append({"id": id, "count": count, "age": 0.0, "pulse": PULSE, "shift": 0.0})


func texts() -> Array[String]:
	var out: Array[String] = []
	for row in _rows:
		out.append(_text_of(row))
	return out


func _process(delta: float) -> void:
	if _rows.is_empty() or get_tree().paused:
		return
	for i in range(_rows.size() - 1, -1, -1):
		var row := _rows[i]
		row.age += delta
		row.pulse = maxf(row.pulse - delta, 0.0)
		row.shift = move_toward(row.shift, 0.0, delta * ROW / SLIDE)
		if row.age > HOLD + FADE:
			_rows.remove_at(i)
			for k in i: # dòng cũ hơn ở phía trên trượt xuống lấp chỗ
				_rows[k].shift -= ROW
	queue_redraw()


func _text_of(row: Dictionary) -> String:
	return "+%d %s" % [row.count, ItemCatalog.name_of(row.id)]


func _draw() -> void:
	for i in _rows.size():
		var row := _rows[i]
		var enter := ease(clampf(row.age / SLIDE, 0.0, 1.0), 0.3)
		var alpha := enter * (1.0 - smoothstep(HOLD, HOLD + FADE, row.age))
		var y: float = size.y - ROW * (_rows.size() - i) + row.shift
		_draw_row(row, Rect2((1.0 - enter) * 60.0, y, size.x, ROW - 6.0), alpha)


func _draw_row(row: Dictionary, box: Rect2, alpha: float) -> void:
	var pop: float = row.pulse / PULSE
	var ink := Color(NorseStyle.SHADOW, 0.62 * alpha)
	var clear := Color(NorseStyle.SHADOW, 0.0)
	draw_polygon([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)], [clear, ink, ink, clear])
	draw_line(Vector2(box.end.x, box.position.y), box.end, Color(NorseStyle.GOLD.lerp(NorseStyle.GOLD_BRIGHT, pop), alpha), 3.0)
	var text := _text_of(row)
	var font := NorseStyle.BODY_FONT
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var at := Vector2(box.end.x - 58.0 - wide, box.get_center().y + 8.0)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 5, Color(NorseStyle.SHADOW, alpha))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(NorseStyle.BONE.lerp(NorseStyle.GOLD_BRIGHT, pop), alpha))
	var tint := SatchelPanel.tint_of(row.id)
	NorseIcons.draw(self, SatchelPanel.icon_of(row.id), Vector2(box.end.x - 30.0, box.get_center().y), ICON * (1.0 + 0.3 * pop), Color(tint, alpha))
