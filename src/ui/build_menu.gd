class_name BuildMenu
extends Control
## Bảng xây: dưới giữa là nhóm và mảnh, bên phải là giá, độ vững và phím. Chỉ hiện khi đang xây.

const TILE := 66.0
const GAP := 8.0
const PAD := 18.0
const TAB := Vector2(132, 34)
const STRIP_BOTTOM := 24.0
const CARD := Vector2(392, 452)
const CARD_MARGIN := Vector2(40, 40)
const FADE := 0.16
const ICONS := "res://assets/textures/pieces/%s.png"
const GOOD := Color(0.48, 0.86, 0.50)
const WEAK := Color(0.96, 0.74, 0.28)
const BAD := Color(0.95, 0.38, 0.28)
const KEYS := [
	["Chuột trái", "Đặt"], ["Chuột phải", "Gỡ mảnh"], ["Con lăn", "Xoay"], ["1 – 5", "Nhóm"],
	["R  F", "Đổi mảnh"], ["6", "Bám khít"], ["7  8", "Hạ, nâng nền"], ["B", "Thôi xây"],
]

var player: Player
var main: Node: ## Main: harvest, building, arena, saga, state
	set(value):
		main = value
		if main:
			_building = main.building
			_building.mode_changed.connect(_on_mode_changed)

var _building: Building
var _icons: Dictionary[StringName, Texture2D] = {}
var _shown: Array = [] ## số liệu của lần vẽ gần nhất
var _fade: Tween
var _title := NorseStyle.label(30, NorseStyle.GOLD_BRIGHT, NorseStyle.TITLE_FONT)
var _story := NorseStyle.label(18, NorseStyle.BONE)


func _ready() -> void:
	modulate.a = 0.0
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for id in PieceCatalog.ORDER:
		if ResourceLoader.exists(ICONS % id):
			_icons[id] = load(ICONS % id)
	_story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_story.max_lines_visible = 3
	for label: Label in [_title, _story]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(label)


func _on_mode_changed(on: bool) -> void:
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", 1.0 if on else 0.0, FADE)
	_shown = []


func _process(_delta: float) -> void:
	if _building == null or player == null or modulate.a <= 0.0:
		return
	var plan := _building.plan
	var now: Array = [_building.category, _building.selected().id, _building.removable_name(), _building.aim.snapping, size,
		roundi(_building.aim.lift * 100.0), plan.refusal if plan else "-", plan.support if plan else -1]
	for id in _building.selected().cost:
		now.append(player.state.count_of(id))
	if now != _shown:
		_shown = now
		_place_labels()
		queue_redraw()


func _place_labels() -> void:
	var corner := _card().position + Vector2(PAD + 4, PAD)
	var def := _building.selected()
	_title.text = def.display_name
	_title.position = corner
	_story.text = def.description
	_story.position = corner + Vector2(0, 46)
	_story.size = Vector2(CARD.x - PAD * 2 - 8, 76)


func _card() -> Rect2:
	return Rect2(size - CARD - CARD_MARGIN, CARD)


func _draw() -> void:
	if _building:
		NorseStyle.draw_diamond(self, size * 0.5, 4.0, NorseStyle.GOLD_BRIGHT)
		_draw_strip()
		_draw_card()


func _draw_strip() -> void:
	var ids := PieceCatalog.in_category(_building.category)
	var tabs := PieceCatalog.CATEGORIES.size()
	var width := maxf(tabs * TAB.x, 7 * (TILE + GAP) - GAP) + PAD * 2
	var plate := Rect2((size.x - width) * 0.5, size.y - STRIP_BOTTOM - TILE - TAB.y - PAD * 2 - 6, width, TILE + TAB.y + PAD * 2 + 6)
	NorseStyle.draw_plate(self, plate)
	var left := size.x * 0.5 - tabs * TAB.x * 0.5
	for i in tabs:
		var tab := Rect2(Vector2(left + i * TAB.x, plate.position.y + 9), TAB)
		var on := i == _building.category
		if on:
			draw_rect(tab.grow_individual(-3, 0, -3, -2), Color(0.42, 0.30, 0.12, 0.75))
			draw_rect(Rect2(tab.position + Vector2(3, TAB.y - 4), Vector2(TAB.x - 6, 2)), NorseStyle.GOLD_BRIGHT)
		_key(tab.position + Vector2(18, TAB.y * 0.5), str(i + 1))
		NorseStyle.draw_centered(self, tab.get_center() + Vector2(12, 7), PieceCatalog.CATEGORIES[i], 21,
			NorseStyle.GOLD_BRIGHT if on else NorseStyle.BONE)
	var x := (size.x - ids.size() * (TILE + GAP) + GAP) * 0.5
	for id in ids:
		_draw_tile(id, Rect2(x, plate.end.y - PAD - TILE, TILE, TILE))
		x += TILE + GAP


func _draw_tile(id: StringName, box: Rect2) -> void:
	var on := id == _building.selected().id
	var rich := player.state.can_afford(PieceCatalog.find(id).cost)
	draw_rect(box, Color(0.36, 0.27, 0.13, 0.9) if on else Color(0.16, 0.17, 0.19, 0.95))
	if _icons.has(id):
		draw_texture_rect(_icons[id], box.grow(-3), false, Color.WHITE if rich else Color(0.42, 0.42, 0.46))
	draw_rect(box, NorseStyle.GOLD_BRIGHT if on else NorseStyle.GOLD_DARK, false, 3.0 if on else 1.5)


func _draw_card() -> void:
	var card := _card()
	var def := _building.selected()
	NorseStyle.draw_plate(self, card, 0.94)
	var x := card.position.x + PAD + 4
	var y := card.position.y + 158
	for id in def.cost:
		var have := player.state.count_of(id)
		var enough := have >= def.cost[id]
		var item := ItemCatalog.find(id)
		NorseIcons.draw(self, item.icon, Vector2(x + 14, y - 7), 14, item.color)
		_text(Vector2(x + 38, y), item.display_name, 21, NorseStyle.BONE)
		var tally := "%d / %d" % [have, def.cost[id]]
		_text(Vector2(card.end.x - PAD - 6 - _width(tally, 21), y), tally, 21, GOOD if enough else BAD)
		y += 30
	y = card.position.y + 232
	_draw_support(Rect2(x, y, CARD.x - PAD * 2 - 8, 10))
	_draw_verdict(Vector2(x, y + 36))
	y += 58
	for i in KEYS.size():
		var at := Vector2(x + (i % 2) * 180, y + (i / 2) * 32 + 14)
		var wide := _cap(at, KEYS[i][0])
		var hint: String = KEYS[i][1]
		if i == 5:
			hint += ": bật" if _building.aim.snapping else ": tắt"
		_text(at + Vector2(wide + 7, 5), hint, 15, NorseStyle.BONE)


func _draw_support(bar: Rect2) -> void:
	var plan := _building.plan
	var strength := plan.support / float(Piece.FULL) if plan else 0.0
	var tint := BAD if strength < 0.2 else (WEAK if strength < 0.55 else GOOD)
	_text(bar.position - Vector2(0, 7), "Độ vững", 17, NorseStyle.GOLD)
	var share := "%d%%" % roundi(strength * 100.0) if plan else "–"
	_text(Vector2(bar.end.x - _width(share, 17), bar.position.y - 7), share, 17, tint)
	draw_rect(bar.grow(2), NorseStyle.SHADOW)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * strength, bar.size.y)), tint)
	draw_rect(bar, NorseStyle.GOLD_DARK, false, 1.0)


func _draw_verdict(at: Vector2) -> void:
	var plan := _building.plan
	var text := "Hãy ngắm vào mặt đất hoặc mảnh nhà"
	var tint := NorseStyle.BONE
	if plan:
		text = "Đặt được" if plan.is_ok() else plan.refusal
		tint = GOOD if plan.is_ok() else BAD
	elif _building.removable_name() != "":
		text = "Chuột phải để gỡ %s" % _building.removable_name().to_lower()
	_text(at, text, 19, tint)


func _cap(at: Vector2, caption: String) -> float:
	var width := _width(caption, 14) + 12
	draw_rect(Rect2(at.x, at.y - 11, width, 22), NorseStyle.IRON)
	draw_rect(Rect2(at.x, at.y - 11, width, 22), NorseStyle.GOLD_DARK, false, 1.0)
	_text(at + Vector2(6, 5), caption, 14, NorseStyle.GOLD_BRIGHT)
	return width


func _key(center: Vector2, key: String) -> void:
	draw_rect(Rect2(center - Vector2(10, 10), Vector2(20, 20)), NorseStyle.IRON)
	draw_rect(Rect2(center - Vector2(10, 10), Vector2(20, 20)), NorseStyle.GOLD_DARK, false, 1.0)
	NorseStyle.draw_centered(self, center + Vector2(0, 6), key, 16, NorseStyle.GOLD_BRIGHT, 0)


func _text(at: Vector2, text: String, font_size: int, color: Color) -> void:
	draw_string_outline(NorseStyle.BODY_FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, NorseStyle.SHADOW)
	draw_string(NorseStyle.BODY_FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


static func _width(text: String, font_size: int) -> float:
	return NorseStyle.BODY_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
