class_name InteractPrompt
extends MarginContainer
## Lời nhắc tương tác ở giữa phía dưới; nghe Events.interact_focus_changed.

const FADE := 0.14

var _text: Label
var _fade: Tween


func _init() -> void:
	modulate.a = 0.0
	for side: String in ["left", "right"]:
		add_theme_constant_override("margin_" + side, 24)
	for side: String in ["top", "bottom"]:
		add_theme_constant_override("margin_" + side, 14)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.add_child(KeyCap.new("E", 24))
	_text = NorseStyle.label(25, NorseStyle.BONE)
	row.add_child(_text)
	add_child(row)
	Events.interact_focus_changed.connect(_on_focus_changed)
	resized.connect(queue_redraw)


func _draw() -> void:
	NorseStyle.draw_plate(self, Rect2(Vector2.ZERO, size), 0.9)


func _on_focus_changed(prompt: String) -> void:
	if prompt != "":
		_text.text = prompt
		reset_size()
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", 0.0 if prompt == "" else 1.0, FADE)
