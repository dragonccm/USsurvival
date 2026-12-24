class_name ActionBar
extends Control
## Dưới giữa: bốn tới sáu ô phép (phím 1–4, R và F cho phép học thêm) và dãy túi đồ ăn (phím 5–9).

const SPELL := 60.0
const SPELL_GAP := 9.0
const FOOD := 44.0
const FOOD_GAP := 7.0
const DIVIDE := 34.0
const HEIGHT := 78.0
const FLASH_TIME := 0.5
const SPELL_KEYS: Array[String] = ["1", "2", "3", "4", "R", "F"]
const NEW_TIME := 2.4 ## ô phép vừa học nháy sáng
const SPENT := Color(0.42, 0.43, 0.46)

var player: Player

var _shown: Array = [] ## số liệu của lần vẽ gần nhất: không đổi thì khỏi vẽ lại
var _counts: Array[int] = []
var _spells := 4
var _new_left := 0.0
var _flash: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]


func _init() -> void:
	_resize(4)


func _ready() -> void:
	Events.spell_learned.connect(func(_spell: SpellDef) -> void: _new_left = NEW_TIME)


## Nở đều sang hai bên vì neo ở giữa màn hình.
func _resize(spells: int) -> void:
	_spells = spells
	custom_minimum_size = Vector2(spells * SPELL + (spells - 1) * SPELL_GAP + DIVIDE + 5 * FOOD + 4 * FOOD_GAP, HEIGHT)


func _process(delta: float) -> void:
	if player == null:
		return
	if player.caster.slots.size() != _spells:
		_resize(player.caster.slots.size())
	_new_left = maxf(_new_left - delta, 0.0)
	var now: Array = [player.caster.is_casting(), player.state.foods.size(), _new_left]
	for i in player.caster.slots.size():
		now.append(roundi(player.caster.cooldown_left(i) * 60.0))
		now.append(player.state.aether >= player.caster.slots[i].aether_cost)
	var counts: Array[int] = []
	for i in player.state.belt.size():
		var id := player.state.belt[i]
		counts.append(player.state.satchel.get(id, 0))
		if not _counts.is_empty() and counts[i] > _counts[i]:
			_flash[i] = FLASH_TIME # vừa nhặt được
		_flash[i] = maxf(_flash[i] - delta, 0.0)
		now.append_array([counts[i], _flash[i], player.state.eat_refusal(id) == ""])
	_counts = counts
	if now != _shown:
		_shown = now
		queue_redraw()


func _draw() -> void:
	if player == null:
		return
	var x := 0.0
	for i in player.caster.slots.size():
		_draw_spell(i, Rect2(x, HEIGHT - 12 - SPELL, SPELL, SPELL))
		x += SPELL + SPELL_GAP
	x += DIVIDE - SPELL_GAP
	for i in player.state.belt.size():
		_draw_food(i, Rect2(x, HEIGHT - 12 - FOOD, FOOD, FOOD))
		x += FOOD + FOOD_GAP


func _draw_spell(slot: int, box: Rect2) -> void:
	var spell: SpellDef = player.caster.slots[slot]
	var affordable := player.state.aether >= spell.aether_cost
	var left: float = player.caster.cooldown_left(slot)
	_draw_box(box, 0.88, NorseStyle.GOLD if affordable and left <= 0.0 else NorseStyle.GOLD_DARK)
	var icon := spell.icon if spell.icon != &"" else spell.behavior
	NorseIcons.draw(self, icon, box.get_center() - Vector2(0, 3), SPELL * 0.31, spell.color if affordable else SPENT)
	if left > 0.0:
		_draw_sweep(box.grow(-3), clampf(left / maxf(spell.cooldown, 0.01), 0.0, 1.0))
		_text(box.get_center() + Vector2(0, 8), "%d" % ceili(left) if left >= 1.0 else "%.1f" % left, 24, NorseStyle.BONE)
	# Giá aether ở góc phải dưới; đỏ khi thiếu.
	_text(Vector2(box.end.x - 13, box.end.y - 6), "%d" % roundi(spell.aether_cost), 16,
		Color(0.56, 0.78, 0.92) if affordable else Color(0.86, 0.36, 0.28))
	if _new_left > 0.0 and slot == player.caster.slots.size() - 1:
		var pulse := (0.5 + 0.5 * sin(_new_left * 9.0)) * minf(_new_left, 1.0)
		draw_rect(box.grow(4.0 + 3.0 * pulse), Color(spell.color, 0.9 * pulse), false, 3.0)
	_draw_key(box, SPELL_KEYS[slot])


func _draw_food(index: int, box: Rect2) -> void:
	var id := player.state.belt[index]
	var count: int = player.state.satchel.get(id, 0)
	var ready := player.state.eat_refusal(id) == ""
	var flash := _flash[index] / FLASH_TIME
	_draw_box(box, 0.8 if count > 0 else 0.45, NorseStyle.GOLD_DARK.lerp(NorseStyle.GOLD_BRIGHT, flash))
	var tint := FoodCatalog.find(id).tint
	if count > 0:
		NorseIcons.draw(self, id, box.get_center() - Vector2(0, 2), FOOD * (0.35 + 0.08 * flash), tint if ready else tint.lerp(SPENT, 0.6))
		_text(Vector2(box.end.x - 9, box.end.y - 5), str(count), 17, NorseStyle.BONE)
	else:
		NorseIcons.draw(self, id, box.get_center() - Vector2(0, 2), FOOD * 0.28, Color(0.2, 0.2, 0.21))
	_draw_key(box, str(index + 5))


func _draw_box(box: Rect2, opacity: float, rim: Color) -> void:
	draw_rect(box.grow(2), Color(NorseStyle.SHADOW, 0.6 * opacity))
	draw_texture_rect(NorseStyle.iron_texture(), box, true, Color(1, 1, 1, opacity))
	draw_rect(box.grow(-1), Color(rim, opacity), false, 1.5)


## Phím gắn như đinh ở mép dưới ô.
func _draw_key(box: Rect2, key: String) -> void:
	var at := Vector2(box.get_center().x, box.end.y + 2)
	draw_rect(Rect2(at - Vector2(9, 9), Vector2(18, 18)), NorseStyle.IRON)
	draw_rect(Rect2(at - Vector2(9, 9), Vector2(18, 18)), NorseStyle.GOLD_DARK, false, 1.0)
	_text(at + Vector2(0, 6), key, 15, NorseStyle.GOLD_BRIGHT, 0)


## Phần chưa hồi là một múi tối quét ngược chiều kim đồng hồ, cắt theo ô vuông.
func _draw_sweep(box: Rect2, ratio: float) -> void:
	var center := box.get_center()
	var points := PackedVector2Array([center])
	var from := -PI / 2.0 + TAU * (1.0 - ratio)
	var steps := maxi(ceili(ratio * 32.0), 2)
	for i in steps + 1:
		var ray := Vector2.from_angle(lerpf(from, PI * 1.5, float(i) / steps))
		points.append(center + ray * (box.size.x * 0.5 / maxf(absf(ray.x), absf(ray.y))))
	if ratio >= 0.999:
		draw_rect(box, Color(0.01, 0.01, 0.015, 0.72))
	else:
		draw_colored_polygon(points, Color(0.01, 0.01, 0.015, 0.72))


func _text(baseline: Vector2, text: String, font_size: int, color: Color, outline := 5) -> void:
	NorseStyle.draw_centered(self, baseline, text, font_size, color, outline)
