class_name SatchelPanel
extends Control
## Túi đồ (phím Tab): chỉ để xem, game vẫn chạy và chuột vẫn điều khiển camera. Kèm dòng báo vật vừa nhặt.

signal toggled(on: bool)

const SIZE := Vector2(1780, 960)
const PAD := 36.0
const HEAD := 104.0
const MAT_W := 736.0
const SIDE_W := 450.0
const COL_GAP := 24.0
const SUB_GAP := 14.0
const ROW_GAP := 4.0
const ROW_M := 66.0
const ROW_S := 46.0
const CELL_M := 48.0
const CELL_S := 36.0
const BOX := 58.0
const EPIC_TOP := 132.0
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
	toggled.emit(_open)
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

	var wear_x := PAD + MAT_W + COL_GAP
	var food_x := wear_x + SIDE_W + COL_GAP
	var food_w := SIZE.x - PAD - food_x
	_heading("Vật liệu", Vector2(PAD, HEAD + 14))
	_heading("Đồ nghề & đồ mặc", Vector2(wear_x, HEAD + 14))
	_heading("Thức ăn", Vector2(food_x, HEAD + 14))
	var top := HEAD + 30.0
	var bottom := SIZE.y - EPIC_TOP - 22.0
	var mats := _materials()
	if not mats.is_empty():
		var cols := 2 if mats.size() > 1 else 1
		var per_col := ceili(float(mats.size()) / float(cols))
		var sub_w := (MAT_W - SUB_GAP * float(cols - 1)) / float(cols)
		var stride := minf(ROW_M, (bottom - top) / float(per_col))
		for i in mats.size():
			var box := Rect2(PAD + (i / per_col) * (sub_w + SUB_GAP), top + (i % per_col) * stride, sub_w, stride - ROW_GAP)
			_material_row(box, mats[i])
	var wear := ItemCatalog.TOOLS + ItemCatalog.GEAR
	if not wear.is_empty():
		var stride := minf(ROW_S, (bottom - top) / float(wear.size()))
		for i in wear.size():
			var item := ItemCatalog.find(wear[i])
			if item == null:
				continue
			_compact_row(Rect2(wear_x, top + i * stride, SIDE_W, stride - ROW_GAP), item.id, item.description)
	var foods := FoodCatalog.ORDER
	if not foods.is_empty():
		var stride := minf(ROW_S, (bottom - top) / float(foods.size()))
		for i in foods.size():
			var food := FoodCatalog.find(foods[i])
			if food == null:
				continue
			_compact_row(Rect2(food_x, top + i * stride, food_w, stride - ROW_GAP), food.id, _boons(food))
	_draw_epics(SIZE.y - EPIC_TOP)
	NorseStyle.draw_centered(_board, Vector2(middle, SIZE.y - 22), "Tab hoặc Esc để đóng", 17, NorseStyle.BONE.darkened(0.3))


static func _materials() -> Array[StringName]:
	var out: Array[StringName] = []
	for id in ItemCatalog.MATERIALS + ItemCatalog.AMMO:
		if ItemCatalog.find(id) != null:
			out.append(id)
	return out


func _heading(text: String, at: Vector2) -> void:
	_board.draw_string(NorseStyle.TITLE_FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, NorseStyle.GOLD)


func _material_row(box: Rect2, id: StringName) -> void:
	var item := ItemCatalog.find(id)
	if item == null:
		return
	var count: int = player.state.count_of(id)
	var side := minf(CELL_M, box.size.y)
	var cell := Rect2(box.position + Vector2(0, (box.size.y - side) * 0.5), Vector2(side, side))
	_cell(cell, id, count > 0)
	var x := cell.end.x + 10.0
	var wide := box.end.x - x
	var bright := 1.0 if count > 0 else 0.5
	var top := box.position.y
	_board.draw_string(NorseStyle.BODY_FONT, Vector2(x, top + 19), item.display_name, HORIZONTAL_ALIGNMENT_LEFT, wide - 52, 18,
		Color(NorseStyle.BONE, bright))
	_board.draw_string(NorseStyle.BODY_FONT, Vector2(x, top + 19), "×%d" % count, HORIZONTAL_ALIGNMENT_RIGHT, wide, 18,
		Color(NorseStyle.GOLD_BRIGHT, bright))
	_board.draw_multiline_string(NorseStyle.BODY_FONT, Vector2(x, top + 36), item.description, HORIZONTAL_ALIGNMENT_LEFT, wide, 12, 2,
		Color(NorseStyle.BONE.darkened(0.22), bright))


func _compact_row(box: Rect2, id: StringName, detail: String) -> void:
	var count := _shown_count(id)
	var side := minf(CELL_S, box.size.y)
	var cell := Rect2(box.position + Vector2(0, (box.size.y - side) * 0.5), Vector2(side, side))
	_cell(cell, id, count > 0)
	var x := cell.end.x + 9.0
	var wide := box.end.x - x
	var bright := 1.0 if count > 0 else 0.5
	var top := box.position.y
	var title := ItemCatalog.name_of(id)
	_board.draw_string(NorseStyle.BODY_FONT, Vector2(x, top + 17), _fit(NorseStyle.BODY_FONT, title, wide - 44, 17),
		HORIZONTAL_ALIGNMENT_LEFT, wide - 44, 17, Color(NorseStyle.BONE, bright))
	_board.draw_string(NorseStyle.BODY_FONT, Vector2(x, top + 17), "×%d" % count, HORIZONTAL_ALIGNMENT_RIGHT, wide, 16,
		Color(NorseStyle.GOLD_BRIGHT, bright))
	_board.draw_string(NorseStyle.BODY_FONT, Vector2(x, top + 33), _fit(NorseStyle.BODY_FONT, detail, wide, 12),
		HORIZONTAL_ALIGNMENT_LEFT, wide, 12, Color(NorseStyle.BONE.darkened(0.25), bright))


## Rìu khởi đầu luôn thuộc về người chơi dù không nằm trong túi.
func _shown_count(id: StringName) -> int:
	var count: int = player.state.count_of(id)
	return 1 if id == WeaponCatalog.BASE and count == 0 else count


func _cell(cell: Rect2, id: StringName, owned: bool) -> void:
	_board.draw_rect(cell, Color(0, 0, 0, 0.45))
	_board.draw_rect(cell, NorseStyle.GOLD if owned else NorseStyle.GOLD_DARK, false, 1.5)
	NorseIcons.draw(_board, icon_of(id), cell.get_center(), cell.size.x * 0.34, tint_of(id) if owned else UNKNOWN)


## Vật sử thi: chưa có thì chỉ thấy bóng của nó.
func _draw_epics(y: float) -> void:
	_heading("Vật sử thi", Vector2(PAD, y))
	var epics := ItemCatalog.ORDER.filter(func(id: StringName) -> bool: return ItemCatalog.find(id).quest)
	if epics.is_empty():
		return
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


## Cắt chữ một dòng theo bề rộng thật của font, thêm dấu ba chấm.
static func _fit(font: Font, text: String, width: float, font_size: int) -> String:
	if width <= 0.0 or font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= width:
		return text
	var cut := text
	while cut.length() > 1 and font.get_string_size(cut + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
		cut = cut.left(cut.length() - 1)
	return cut + "…"


static func _boons(food: FoodDef) -> String:
	var parts: Array[String] = []
	for stat: Array in [["max_health", "máu"], ["max_stamina", "thể lực"], ["max_aether", "aether"]]:
		var amount: float = food.get(stat[0])
		if amount > 0.0:
			parts.append("+%d %s" % [roundi(amount), stat[1]])
	parts.append("%d phút" % roundi(food.duration / 60.0))
	return " · ".join(parts)
