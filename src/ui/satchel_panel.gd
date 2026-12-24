class_name SatchelPanel
extends Control
## Túi đồ (phím Tab): chỉ để xem, game vẫn chạy và chuột vẫn điều khiển camera. Kèm dòng báo vật vừa nhặt.

const SIZE := Vector2(1120, 596)
const PAD := 34.0
const HEAD := 92.0
const ROW := 74.0
const BOX := 58.0
const EPIC := 118.0
const OPEN_TIME := 0.18
const TOAST_DOWN := 210.0 ## chừa vòm trời góc phải trên
const UNKNOWN := Color(0.17, 0.18, 0.20)

var player: Player: set = _set_player
var main: Node ## Main: harvest, building, arena, saga, state

var _board := Control.new()
var _toasts := ItemToasts.new()
var _open := false
var _tween: Tween


static func icon_of(id: StringName) -> StringName:
	var item := ItemCatalog.find(id)
	return item.icon if item else id


static func tint_of(id: StringName) -> Color:
	var item := ItemCatalog.find(id)
	if item:
		return item.color
	var food := FoodCatalog.find(id)
	return food.tint if food else NorseStyle.BONE


func _ready() -> void:
	add_child(_toasts)
	_toasts.mouse_filter = MOUSE_FILTER_IGNORE
	_toasts.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_MINSIZE, 0)
	_toasts.position.y += TOAST_DOWN
	add_child(_board)
	_board.mouse_filter = MOUSE_FILTER_IGNORE
	_board.custom_minimum_size = SIZE
	_board.set_anchors_and_offsets_preset(PRESET_CENTER)
	_board.pivot_offset = SIZE * 0.5
	_board.draw.connect(_draw_board)
	_board.hide()


func is_open() -> bool:
	return _open


func toggle() -> void:
	_open = not _open
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _open:
		if not _board.visible:
			_board.modulate.a = 0.0
			_board.scale = Vector2.ONE * 0.94
		_board.show()
		_board.queue_redraw()
	_tween.tween_property(_board, "modulate:a", 1.0 if _open else 0.0, OPEN_TIME)
	_tween.tween_property(_board, "scale", Vector2.ONE * (1.0 if _open else 0.96), OPEN_TIME)
	if not _open:
		_tween.chain().tween_callback(_board.hide)


## Nằm sâu hơn Hud trong cây nên nhận phím trước: Esc chỉ đóng túi, không mở menu tạm dừng.
func _input(event: InputEvent) -> void:
	if player == null or get_tree().paused or event.is_echo():
		return
	var closing := _open and event.is_action_pressed(&"pause")
	if closing or (event.is_action_pressed(&"satchel") and (_open or player.is_alive())):
		toggle()
		get_viewport().set_input_as_handled()


func _set_player(value: Player) -> void:
	player = value
	_toasts.player = value
	if value:
		value.state.satchel_changed.connect(_board.queue_redraw)


func _process(_delta: float) -> void:
	if _open and player and not player.is_alive():
		toggle()


func _draw_board() -> void:
	if player == null:
		return
	NorseStyle.draw_plate(_board, Rect2(Vector2.ZERO, SIZE), 0.94)
	var middle := SIZE.x * 0.5
	_board.draw_string_outline(NorseStyle.TITLE_FONT, Vector2(0, 52), "Túi hành trang", HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 36, 6, NorseStyle.SHADOW)
	_board.draw_string(NorseStyle.TITLE_FONT, Vector2(0, 52), "Túi hành trang", HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 36, NorseStyle.GOLD_BRIGHT)
	NorseStyle.draw_braid(_board, Vector2(middle, 74), 150, 6.0, NorseStyle.GOLD)
	var half := middle - PAD * 1.5
	_heading("Vật liệu", Vector2(PAD, HEAD + 14))
	_heading("Thức ăn", Vector2(middle + PAD * 0.5, HEAD + 14))
	var materials := ItemCatalog.ORDER.filter(func(id: StringName) -> bool: return not ItemCatalog.find(id).quest)
	for i in materials.size():
		var item := ItemCatalog.find(materials[i])
		_row(Rect2(PAD, HEAD + 28 + i * ROW, half, ROW), item.id, item.display_name, item.description, true)
	for i in FoodCatalog.ORDER.size():
		var food := FoodCatalog.find(FoodCatalog.ORDER[i])
		_row(Rect2(middle + PAD * 0.5, HEAD + 28 + i * ROW * 0.8, half, ROW * 0.8), food.id, food.display_name, _boons(food), false)
	_draw_epics(HEAD + 28 + 4 * ROW + 38)
	NorseStyle.draw_centered(_board, Vector2(middle, SIZE.y - 16), "Tab hoặc Esc để đóng", 17, NorseStyle.BONE.darkened(0.3))


func _heading(text: String, at: Vector2) -> void:
	_board.draw_string(NorseStyle.TITLE_FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, NorseStyle.GOLD)


func _row(box: Rect2, id: StringName, title: String, detail: String, wrap: bool) -> void:
	var count: int = player.state.count_of(id)
	var side := minf(BOX, box.size.y - 8.0)
	var cell := Rect2(box.position + Vector2(0, (box.size.y - side) * 0.5), Vector2(side, side))
	_cell(cell, id, count > 0)
	var x := cell.end.x + 16.0
	var wide := box.end.x - x
	var bright := 1.0 if count > 0 else 0.5
	var top := cell.position.y + (20.0 if wrap else 19.0)
	_board.draw_string(NorseStyle.BODY_FONT, Vector2(x, top), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Color(NorseStyle.BONE, bright))
	_board.draw_string(NorseStyle.BODY_FONT, Vector2(x, top), "×%d" % count, HORIZONTAL_ALIGNMENT_RIGHT, wide, 25, Color(NorseStyle.GOLD_BRIGHT, bright))
	_board.draw_multiline_string(NorseStyle.BODY_FONT, Vector2(x, top + 21), detail, HORIZONTAL_ALIGNMENT_LEFT, wide, 16, 2 if wrap else 1,
		Color(NorseStyle.BONE.darkened(0.22), bright))


func _cell(cell: Rect2, id: StringName, owned: bool) -> void:
	_board.draw_rect(cell, Color(0, 0, 0, 0.45))
	_board.draw_rect(cell, NorseStyle.GOLD if owned else NorseStyle.GOLD_DARK, false, 1.5)
	NorseIcons.draw(_board, icon_of(id), cell.get_center(), cell.size.x * 0.34, tint_of(id) if owned else UNKNOWN)


## Vật sử thi: chưa có thì chỉ thấy bóng của nó.
func _draw_epics(y: float) -> void:
	_heading("Vật sử thi", Vector2(PAD, y))
	var epics := ItemCatalog.ORDER.filter(func(id: StringName) -> bool: return ItemCatalog.find(id).quest)
	var wide := (SIZE.x - PAD * 2.0) / epics.size()
	for i in epics.size():
		var item := ItemCatalog.find(epics[i])
		var owned := player.state.count_of(item.id) > 0
		var at := Vector2(PAD + i * wide, y + 14)
		if owned: # quầng sáng mang màu của rune
			for k in 5:
				_board.draw_circle(at + Vector2(BOX, BOX) * 0.5, BOX * (0.55 + 0.11 * k), Color(item.color, 0.07))
		_cell(Rect2(at, Vector2(BOX, BOX)), item.id, owned)
		var x := at.x + BOX + 14.0
		var room := wide - BOX - 28.0
		_board.draw_string(NorseStyle.BODY_FONT, Vector2(x, at.y + 18), item.display_name if owned else "Chưa tìm thấy", HORIZONTAL_ALIGNMENT_LEFT, room, 20,
			item.color.lightened(0.25) if owned else Color(NorseStyle.BONE, 0.4))
		if owned:
			_board.draw_multiline_string(NorseStyle.BODY_FONT, Vector2(x, at.y + 38), item.description, HORIZONTAL_ALIGNMENT_LEFT, room, 15, 3, NorseStyle.BONE.darkened(0.22))


static func _boons(food: FoodDef) -> String:
	var parts: Array[String] = []
	for stat: Array in [["max_health", "máu"], ["max_stamina", "thể lực"], ["max_aether", "aether"]]:
		var amount: float = food.get(stat[0])
		if amount > 0.0:
			parts.append("+%d %s" % [roundi(amount), stat[1]])
	parts.append("%d phút" % roundi(food.duration / 60.0))
	return " · ".join(parts)
