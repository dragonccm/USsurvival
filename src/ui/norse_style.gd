class_name NorseStyle
extends RefCounted
## Bảng màu, phông chữ, chất liệu sắt và nét bện dùng chung cho mọi phần của giao diện.

const IRON := Color(0.075, 0.08, 0.09)
const IRON_EDGE := Color(0.24, 0.25, 0.27)
const GOLD := Color(0.72, 0.58, 0.34)
const GOLD_BRIGHT := Color(0.9, 0.79, 0.54)
const GOLD_DARK := Color(0.36, 0.27, 0.15)
const BONE := Color(0.87, 0.84, 0.76)
const SHADOW := Color(0.02, 0.02, 0.025, 0.85)

const BODY_FONT := preload("res://src/ui/fonts/NotoSerif-SemiCondensedSemiBold.ttf")
const TITLE_FONT := preload("res://src/ui/fonts/NotoSerifDisplay-SemiBold.ttf")
const IRON_SIZE := 128

static var _theme: Theme
static var _iron: ImageTexture


static func theme() -> Theme:
	if _theme == null:
		_theme = _build_theme()
	return _theme


## Sắt rèn: vết búa loang và xước ngang, 128 px lọc nearest cho hợp texture trong game.
static func iron_texture() -> ImageTexture:
	if _iron:
		return _iron
	var dents := FastNoiseLite.new()
	dents.noise_type = FastNoiseLite.TYPE_CELLULAR
	dents.frequency = 0.07
	dents.seed = 7
	var stains := FastNoiseLite.new()
	stains.frequency = 0.02
	stains.seed = 3
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var dent_map := dents.get_seamless_image(IRON_SIZE, IRON_SIZE)
	var stain_map := stains.get_seamless_image(IRON_SIZE, IRON_SIZE)
	var image := Image.create_empty(IRON_SIZE, IRON_SIZE, false, Image.FORMAT_RGB8)
	for y in IRON_SIZE:
		var scratch := rng.randf_range(-0.012, 0.012)
		for x in IRON_SIZE:
			var light := 0.85 + dent_map.get_pixel(x, y).r * 0.3 + scratch * 6.0 + rng.randf_range(-0.05, 0.05)
			var rust := smoothstep(0.55, 0.9, stain_map.get_pixel(x, y).r) * 0.35
			image.set_pixel(x, y, (IRON * light).lerp(Color(0.15, 0.09, 0.06), rust))
	_iron = ImageTexture.create_from_image(image)
	return _iron


static func label(size: int, color: Color, font: Font = BODY_FONT) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", SHADOW)
	l.add_theme_constant_override("outline_size", 4)
	return l


## Chữ căn giữa theo chiều ngang, baseline là đường chân chữ; dùng trong _draw().
static func draw_centered(item: CanvasItem, baseline: Vector2, text: String, font_size: int, color: Color,
		outline := 5, ink := SHADOW) -> void:
	var at := baseline - Vector2(BODY_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x * 0.5, 0)
	if outline > 0:
		item.draw_string_outline(BODY_FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline, ink)
	item.draw_string(BODY_FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


## Hai sợi bện đan trên-dưới xen kẽ, căn giữa tại center.
static func draw_braid(item: CanvasItem, center: Vector2, half_width: float, amplitude: float, color: Color) -> void:
	var step := amplitude * 2.6
	var crossings := int(half_width / step)
	for k in range(-crossings, crossings + 1):
		var over := 1.0 if posmod(k, 2) == 0 else -1.0
		for side: float in [-over, over]: # sợi dưới vẽ trước, sợi trên có viền tối cắt ngang nó
			var strand := PackedVector2Array()
			for i in 9:
				var t := k - 0.5 + i / 8.0
				# Biên độ thu về 0 ở hai đầu cho dải bện khép lại.
				var taper := clampf((crossings + 0.5 - absf(t)) * 2.0, 0.0, 1.0)
				strand.append(center + Vector2(t * step, sin(t * PI) * amplitude * side * taper))
			item.draw_polyline(strand, SHADOW, amplitude * 0.95, true)
			item.draw_polyline(strand, color, amplitude * 0.42, true)


static func draw_diamond(item: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	var outer := _diamond(center, radius + 2.0)
	item.draw_colored_polygon(outer, SHADOW)
	item.draw_colored_polygon(_diamond(center, radius), color)
	item.draw_colored_polygon(_diamond(center, radius * 0.45), IRON)


## Tấm sắt viền vàng cũ: viền kép, góc khoá bằng đinh thoi.
static func draw_plate(item: CanvasItem, rect: Rect2, opacity := 1.0) -> void:
	item.draw_rect(rect.grow(3), Color(SHADOW, 0.6 * opacity))
	item.draw_texture_rect(iron_texture(), rect, true, Color(1, 1, 1, opacity))
	item.draw_rect(rect, IRON_EDGE, false, 2.0)
	item.draw_rect(rect.grow(-6), GOLD_DARK, false, 1.5)
	for corner: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2.ONE, Vector2(0, 1)]:
		draw_diamond(item, rect.position + rect.size * corner, 6.0, GOLD)


static func _diamond(center: Vector2, r: float) -> PackedVector2Array:
	return [center + Vector2(0, -r), center + Vector2(r, 0), center + Vector2(0, r), center + Vector2(-r, 0)]


static func _build_theme() -> Theme:
	var t := Theme.new()
	t.default_font = BODY_FONT
	t.default_font_size = 24
	t.set_color("font_color", "Label", BONE)

	t.set_color("font_color", "Button", BONE)
	t.set_color("font_hover_color", "Button", GOLD_BRIGHT)
	t.set_color("font_focus_color", "Button", GOLD_BRIGHT)
	t.set_color("font_pressed_color", "Button", GOLD)
	t.set_color("font_hover_pressed_color", "Button", GOLD_BRIGHT)
	t.set_stylebox("normal", "Button", _button_box(Color(0, 0, 0, 0.28), GOLD_DARK, 1))
	t.set_stylebox("hover", "Button", _button_box(Color(0.3, 0.22, 0.1, 0.45), GOLD, 1))
	t.set_stylebox("pressed", "Button", _button_box(Color(0.38, 0.28, 0.13, 0.65), GOLD, 2))
	t.set_stylebox("hover_pressed", "Button", _button_box(Color(0.42, 0.31, 0.15, 0.7), GOLD_BRIGHT, 2))
	var focus := _button_box(Color.TRANSPARENT, GOLD_BRIGHT, 2)
	focus.draw_center = false
	t.set_stylebox("focus", "Button", focus)

	var groove := StyleBoxFlat.new()
	groove.bg_color = Color(0.02, 0.02, 0.025)
	groove.border_color = IRON_EDGE
	groove.set_border_width_all(1)
	groove.content_margin_top = 4
	groove.content_margin_bottom = 4
	var filled := groove.duplicate() as StyleBoxFlat
	filled.bg_color = GOLD_DARK
	t.set_stylebox("slider", "HSlider", groove)
	t.set_stylebox("grabber_area", "HSlider", filled)
	t.set_stylebox("grabber_area_highlight", "HSlider", filled)
	t.set_icon("grabber", "HSlider", _diamond_icon(GOLD))
	t.set_icon("grabber_highlight", "HSlider", _diamond_icon(GOLD_BRIGHT))
	return t


static func _button_box(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	box.set_content_margin_all(10)
	box.content_margin_left = 18
	box.content_margin_right = 18
	return box


static func _diamond_icon(color: Color) -> ImageTexture:
	const SIZE := 24
	var image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var d := absf(x - 11.5) + absf(y - 11.5)
			if d < 11.5:
				image.set_pixel(x, y, SHADOW if d > 9.5 else (IRON if d < 3.5 else color))
	return ImageTexture.create_from_image(image)
