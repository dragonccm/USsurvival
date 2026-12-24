class_name DeathScreen
extends Control
## Màn tối dần khi gục ngã; tự tan khi người chơi sống lại.

const DELAY := 0.7 ## để thấy cú ngã trước
const FADE_IN := 1.4
const FADE_OUT := 0.7

var player: Player

var _open := false
var _tween: Tween


func _ready() -> void:
	modulate.a = 0.0
	visible = false
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.012, 0.014, 0.78)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 20)
	add_child(column)
	column.add_child(_line("Valhalla chưa gọi tên bạn", 64, NorseStyle.GOLD_BRIGHT, NorseStyle.TITLE_FONT))
	var braid := Control.new()
	braid.custom_minimum_size = Vector2(700, 26)
	braid.draw.connect(func() -> void:
		NorseStyle.draw_braid(braid, braid.size * 0.5, 240, 8.0, NorseStyle.GOLD))
	column.add_child(braid)
	column.add_child(_line("Bếp lửa trại đang dẫn bạn quay về", 26, NorseStyle.BONE.darkened(0.1), NorseStyle.BODY_FONT))
	column.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	column.grow_horizontal = Control.GROW_DIRECTION_BOTH
	column.grow_vertical = Control.GROW_DIRECTION_BOTH
	Events.player_died.connect(_on_player_died)


func _process(_delta: float) -> void:
	if _open and player.is_alive():
		_open = false
		_fade(0.0, FADE_OUT, 0.0)
		_tween.tween_callback(hide)


func _on_player_died(who: Node3D) -> void:
	if who == player:
		_open = true
		visible = true
		_fade(1.0, FADE_IN, DELAY)


func _fade(to: float, time: float, delay: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", to, time).set_delay(delay)


static func _line(text: String, font_size: int, color: Color, font: Font) -> Label:
	var label := NorseStyle.label(font_size, color, font)
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label
