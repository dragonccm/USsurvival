class_name KeyCap
extends Label
## Phím bấm vẽ như đinh sắt vuông viền vàng.

func _init(caption: String, font_size := 20) -> void:
	text = caption
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	custom_minimum_size = Vector2(font_size * 1.8, 0)
	add_theme_font_size_override("font_size", font_size)
	add_theme_color_override("font_color", NorseStyle.GOLD_BRIGHT)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(NorseStyle.IRON, 0.92)
	box.border_color = NorseStyle.GOLD_DARK
	box.set_border_width_all(1)
	box.border_width_bottom = 3
	box.set_corner_radius_all(2)
	box.content_margin_left = 9
	box.content_margin_right = 9
	add_theme_stylebox_override("normal", box)
