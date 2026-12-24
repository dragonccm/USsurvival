extends PanelContainer

const ITEM_CATALOG = preload("res://scripts/item_catalog.gd")

signal ability_dropped(slot_index: int, item_id: StringName)
signal ability_cleared(slot_index: int)

var slot_index := 0
var item_id: StringName = &""
var _icon: TextureRect


func _ready() -> void:
	custom_minimum_size = Vector2(54, 66)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_icon = TextureRect.new()
	_icon.custom_minimum_size = Vector2(34, 32)
	_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icon)
	_update_display()


func set_item_id(new_item_id: StringName) -> void:
	item_id = new_item_id
	_update_display()


func _update_display() -> void:
	if _icon == null:
		return
	_icon.texture = ITEM_CATALOG.icon_for(item_id) if item_id != &"" else null
	_icon.visible = _icon.texture != null
	var accent := Color(0.25, 0.34, 0.43, 1.0) if item_id == &"" else _rarity_color(item_id)
	var slot_style := StyleBoxFlat.new()
	slot_style.bg_color = Color(0.91, 0.73, 0.56, 1.0).lerp(accent, 0.12 if item_id != &"" else 0.0)
	slot_style.border_color = Color(0.48, 0.25, 0.17, 1.0) if item_id == &"" else accent
	slot_style.set_border_width_all(2)
	slot_style.set_corner_radius_all(9)
	slot_style.content_margin_left = 5.0
	slot_style.content_margin_top = 5.0
	slot_style.content_margin_right = 5.0
	slot_style.content_margin_bottom = 5.0
	add_theme_stylebox_override("panel", slot_style)
	tooltip_text = "Right-click to clear" if item_id != &"" else "Drag an ability here"


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if not data is Dictionary or str(data.get("type", "")) != "ability":
		return false
	return ITEM_CATALOG.is_ability(StringName(str(data.get("item_id", ""))))


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	ability_dropped.emit(slot_index, StringName(str(data.get("item_id", ""))))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_RIGHT and mouse_event.pressed and item_id != &"":
			ability_cleared.emit(slot_index)
			accept_event()


func _get_drag_data(_at_position: Vector2) -> Variant:
	if item_id == &"":
		return null
	return {"type": "ability", "item_id": String(item_id)}


func _rarity_color(value: StringName) -> Color:
	match ITEM_CATALOG.rarity_for(value):
		"uncommon":
			return Color(0.35, 0.68, 1.0, 1.0)
		"rare":
			return Color(0.72, 0.43, 1.0, 1.0)
		"legendary":
			return Color(1.0, 0.76, 0.24, 1.0)
		_:
			return Color(0.36, 0.82, 0.48, 1.0)
