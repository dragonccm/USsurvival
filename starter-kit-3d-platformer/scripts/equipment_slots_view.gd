extends Control
const ITEM_CATALOG = preload("res://scripts/item_catalog.gd")

signal slot_pressed(slot_index: int)

@export var slot_size := Vector2(72.0, 72.0)
@export_range(0, 24, 1) var slot_gap := 8
@export var selected_slot := -1


var player: Node
var _slot_buttons: Array[Button] = []
var _slot_icons: Array[TextureRect] = []
var _slot_quantities: Array[Label] = []
var _grid: GridContainer


func _ready() -> void:
	custom_minimum_size = Vector2(slot_size.x * 3.0 + slot_gap * 2.0, slot_size.y * 3.0 + slot_gap * 2.0)
	_grid = GridContainer.new()
	_grid.name = "EquipmentSlotGrid"
	_grid.columns = 3
	_grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_grid.add_theme_constant_override("h_separation", slot_gap)
	_grid.add_theme_constant_override("v_separation", slot_gap)
	add_child(_grid)
	for cell_index in range(9):
		var slot_index := _equipment_slot_for_cell(cell_index)
		if slot_index == -1:
			var spacer := Control.new()
			spacer.custom_minimum_size = slot_size
			_grid.add_child(spacer)
		else:
			_create_slot(slot_index)
	_refresh_slots()


func bind_player(player_node: Node) -> void:
	if is_instance_valid(player):
		if player.has_signal("inventory_changed"):
			var inventory_callback := Callable(self, "_on_inventory_changed")
			if player.is_connected("inventory_changed", inventory_callback):
				player.disconnect("inventory_changed", inventory_callback)
		if player.has_signal("equipment_changed"):
			var equipment_callback := Callable(self, "_on_equipment_changed")
			if player.is_connected("equipment_changed", equipment_callback):
				player.disconnect("equipment_changed", equipment_callback)
	player = player_node
	if is_instance_valid(player):
		if player.has_signal("inventory_changed"):
			var inventory_callback := Callable(self, "_on_inventory_changed")
			if not player.is_connected("inventory_changed", inventory_callback):
				player.connect("inventory_changed", inventory_callback)
		if player.has_signal("equipment_changed"):
			var equipment_callback := Callable(self, "_on_equipment_changed")
			if not player.is_connected("equipment_changed", equipment_callback):
				player.connect("equipment_changed", equipment_callback)
	_refresh_slots()


func _on_inventory_changed(_items: Dictionary) -> void:
	_refresh_slots()


func _on_equipment_changed(_slots: Array) -> void:
	_refresh_slots()


func set_selected_slot(slot_index: int) -> void:
	selected_slot = slot_index
	_update_slot_styles()


func _equipment_slot_for_cell(cell_index: int) -> int:
	match cell_index:
		1:
			return 0 # Top: throwables.
		3:
			return 1 # Left hand: shields.
		5:
			return 2 # Right hand: weapons or shields.
		7:
			return 3 # Bottom: potions.
		_:
			return -1


func _create_slot(slot_index: int) -> void:
	var button := Button.new()
	button.custom_minimum_size = slot_size
	button.tooltip_text = ITEM_CATALOG.equipment_slot_name(slot_index)
	button.pressed.connect(_on_slot_button_pressed.bind(slot_index))
	button.add_theme_stylebox_override("normal", _make_slot_style(false))
	button.add_theme_stylebox_override("hover", _make_slot_style(true))
	button.add_theme_stylebox_override("pressed", _make_slot_style(true))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_grid.add_child(button)

	var icon := TextureRect.new()
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 8.0
	icon.offset_top = 8.0
	icon.offset_right = -8.0
	icon.offset_bottom = -8.0
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(icon)

	var quantity := Label.new()
	quantity.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	quantity.offset_left = -32.0
	quantity.offset_top = -22.0
	quantity.offset_right = -4.0
	quantity.offset_bottom = -3.0
	quantity.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	quantity.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	quantity.add_theme_font_size_override("font_size", 14)
	quantity.add_theme_color_override("font_color", Color(1.0, 0.86, 0.54, 1.0))
	quantity.add_theme_color_override("font_shadow_color", Color(0.02, 0.02, 0.025, 1.0))
	quantity.add_theme_constant_override("shadow_offset_x", 1)
	quantity.add_theme_constant_override("shadow_offset_y", 1)
	quantity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(quantity)
	_slot_buttons.append(button)
	_slot_icons.append(icon)
	_slot_quantities.append(quantity)


func _on_slot_button_pressed(slot_index: int) -> void:
	slot_pressed.emit(slot_index)


func _make_slot_style(highlighted: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.043, 0.054, 0.88)
	style.border_color = Color(0.78, 0.68, 0.48, 0.95) if highlighted else Color(0.55, 0.48, 0.35, 0.78)
	style.set_border_width_all(2 if highlighted else 1)
	style.set_corner_radius_all(2)
	style.content_margin_left = 2.0
	style.content_margin_top = 2.0
	style.content_margin_right = 2.0
	style.content_margin_bottom = 2.0
	return style


func _refresh_slots() -> void:
	if not is_instance_valid(player) or _slot_buttons.size() != 4:
		return
	var equipped: Array = player.get("equipped_equipment_slots")
	var inventory: Dictionary = player.get("inventory_items")
	for slot_index in range(4):
		var item_id := StringName(str(equipped[slot_index])) if slot_index < equipped.size() else &""
		var item_quantity := int(inventory.get(item_id, 0)) if item_id != &"" else 0
		_slot_icons[slot_index].texture = ITEM_CATALOG.icon_for(item_id) if item_quantity > 0 else null
		_slot_quantities[slot_index].text = str(item_quantity) if item_quantity > 0 else ""
		_slot_buttons[slot_index].tooltip_text = ITEM_CATALOG.equipment_slot_name(slot_index) if item_id == &"" else "%s · %d" % [ITEM_CATALOG.display_name(item_id), item_quantity]
	_update_slot_styles()


func _update_slot_styles() -> void:
	for index in range(_slot_buttons.size()):
		var selected := index == selected_slot
		_slot_buttons[index].add_theme_stylebox_override("normal", _make_slot_style(selected))
		_slot_buttons[index].add_theme_stylebox_override("hover", _make_slot_style(true))
		_slot_buttons[index].add_theme_stylebox_override("pressed", _make_slot_style(true))
