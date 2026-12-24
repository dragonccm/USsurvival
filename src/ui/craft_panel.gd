class_name CraftPanel
extends Control
## Bảng chế tạo (phím C hoặc E ở trạm): chọn nhóm, xem giá, xếp mẻ và lấy đồ đã xong.

const SIZE := Vector2(1120, 620)
const PAD := 30.0
const TAB := Vector2(172, 44)
const ROW := 48.0
const SIDE := 170.0
const LIST := 430.0
const REDRAW := 0.12
const GOOD := Color(0.48, 0.86, 0.50)
const BAD := Color(0.95, 0.42, 0.32)
const DIM := Color(0.10, 0.11, 0.13, 0.82)
const HOT := Color(0.42, 0.30, 0.12, 0.85)
const HOVER := Color(0.25, 0.22, 0.16, 0.9)

var player: Player
var main: Node ## Main: crafting, state, building
var _crafting: Crafting
var _category := 0
var _picked: Dictionary[StringName, StringName] = {}
var _open := false
var _hover := -1
var _tab_hover := -1
var _action_hover := ""
var _wait := 0.0
var _notice := ""
var _notice_wait := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Events.station_opened.connect(_on_station_opened)


func bind(value: Player, owner: Node) -> void:
	player = value
	main = owner
	_crafting = main.crafting if main else null
	if _crafting:
		_crafting.changed.connect(queue_redraw)
	if player:
		player.state.satchel_changed.connect(queue_redraw)


func is_open() -> bool:
	return _open


func open() -> void:
	if _open or player == null or not player.is_alive():
		return
	_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	_hover = -1
	_action_hover = ""
	queue_redraw()


func close() -> void:
	if not _open:
		return
	_open = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	queue_redraw()


func _on_station_opened(kind: StringName) -> void:
	if player == null or not player.is_alive():
		return
	# Mở thẳng nhóm hợp với trạm, đỡ phải lật tay.
	match kind:
		&"hearth", &"cauldron":
			_pick_category(RecipeCatalog.CATEGORIES.find(&"food" if kind == &"hearth" else &"potions"))
		&"forge":
			_pick_category(RecipeCatalog.CATEGORIES.find(&"weapons"))
		&"tannery":
			_pick_category(RecipeCatalog.CATEGORIES.find(&"gear"))
		&"workbench":
			_pick_category(RecipeCatalog.CATEGORIES.find(&"tools"))
		_:
			pass
	open()


func _input(event: InputEvent) -> void:
	if player == null or get_tree().paused and not _open:
		return
	if event.is_echo():
		return
	if not _open:
		if event.is_action_pressed(&"craft") and not get_tree().paused and player.is_alive() and main != null and not main.building.active:
			open()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"craft"):
		close()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		_update_hover((event as InputEventMouseMotion).position)
		return
	if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_click((event as InputEventMouseButton).position)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and (event as InputEventKey).pressed:
		var key := (event as InputEventKey).physical_keycode
		var recipes := _recipes()
		if key == KEY_ENTER or key == KEY_KP_ENTER or key == KEY_SPACE:
			_make_picked()
			get_viewport().set_input_as_handled()
		elif key == KEY_UP or key == KEY_DOWN:
			if not recipes.is_empty():
				var at := _picked_index(recipes)
				at = wrapi(at + (1 if key == KEY_DOWN else -1), 0, recipes.size())
				_pick(recipes[at].id)
				get_viewport().set_input_as_handled()
		elif key >= KEY_1 and key <= KEY_6:
			_pick_category(key - KEY_1)
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not _open:
		return
	if player == null or not player.is_alive():
		close()
		return
	_wait -= delta
	_notice_wait = maxf(_notice_wait - delta, 0.0)
	if _wait <= 0.0:
		_wait = REDRAW
		queue_redraw()


func _pick_category(index: int) -> void:
	if index < 0 or index >= RecipeCatalog.CATEGORIES.size():
		return
	_category = index
	_hover = -1


func _pick(id: StringName) -> void:
	_picked[RecipeCatalog.CATEGORIES[_category]] = id
	_action_hover = ""


func _recipes() -> Array[RecipeDef]:
	var cat := RecipeCatalog.CATEGORIES[_category]
	var out: Array[RecipeDef] = []
	for id in RecipeCatalog.ORDER:
		var recipe := RecipeCatalog.find(id)
		if recipe and recipe.category == cat:
			out.append(recipe)
	return out


func _picked_index(recipes: Array[RecipeDef]) -> int:
	var saved: StringName = _picked.get(RecipeCatalog.CATEGORIES[_category], &"")
	for i in recipes.size():
		if recipes[i].id == saved:
			return i
	return 0


func _picked_recipe() -> RecipeDef:
	var recipes := _recipes()
	if recipes.is_empty():
		return null
	return recipes[_picked_index(recipes)]


func _board() -> Rect2:
	return Rect2((size - SIZE) * 0.5, SIZE)


func _tab_rect(i: int) -> Rect2:
	var at := _board().position + Vector2(PAD, 96.0 + i * (TAB.y + 8.0))
	return Rect2(at, TAB)


func _row_rect(i: int) -> Rect2:
	var at := _board().position + Vector2(PAD + TAB.x + 24.0, 122.0 + i * (ROW + 5.0))
	return Rect2(at, Vector2(LIST, ROW))


func _craft_rect() -> Rect2:
	return Rect2(_board().end - Vector2(248.0, 96.0), Vector2(210, 50))


func _collect_rect() -> Rect2:
	return Rect2(_board().end - Vector2(248.0, 160.0), Vector2(210, 42))


func _update_hover(pos: Vector2) -> void:
	var next_row := -1
	var recipes := _recipes()
	for i in recipes.size():
		if _row_rect(i).has_point(pos):
			next_row = i
			if _picked_index(recipes) != i:
				_pick(recipes[i].id)
			break
	var next_tab := -1
	for i in RecipeCatalog.CATEGORIES.size():
		if _tab_rect(i).has_point(pos):
			next_tab = i
			break
	var next_action := ""
	if _can_collect() and _collect_rect().has_point(pos):
		next_action = "collect"
	elif _craft_rect().has_point(pos):
		next_action = "craft"
	if next_row != _hover or next_tab != _tab_hover or next_action != _action_hover:
		_hover = next_row
		_tab_hover = next_tab
		_action_hover = next_action
		queue_redraw()


func _click(pos: Vector2) -> void:
	for i in RecipeCatalog.CATEGORIES.size():
		if _tab_rect(i).has_point(pos):
			_pick_category(i)
			return
	var recipes := _recipes()
	for i in recipes.size():
		if _row_rect(i).has_point(pos):
			_pick(recipes[i].id)
			return
	if _can_collect() and _collect_rect().has_point(pos):
		_collect_all()
		return
	if _craft_rect().has_point(pos):
		_make_picked()


func _make_picked() -> void:
	var recipe := _picked_recipe()
	if recipe == null or _crafting == null:
		return
	if _crafting.hand == recipe:
		_say("Đang làm %s (%d%%)" % [RecipeCatalog.output_name(recipe.output).to_lower(), roundi(_crafting.hand_progress * 100.0)])
		return
	var refusal := _crafting.start(recipe)
	if refusal != "":
		_say(refusal)
	else:
		_say("Đã xếp mẻ %s" % RecipeCatalog.output_name(recipe.output).to_lower() if RecipeCatalog.is_slow(recipe)
			else "Đang làm %s" % RecipeCatalog.output_name(recipe.output).to_lower())


func _collect_all() -> void:
	if _crafting == null or main == null or main.building == null:
		return
	var got := false
	var kinds: Array[StringName] = []
	for kind in _crafting.stations_near():
		var station: Node3D = _crafting.station_near(kind)
		if station and _crafting.collect(station):
			got = true
			kinds.append(kind)
	if got:
		_say("Đã lấy đồ chín ở %s" % RecipeCatalog.STATION_NAMES[kinds[0]].to_lower())
	else:
		_say("Chưa có món nào chín")


func _can_collect() -> bool:
	if _crafting == null:
		return false
	for kind in _crafting.stations_near():
		var station: Node3D = _crafting.station_near(kind)
		if station and not _crafting.done_at(station).is_empty():
			return true
	return false


func _say(text: String) -> void:
	_notice = text
	_notice_wait = 2.0
	queue_redraw()


func _draw() -> void:
	if not _open or player == null:
		return
	var board := _board()
	NorseStyle.draw_plate(self, board, 0.95)
	var middle := board.position.x + board.size.x * 0.5
	draw_string_outline(NorseStyle.TITLE_FONT, Vector2(board.position.x, board.position.y + 50), "Bếp và bàn thợ",
		HORIZONTAL_ALIGNMENT_CENTER, board.size.x, 34, 6, NorseStyle.SHADOW)
	draw_string(NorseStyle.TITLE_FONT, Vector2(board.position.x, board.position.y + 50), "Bếp và bàn thợ",
		HORIZONTAL_ALIGNMENT_CENTER, board.size.x, 34, NorseStyle.GOLD_BRIGHT)
	NorseStyle.draw_braid(self, Vector2(middle, board.position.y + 72), 150, 6.0, NorseStyle.GOLD)
	_draw_tabs()
	_draw_list()
	_draw_detail()
	_draw_footer()


func _draw_tabs() -> void:
	for i in RecipeCatalog.CATEGORIES.size():
		var box := _tab_rect(i)
		var on := i == _category
		draw_rect(box, HOT if on else (HOVER if i == _tab_hover else DIM))
		draw_rect(box, NorseStyle.GOLD_BRIGHT if on else NorseStyle.GOLD_DARK, false, 2.0 if on else 1.2)
		draw_string(NorseStyle.TITLE_FONT, box.position + Vector2(14, box.size.y * 0.5 + 8), str(i + 1),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 17, NorseStyle.GOLD if on else NorseStyle.GOLD_DARK)
		NorseStyle.draw_centered(self, box.get_center() + Vector2(14, 8), RecipeCatalog.CATEGORY_NAMES[RecipeCatalog.CATEGORIES[i]],
			21, NorseStyle.GOLD_BRIGHT if on else NorseStyle.BONE)


func _draw_list() -> void:
	var recipes := _recipes()
	if recipes.is_empty():
		NorseStyle.draw_centered(self, _board().get_center(), "Chưa có công thức", 22, NorseStyle.BONE.darkened(0.3))
		return
	var picked := _picked_index(recipes)
	for i in recipes.size():
		var recipe := recipes[i]
		var box := _row_rect(i)
		var on := i == picked
		draw_rect(box, HOT if on else (HOVER if i == _hover else DIM))
		draw_rect(box, NorseStyle.GOLD_BRIGHT if on else NorseStyle.GOLD_DARK, false, 2.0 if on else 1.0)
		var cell := Rect2(box.position + Vector2(8, 4), Vector2(box.size.y - 8, box.size.y - 8))
		draw_rect(cell, Color(0, 0, 0, 0.42))
		NorseIcons.draw(self, SatchelPanel.icon_of(recipe.output), cell.get_center(), cell.size.x * 0.34,
			SatchelPanel.tint_of(recipe.output))
		var can := _crafting != null and _crafting.refusal(recipe) == ""
		var name := RecipeCatalog.output_name(recipe.output)
		if recipe.count > 1:
			name += " ×%d" % recipe.count
		draw_string(NorseStyle.BODY_FONT, box.position + Vector2(58, 25), name, HORIZONTAL_ALIGNMENT_LEFT, LIST - 150, 21,
			NorseStyle.BONE if can else NorseStyle.BONE.darkened(0.35))
		var station := RecipeCatalog.STATION_NAMES[recipe.station]
		draw_string(NorseStyle.BODY_FONT, box.position + Vector2(58, 43), station, HORIZONTAL_ALIGNMENT_LEFT, LIST - 150, 15,
			NorseStyle.GOLD_DARK)
		if recipe.station != &"" and _crafting and _crafting.station_near(recipe.station) != null:
			draw_string(NorseStyle.BODY_FONT, box.position + Vector2(0, 29), "✓", HORIZONTAL_ALIGNMENT_RIGHT, box.size.x - 12, 18, GOOD)


func _draw_detail() -> void:
	var recipe := _picked_recipe()
	if recipe == null:
		return
	var board := _board()
	var left := board.position.x + PAD + TAB.x + 24.0 + LIST + 28.0
	var width := board.end.x - left - PAD
	var y := board.position.y + 104.0
	var cell := Rect2(left, y, 74, 74)
	draw_rect(cell, Color(0, 0, 0, 0.42))
	draw_rect(cell, NorseStyle.GOLD, false, 1.8)
	NorseIcons.draw(self, SatchelPanel.icon_of(recipe.output), cell.get_center(), cell.size.x * 0.34,
		SatchelPanel.tint_of(recipe.output))
	var title := RecipeCatalog.output_name(recipe.output)
	if recipe.count > 1:
		title += " ×%d" % recipe.count
	draw_string(NorseStyle.TITLE_FONT, Vector2(left + 88, y + 30), title, HORIZONTAL_ALIGNMENT_LEFT, width - 88, 27, NorseStyle.GOLD_BRIGHT)
	draw_multiline_string(NorseStyle.BODY_FONT, Vector2(left + 88, y + 54), RecipeCatalog.output_text(recipe.output),
		HORIZONTAL_ALIGNMENT_LEFT, width - 88, 15, 2, NorseStyle.BONE.darkened(0.18))
	y += 100.0
	draw_string(NorseStyle.TITLE_FONT, Vector2(left, y), "Vật liệu", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, NorseStyle.GOLD)
	y += 10.0
	for id: StringName in recipe.cost:
		y += 34.0
		var need: int = recipe.cost[id]
		var have: int = player.state.count_of(id)
		var item := ItemCatalog.find(id)
		var label := item.display_name if item else String(id)
		draw_string(NorseStyle.BODY_FONT, Vector2(left + 6, y), label, HORIZONTAL_ALIGNMENT_LEFT, width - 110, 19,
			NorseStyle.BONE if have >= need else BAD)
		draw_string(NorseStyle.BODY_FONT, Vector2(left, y), "%d / %d" % [have, need], HORIZONTAL_ALIGNMENT_RIGHT, width - 6, 19,
			GOOD if have >= need else BAD)
	y += 44.0
	var station_text := "Tay không" if recipe.station == &"" else RecipeCatalog.STATION_NAMES[recipe.station]
	draw_string(NorseStyle.BODY_FONT, Vector2(left, y), "Trạm: %s" % station_text, HORIZONTAL_ALIGNMENT_LEFT, width, 19, NorseStyle.BONE)
	y += 28.0
	var time := maxf(recipe.seconds, 0.05)
	draw_string(NorseStyle.BODY_FONT, Vector2(left, y),
		("Mẻ %s  ·  %.1f giây" % ["tự xong", time]) if RecipeCatalog.is_slow(recipe) else ("Làm tay  ·  %.1f giây" % time),
		HORIZONTAL_ALIGNMENT_LEFT, width, 18, NorseStyle.BONE.darkened(0.18))
	y += 34.0
	var refused := _crafting.refusal(recipe) if _crafting else "Chưa có hệ chế tạo"
	draw_multiline_string(NorseStyle.BODY_FONT, Vector2(left, y), refused if refused != "" else "Đủ đồ, bấm để làm",
		HORIZONTAL_ALIGNMENT_LEFT, width, 17, 2, BAD if refused != "" else GOOD)
	_draw_buttons()


func _draw_buttons() -> void:
	var craft := _craft_rect()
	var recipe := _picked_recipe()
	var refused := recipe == null or _crafting == null or _crafting.refusal(recipe) != ""
	var same := recipe != null and _crafting != null and _crafting.hand == recipe
	var hot := _action_hover == "craft"
	draw_rect(craft, HOT if not refused else DIM)
	draw_rect(craft, NorseStyle.GOLD_BRIGHT if hot and not refused else (NorseStyle.GOLD_DARK if refused else NorseStyle.GOLD), false, 2.0)
	var label := "Đang làm…" if same else ("Xếp mẻ" if recipe and RecipeCatalog.is_slow(recipe) else "Chế tạo")
	NorseStyle.draw_centered(self, craft.get_center() + Vector2(0, 7), label, 21,
		NorseStyle.GOLD_BRIGHT if not refused else NorseStyle.BONE.darkened(0.4))
	if _can_collect():
		var box := _collect_rect()
		draw_rect(box, HOVER if _action_hover == "collect" else DIM)
		draw_rect(box, NorseStyle.GOLD_BRIGHT if _action_hover == "collect" else NorseStyle.GOLD, false, 2.0)
		NorseStyle.draw_centered(self, box.get_center() + Vector2(0, 6), "Lấy đồ đã xong", 18, NorseStyle.GOLD_BRIGHT)


func _draw_footer() -> void:
	var board := _board()
	var y := board.end.y - 18.0
	if _notice_wait > 0.0 and _notice != "":
		NorseStyle.draw_centered(self, Vector2(board.position.x + board.size.x * 0.5, y), _notice, 18, NorseStyle.GOLD_BRIGHT)
	else:
		NorseStyle.draw_centered(self, Vector2(board.position.x + board.size.x * 0.5, y),
			"Chuột: chọn  ·  1–6: nhóm  ·  Enter: làm  ·  C hoặc Esc: đóng", 16, NorseStyle.BONE.darkened(0.32))
