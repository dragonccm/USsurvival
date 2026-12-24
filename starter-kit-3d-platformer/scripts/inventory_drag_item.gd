extends PanelContainer

const ITEM_CATALOG = preload("res://scripts/item_catalog.gd")
const ITEM_SLOT_SELECTED_TEXTURE = preload("res://ui_pack/Inventory/ItemSlots/ItemSlotsSelected/ItemSlotSelected1.png")

var item_id: StringName = &""
var item_quantity := 1


func _get_drag_data(_at_position: Vector2) -> Variant:
	if item_quantity <= 0 or not ITEM_CATALOG.is_ability(item_id):
		return null
	var preview := PanelContainer.new()
	preview.custom_minimum_size = Vector2(320, 82)
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var preview_style := StyleBoxTexture.new()
	preview_style.texture = ITEM_SLOT_SELECTED_TEXTURE
	preview_style.texture_margin_left = 20.0
	preview_style.texture_margin_top = 20.0
	preview_style.texture_margin_right = 20.0
	preview_style.texture_margin_bottom = 20.0
	preview_style.content_margin_left = 24.0
	preview_style.content_margin_top = 12.0
	preview_style.content_margin_right = 24.0
	preview_style.content_margin_bottom = 12.0
	preview.add_theme_stylebox_override("panel", preview_style)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	preview.add_child(row)
	var icon_texture := ITEM_CATALOG.icon_for(item_id)
	if icon_texture != null:
		var icon := TextureRect.new()
		icon.texture = icon_texture
		icon.custom_minimum_size = Vector2(44, 44)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
	var preview_label := Label.new()
	preview_label.text = ITEM_CATALOG.display_name(item_id)
	preview_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	preview_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	preview_label.add_theme_font_size_override("font_size", 16 if preview_label.text.length() >= 13 else 18)
	row.add_child(preview_label)
	var quantity_label := Label.new()
	quantity_label.text = str(item_quantity)
	quantity_label.custom_minimum_size = Vector2(30, 0)
	quantity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	quantity_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	quantity_label.add_theme_font_size_override("font_size", 17)
	row.add_child(quantity_label)
	set_drag_preview(preview)
	return {"type": "ability", "item_id": String(item_id), "quantity": item_quantity}
