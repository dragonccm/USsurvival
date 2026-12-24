class_name BuffRow
extends Control
## Ngay trên thanh máu: ba món đang trong bụng với vòng thời gian, rồi tới các trạng thái.

const RADIUS := 21.0
const GAP := 50.0
const STATUS_AT := 200.0
const STATUS_GAP := 54.0
const HEIGHT := 62.0
const GOOD := Color(0.86, 0.74, 0.48)
const STATUS_TINT := {
	&"wet": Color(0.42, 0.64, 0.8), &"chilled": Color(0.66, 0.84, 0.94), &"burning": Color(0.92, 0.46, 0.2),
}

var player: Player

var _shown: Array = []


func _init() -> void:
	custom_minimum_size = Vector2(480, HEIGHT)


func _process(_delta: float) -> void:
	if player == null:
		return
	var now: Array = []
	for food in player.state.foods:
		now.append_array([food.def.id, ceili(food.left)])
	for def in player.state.status.defs():
		now.append_array([def.id, ceili(player.state.status.time_left(def.id))])
	if now != _shown:
		_shown = now
		queue_redraw()


func _draw() -> void:
	if player == null:
		return
	for i in PlayerState.FOOD_SLOTS:
		var at := Vector2(RADIUS + 4 + i * GAP, RADIUS + 4)
		if i < player.state.foods.size():
			_draw_food(player.state.foods[i], at)
		else:
			draw_circle(at, RADIUS - 4, Color(NorseStyle.IRON, 0.35))
			draw_arc(at, RADIUS - 4, 0, TAU, 32, Color(NorseStyle.GOLD_DARK, 0.55), 1.5, true)
	var x := STATUS_AT
	for def in player.state.status.defs():
		_draw_status(def, player.state.status.time_left(def.id), Vector2(x, RADIUS + 4))
		x += STATUS_GAP


func _draw_food(food: ActiveFood, at: Vector2) -> void:
	var fading := food.ratio() < ActiveFood.FADE_PART
	_draw_disc(at)
	draw_arc(at, RADIUS, -PI / 2.0, -PI / 2.0 + TAU * food.ratio(), 40,
		Color(0.78, 0.36, 0.22) if fading else NorseStyle.GOLD, 3.5, true)
	NorseIcons.draw(self, food.def.icon, at, RADIUS * 0.7, food.def.tint)
	if fading or food.ratio() < PlayerState.REFRESH_BELOW: # chỉ cần để ý khi sắp hết
		NorseStyle.draw_centered(self, at + Vector2(0, RADIUS + 13), _clock(food.left), 15, NorseStyle.BONE)


func _draw_status(def: EffectDef, left: float, at: Vector2) -> void:
	_draw_disc(at)
	draw_arc(at, RADIUS, 0, TAU, 40, Color(0.6, 0.26, 0.2) if def.harmful else NorseStyle.GOLD_DARK, 2.0, true)
	NorseIcons.draw(self, def.icon, at, RADIUS * 0.7, STATUS_TINT.get(def.icon, GOOD))
	NorseStyle.draw_centered(self, at + Vector2(0, RADIUS + 13), _clock(left), 15, NorseStyle.BONE)


func _draw_disc(at: Vector2) -> void:
	draw_circle(at, RADIUS + 3, NorseStyle.SHADOW)
	draw_circle(at, RADIUS - 1, NorseStyle.IRON)


static func _clock(seconds: float) -> String:
	var whole := ceili(seconds)
	return "%d:%02d" % [whole / 60, whole % 60]
