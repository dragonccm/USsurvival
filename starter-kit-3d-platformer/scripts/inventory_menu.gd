extends CanvasLayer

const ITEM_RARITY = preload("res://scripts/item_rarity.gd")
const ITEM_CATALOG = preload("res://scripts/item_catalog.gd")
const ITEM_DRAG_SCRIPT = preload("res://scripts/inventory_drag_item.gd")
const ABILITY_SLOT_SCRIPT = preload("res://scripts/inventory_ability_slot.gd")

@export var player_path: NodePath
@export_group("Tab Content")
@export var skill_item_ids: Array[StringName] = [
	&"double_jump", &"sword", &"glider", &"shield", &"combo_punch",
	&"sword_regular_combo", &"sword_heavy_combo",
]
@export var shop_item_ids: Array[StringName] = [&"health_potion", &"molotov", &"sword_regular_combo", &"sword_heavy_combo"]
@export var shop_item_prices: Dictionary = {&"health_potion": 5, &"molotov": 15, &"sword_regular_combo": 100, &"sword_heavy_combo": 200}
@export_group("Inventory Card Layout")
@export_range(1, 6, 1) var card_grid_columns := 3
@export var card_minimum_size := Vector2(240.0, 132.0)
@export_range(0.25, 1.5, 0.01) var card_height_ratio := 0.55
@export var card_icon_size := Vector2(48.0, 48.0)
@export_range(0, 32, 1) var card_content_gap := 8
@export var card_content_margins := Vector4(24.0, 12.0, 24.0, 12.0)
@export_range(24, 64, 1) var card_action_height := 34
@export_range(10, 32, 1) var card_name_font_size := 18
@export_range(10, 32, 1) var card_quantity_font_size := 18
@export_group("Inventory Card Textures")
@export var item_slot_default_texture: Texture2D = preload("res://ui_pack/Inventory/ItemSlots/ItemSlotsDefault/ItemSlot1.png")
@export var item_slot_selected_texture: Texture2D = preload("res://ui_pack/Inventory/ItemSlots/ItemSlotsSelected/ItemSlotSelected1.png")

var player: Node
var inventory_open := false
var previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
var preview_base_materials: Dictionary = {}

@onready var overlay: Control = $Overlay
@onready var menu_frame: Control = $Overlay/Frame
@onready var item_grid: GridContainer = %ItemGrid
@onready var skills_grid: GridContainer = %SkillGrid
@onready var shop_grid: GridContainer = %ShopGrid
@onready var outfit_selector: OptionButton = %OutfitSelector
@onready var preview_character: Node3D = $Overlay/Frame/Margin/Layout/Body/CharacterPanel/CharacterLayout/PreviewContainer/PreviewViewport/PreviewCharacter
@onready var preview_sword: Node3D = preview_character.get_node_or_null("Armature/GeneralSkeleton/SwordHandAttachment/Sword") as Node3D
@onready var preview_skeleton: Node = preview_character.get_node_or_null("Armature/GeneralSkeleton")
@onready var coin_count: Label = %CoinCount
@onready var shop_status: Label = %ShopStatus
@onready var ability_slots_container: HBoxContainer = %AbilitySlots
@onready var skill_details_dialog: AcceptDialog = %SkillDetailsDialog
@onready var equipment_slots_view: Control = %EquipmentSlotsView
@onready var equipment_items: VBoxContainer = %EquipmentItems
@onready var equipment_selection_label: Label = %EquipmentSelectionLabel
@onready var clear_equipment_button: Button = %ClearEquipmentButton

var selected_equipment_slot := -1


func _ready() -> void:
	_update_frame_minimum_width()
	get_viewport().size_changed.connect(_update_frame_minimum_width)
	overlay.hide()
	for grid in [item_grid, skills_grid, shop_grid]:
		grid.columns = card_grid_columns
		grid.resized.connect(_layout_inventory_cards.bind(grid))
	player = get_node_or_null(player_path)
	if player == null:
		push_warning("Inventory menu could not find the player at %s" % player_path)
		return
	if player.has_signal("inventory_changed"):
		player.connect("inventory_changed", _on_inventory_changed)
	if player.has_signal("coin_collected"):
		player.connect("coin_collected", _on_coin_collected)
	if player.has_signal("health_changed"):
		player.connect("health_changed", _on_health_changed)
	if player.has_signal("ability_slots_changed"):
		player.connect("ability_slots_changed", _on_ability_slots_changed)
	if player.has_signal("equipment_changed"):
		player.connect("equipment_changed", _on_equipment_changed)
	equipment_slots_view.call("bind_player", player)
	equipment_slots_view.connect("slot_pressed", _on_equipment_slot_pressed)
	clear_equipment_button.pressed.connect(_on_clear_equipment_pressed)

	_populate_outfits()
	_build_ability_slots()
	_start_preview_animation()
	_refresh_inventory()
	_refresh_shop()
	_refresh_equipment_items()
	_update_shop()
	_sync_preview_equipment()


func _update_frame_minimum_width() -> void:
	if not is_instance_valid(menu_frame):
		return
	menu_frame.custom_minimum_size.x = get_viewport().get_visible_rect().size.x


func _process(delta: float) -> void:
	if overlay.visible:
		preview_character.rotate_y(delta * 0.28)


func _input(event: InputEvent) -> void:
	if GameSave.transition_in_progress:
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key_event := event as InputEventKey
	var pressed_key := key_event.physical_keycode if key_event.physical_keycode != KEY_NONE else key_event.keycode
	if key_event.physical_keycode == KEY_TAB or key_event.keycode == KEY_TAB:
		if inventory_open:
			close_inventory()
		elif not get_tree().paused:
			open_inventory()
		get_viewport().set_input_as_handled()
	elif inventory_open and selected_equipment_slot >= 0 and pressed_key in [KEY_LEFT, KEY_UP, KEY_RIGHT, KEY_DOWN]:
		var direction := -1 if pressed_key in [KEY_LEFT, KEY_UP] else 1
		player.call("cycle_equipment_slot", selected_equipment_slot, direction)
		get_viewport().set_input_as_handled()
	elif inventory_open and key_event.is_action_pressed("ui_cancel"):
		close_inventory()
		get_viewport().set_input_as_handled()


func open_inventory() -> void:
	if inventory_open or player == null or get_tree().paused or GameSave.transition_in_progress:
		return
	inventory_open = true
	previous_mouse_mode = Input.get_mouse_mode()
	overlay.show()
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_sync_preview_equipment()
	_refresh_inventory()
	_update_shop()


func close_inventory() -> void:
	if not inventory_open:
		return
	inventory_open = false
	overlay.hide()
	get_tree().paused = false
	Input.set_mouse_mode(previous_mouse_mode)


func _populate_outfits() -> void:
	outfit_selector.clear()
	var skins: Array = player.get("available_skins")
	for index in range(skins.size()):
		var skin: PlayerSkin = skins[index] as PlayerSkin
		if skin != null:
			outfit_selector.add_item(skin.display_name, index)
	var selected_index := int(player.get("current_skin_index"))
	if skins.size() > 0:
		selected_index = clampi(selected_index, 0, skins.size() - 1)
		outfit_selector.select(selected_index)
		_apply_skin_to_preview(selected_index)


func _start_preview_animation() -> void:
	var animation_players := preview_character.find_children("*", "AnimationPlayer", true, false)
	if not animation_players.is_empty():
		var preview_animation: AnimationPlayer = animation_players[0] as AnimationPlayer
		if preview_animation.has_animation(&"UAL/Idle_Loop"):
			preview_animation.play(&"UAL/Idle_Loop")


func _on_outfit_selected(index: int) -> void:
	if player == null:
		return
	player.call("apply_skin", index)
	_apply_skin_to_preview(index)


func _apply_skin_to_preview(index: int) -> void:
	var skins: Array = player.get("available_skins")
	if index < 0 or index >= skins.size():
		return
	var skin: PlayerSkin = skins[index] as PlayerSkin
	if skin == null:
		return
	var ual_skeleton := preview_character.find_child("GeneralSkeleton", true, false) as Skeleton3D
	if ual_skeleton == null and skin.albedo_texture == null:
		return

	for node in preview_character.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance: MeshInstance3D = node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		if not preview_base_materials.has(mesh_instance):
			var materials_to_cache: Array[Material] = []
			for surface_index in range(mesh_instance.mesh.get_surface_count()):
				materials_to_cache.append(mesh_instance.get_active_material(surface_index))
			preview_base_materials[mesh_instance] = materials_to_cache
		var cached_materials: Array = preview_base_materials[mesh_instance]
		for surface_index in range(cached_materials.size()):
			var source_material: Material = cached_materials[surface_index]
			if source_material is BaseMaterial3D:
				var skin_material: BaseMaterial3D = source_material.duplicate() as BaseMaterial3D
				if ual_skeleton != null:
					if skin.display_name.to_lower().contains("black"):
						skin_material.albedo_color = Color(0.035, 0.035, 0.04) if source_material.resource_name == "M_Main" else Color(0.075, 0.075, 0.08)
						mesh_instance.set_surface_override_material(surface_index, skin_material)
					else:
						mesh_instance.set_surface_override_material(surface_index, source_material)
				else:
					skin_material.albedo_texture = skin.albedo_texture
					mesh_instance.set_surface_override_material(surface_index, skin_material)


func _refresh_inventory() -> void:
	for child in item_grid.get_children():
		item_grid.remove_child(child)
		child.queue_free()
	var items: Dictionary = player.get("inventory_items")
	coin_count.text = str(int(player.get("coins")))
	if items.is_empty():
		var empty_label := Label.new()
		empty_label.text = "No items collected yet. Explore to find supplies."
		empty_label.custom_minimum_size = Vector2(320, 80)
		empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		item_grid.add_child(empty_label)
		_refresh_skills()
		return

	for key in items.keys():
		var item_id: StringName = StringName(str(key))
		var quantity: int = int(items[key])
		var action_text := "USE" if item_id == &"health_potion" else ""
		item_grid.add_child(_make_item_card(item_id, quantity, action_text))
	_layout_inventory_cards(item_grid)
	_refresh_skills()


func _make_item_card(item_id: StringName, quantity: int, action_text: String = "", action: Callable = Callable(), quantity_text: String = "", draggable: bool = true) -> Control:
	var card := ITEM_DRAG_SCRIPT.new() as PanelContainer
	card.set("item_id", item_id)
	card.set("item_quantity", quantity if draggable else 0)
	card.custom_minimum_size = card_minimum_size
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rarity_color := ITEM_RARITY.color_for(item_id)
	_apply_item_slot_style(card, item_slot_default_texture, rarity_color, null, null)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", int(card_content_gap / 2))
	card.add_child(content)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", card_content_gap)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(row)

	var icon_texture := ITEM_CATALOG.icon_for(item_id)
	if icon_texture != null:
		var icon := TextureRect.new()
		icon.texture = icon_texture
		icon.custom_minimum_size = card_icon_size
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
	else:
		var icon_label := Label.new()
		icon_label.text = "✊" if item_id == &"combo_punch" else "✚" if item_id == &"health_potion" else "◆"
		icon_label.custom_minimum_size = card_icon_size
		icon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		icon_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		icon_label.add_theme_font_size_override("font_size", card_name_font_size + 8)
		icon_label.add_theme_color_override("font_color", rarity_color)
		row.add_child(icon_label)

	var name_label := Label.new()
	name_label.text = _item_display_name(item_id)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	name_label.add_theme_font_size_override("font_size", _item_name_font_size(item_id))
	row.add_child(name_label)

	var quantity_label := Label.new()
	quantity_label.text = quantity_text if not quantity_text.is_empty() else str(quantity)
	quantity_label.custom_minimum_size = Vector2(32, 0)
	quantity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	quantity_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	quantity_label.add_theme_font_size_override("font_size", card_quantity_font_size)
	row.add_child(quantity_label)
	_apply_item_slot_text_color(name_label, quantity_label, false)
	card.mouse_entered.connect(_apply_item_slot_style.bind(card, item_slot_selected_texture, rarity_color, name_label, quantity_label))
	card.mouse_exited.connect(_apply_item_slot_style.bind(card, item_slot_default_texture, rarity_color, name_label, quantity_label))

	if not action_text.is_empty():
		var use_button := Button.new()
		use_button.name = "CardActionButton"
		use_button.text = action_text
		use_button.custom_minimum_size = Vector2(0, card_action_height)
		use_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if action_text == "USE" and not action.is_valid():
			action = Callable(self, "_on_use_item_pressed").bind(item_id)
		if action.is_valid():
			use_button.pressed.connect(action)
		content.add_child(use_button)
	_set_drag_mouse_filter(row)
	return card


func _apply_item_slot_style(card: PanelContainer, texture: Texture2D, rarity_color: Color, name_label: Label, quantity_label: Label) -> void:
	if not is_instance_valid(card):
		return
	var slot_style := StyleBoxTexture.new()
	slot_style.texture = texture
	slot_style.texture_margin_left = 20.0
	slot_style.texture_margin_top = 20.0
	slot_style.texture_margin_right = 20.0
	slot_style.texture_margin_bottom = 20.0
	# The slot art has a thick inset border; keep row content inside its inner face.
	slot_style.content_margin_left = card_content_margins.x
	slot_style.content_margin_top = card_content_margins.y
	slot_style.content_margin_right = card_content_margins.z
	slot_style.content_margin_bottom = card_content_margins.w
	slot_style.modulate_color = Color.WHITE.lerp(rarity_color, 0.04)
	card.add_theme_stylebox_override("panel", slot_style)
	if is_instance_valid(name_label) and is_instance_valid(quantity_label):
		_apply_item_slot_text_color(name_label, quantity_label, texture == item_slot_selected_texture)


func _apply_item_slot_text_color(name_label: Label, quantity_label: Label, selected: bool) -> void:
	name_label.add_theme_color_override("font_color", Color(0.34, 0.17, 0.1, 1.0) if selected else Color(1.0, 0.9, 0.78, 1.0))
	quantity_label.add_theme_color_override("font_color", Color(0.56, 0.32, 0.12, 1.0) if selected else Color(1.0, 0.83, 0.45, 1.0))


func _item_name_font_size(item_id: StringName) -> int:
	var name_length := _item_display_name(item_id).length()
	if name_length >= 18:
		return maxi(card_name_font_size - 4, 10)
	if name_length >= 13:
		return maxi(card_name_font_size - 2, 10)
	return card_name_font_size


func _layout_inventory_cards(grid: GridContainer) -> void:
	if not is_instance_valid(grid):
		return
	var columns := maxi(1, grid.columns)
	var spacing := float(grid.get_theme_constant("h_separation"))
	var cell_width := maxf(card_minimum_size.x, (grid.size.x - spacing * float(columns - 1)) / float(columns))
	var cell_height := maxf(card_minimum_size.y, cell_width * card_height_ratio)
	for child in grid.get_children():
		if child is PanelContainer:
			(child as Control).custom_minimum_size = Vector2(cell_width, cell_height)


func _set_drag_mouse_filter(control: Control) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_PASS
	for child in control.get_children():
		if child is Button:
			continue
		if child is Control:
			var child_control := child as Control
			child_control.mouse_filter = Control.MOUSE_FILTER_PASS
			_set_drag_mouse_filter(child_control)


func _build_ability_slots() -> void:
	for child in ability_slots_container.get_children():
		child.queue_free()
	for index in range(5):
		var slot := ABILITY_SLOT_SCRIPT.new() as PanelContainer
		slot.set("slot_index", index)
		slot.tooltip_text = "Drag an ability here"
		slot.connect("ability_dropped", _on_ability_slot_dropped)
		slot.connect("ability_cleared", _on_ability_slot_cleared)
		ability_slots_container.add_child(slot)
	_update_ability_slots()


func _update_ability_slots() -> void:
	if ability_slots_container == null or player == null:
		return
	var equipped_slots: Array = player.get("equipped_ability_slots")
	for index in range(mini(ability_slots_container.get_child_count(), equipped_slots.size())):
		ability_slots_container.get_child(index).call("set_item_id", StringName(str(equipped_slots[index])))


func _on_ability_slot_dropped(slot_index: int, item_id: StringName) -> void:
	if player.call("set_ability_slot", slot_index, item_id):
		_update_ability_slots()
		_refresh_skills()


func _on_ability_slot_cleared(slot_index: int) -> void:
	if player.call("set_ability_slot", slot_index, &""):
		_update_ability_slots()
		_refresh_skills()


func _on_ability_slots_changed(_slots: Array) -> void:
	_sync_preview_equipment()
	_update_ability_slots()
	_refresh_skills()


func _on_equipment_changed(_slots: Array) -> void:
	_sync_preview_equipment()
	_refresh_equipment_items()
	_refresh_skills()


func _sync_preview_equipment() -> void:
	if player == null or not is_instance_valid(preview_character):
		return
	var sword_equipped := bool(player.call("has_ability_equipped", &"sword"))
	if is_instance_valid(preview_sword):
		preview_sword.visible = sword_equipped
	if is_instance_valid(preview_skeleton):
		var shield_attachment := preview_skeleton.get_node_or_null("SheildAttachment") as Node3D
		if shield_attachment == null:
			shield_attachment = preview_skeleton.get_node_or_null("ShieldAttachment") as Node3D
		if is_instance_valid(shield_attachment):
			shield_attachment.visible = bool(player.call("has_ability_equipped", &"shield"))


func _on_equipment_slot_pressed(slot_index: int) -> void:
	selected_equipment_slot = slot_index
	equipment_slots_view.call("set_selected_slot", selected_equipment_slot)
	_refresh_equipment_items()


func _on_clear_equipment_pressed() -> void:
	if selected_equipment_slot >= 0 and player.call("set_equipment_slot", selected_equipment_slot, &""):
		_refresh_equipment_items()


func _refresh_equipment_items() -> void:
	if not is_instance_valid(equipment_items) or player == null:
		return
	for child in equipment_items.get_children():
		equipment_items.remove_child(child)
		child.queue_free()
	clear_equipment_button.disabled = selected_equipment_slot < 0
	if selected_equipment_slot < 0:
		equipment_selection_label.text = "Choose a slot"
		var instruction := Label.new()
		instruction.text = "Select one of the four equipment slots to see compatible items."
		instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		equipment_items.add_child(instruction)
		return
	equipment_selection_label.text = ITEM_CATALOG.equipment_slot_name(selected_equipment_slot)
	var inventory: Dictionary = player.get("inventory_items")
	var equipped_options: Array = player.call("get_equipment_slot_options", selected_equipment_slot)
	var active_slots: Array = player.get("equipped_equipment_slots")
	var active_item := StringName(str(active_slots[selected_equipment_slot]))
	var empty_row := HBoxContainer.new()
	empty_row.custom_minimum_size.y = 76.0
	empty_row.add_theme_constant_override("separation", card_content_gap)
	var empty_icon := Label.new()
	empty_icon.text = "—"
	empty_icon.custom_minimum_size = card_icon_size
	empty_icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	empty_row.add_child(empty_icon)
	var empty_name := Label.new()
	empty_name.text = "Empty slot"
	empty_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	empty_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	empty_row.add_child(empty_name)
	var empty_action := Button.new()
	empty_action.text = "ACTIVE" if active_item == &"" else "UNEQUIP"
	empty_action.disabled = active_item == &""
	empty_action.pressed.connect(_on_empty_equipment_pressed)
	empty_row.add_child(empty_action)
	equipment_items.add_child(empty_row)
	var candidate_ids: Array[StringName] = ITEM_CATALOG.items_for_equipment_slot(selected_equipment_slot)
	var owned_count := 0
	for item_id in candidate_ids:
		var quantity := int(inventory.get(item_id, 0))
		if quantity <= 0:
			continue
		owned_count += 1
		var already_equipped := item_id in equipped_options
		var is_active := active_item == item_id
		var option_count := 0
		for option_id in equipped_options:
			if StringName(str(option_id)) != &"":
				option_count += 1
		var action_label := "ACTIVE" if is_active else "SELECT" if already_equipped else "EQUIP" if option_count < 3 else "FULL"
		var action := Callable()
		if not is_active and (already_equipped or option_count < 3):
			action = Callable(self, "_on_equip_item_pressed").bind(item_id)
		var row := _make_item_card(item_id, quantity, action_label, action, "", false)
		row.custom_minimum_size = Vector2(maxf(240.0, card_minimum_size.x), 76.0)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var action_button := row.get_node_or_null("CardActionButton") as Button
		if action_button != null:
			action_button.disabled = action_label in ["ACTIVE", "FULL"]
		equipment_items.add_child(row)
	if owned_count == 0:
		var empty_label := Label.new()
		empty_label.text = "No compatible items owned."
		empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		equipment_items.add_child(empty_label)


func _on_equip_item_pressed(item_id: StringName) -> void:
	if selected_equipment_slot >= 0 and player.call("equip_equipment_item", selected_equipment_slot, item_id):
		_refresh_equipment_items()


func _on_empty_equipment_pressed() -> void:
	if selected_equipment_slot >= 0 and player.call("set_equipment_slot", selected_equipment_slot, &""):
		_refresh_equipment_items()


func _refresh_skills() -> void:
	if player == null or not is_instance_valid(skills_grid):
		return
	for child in skills_grid.get_children():
		skills_grid.remove_child(child)
		child.queue_free()
	var items: Dictionary = player.get("inventory_items")
	for item_id in skill_item_ids:
		var quantity := int(items.get(item_id, 0))
		if item_id == &"glider":
			quantity = maxi(quantity, int(items.get(&"jetpack", 0)))
		var details := Callable(self, "_show_skill_details").bind(item_id)
		skills_grid.add_child(_make_item_card(item_id, quantity, "DETAILS", details))
	_layout_inventory_cards(skills_grid)


func _show_skill_details(item_id: StringName) -> void:
	var definition := ITEM_CATALOG.get_definition(item_id)
	var description := str(definition.get("description")) if definition != null else ""
	var items: Dictionary = player.get("inventory_items")
	var quantity := int(items.get(item_id, 0))
	if item_id == &"glider":
		quantity = maxi(quantity, int(items.get(&"jetpack", 0)))
	var state := "LOCKED — find this item in a chest." if quantity <= 0 else "OWNED — drag it from Inventory into a quick slot to equip."
	if quantity > 0 and not ITEM_CATALOG.is_ability(item_id):
		state = "OWNED — available in your inventory."
	elif ITEM_CATALOG.is_ability(item_id) and quantity > 0 and player.call("has_ability_equipped", item_id):
		state = "EQUIPPED — drag from Inventory to change its quick slot."
	skill_details_dialog.title = ITEM_CATALOG.display_name(item_id)
	skill_details_dialog.dialog_text = "%s\n\n%s" % [description, state]
	skill_details_dialog.popup_centered(Vector2i(520, 280))


func _refresh_shop() -> void:
	if player == null or not is_instance_valid(shop_grid):
		return
	for child in shop_grid.get_children():
		shop_grid.remove_child(child)
		child.queue_free()
	for item_id in shop_item_ids:
		if not ITEM_CATALOG.has_item(item_id):
			push_warning("Shop item '%s' is not registered in ItemCatalog." % item_id)
			continue
		var price := maxi(int(shop_item_prices.get(item_id, 5)), 0)
		var buy_action := Callable(self, "_on_buy_shop_item").bind(item_id, price)
		var shop_card := _make_item_card(item_id, 0, "BUY", buy_action, "%d COINS" % price, false)
		shop_grid.add_child(shop_card)
		var action_button := shop_card.get_node_or_null("CardActionButton") as Button
		if action_button != null:
			action_button.set_meta("shop_price", price)
	_layout_inventory_cards(shop_grid)


func _item_display_name(item_id: StringName) -> String:
	return ITEM_RARITY.display_name(item_id)


func _on_use_item_pressed(item_id: StringName) -> void:
	if player.call("use_inventory_item", item_id):
		shop_status.text = "Using item..."
		close_inventory()
	else:
		shop_status.text = "You cannot use that item right now."
	_refresh_inventory()


func _on_buy_shop_item(item_id: StringName, price: int) -> void:
	var purchased: bool = price <= 0 or bool(player.call("spend_coins", price))
	if purchased:
		player.call("add_inventory_item", item_id, 1)
	_refresh_inventory()
	_update_shop()
	shop_status.text = "%s added to your inventory." % ITEM_CATALOG.display_name(item_id) if purchased else "Collect more coins to buy this item."


func _update_shop() -> void:
	if player == null:
		return
	var coins := int(player.get("coins"))
	var can_afford_any := false
	for card in shop_grid.get_children():
		var action_button := card.get_node_or_null("CardActionButton") as Button
		if action_button == null:
			continue
		var price := int(action_button.get_meta("shop_price", 0))
		action_button.disabled = coins < price
		can_afford_any = can_afford_any or coins >= price
	if shop_grid.get_child_count() == 0:
		shop_status.text = "No items are available right now."
	elif not can_afford_any:
		shop_status.text = "Collect more coins to buy an item."
	else:
		shop_status.text = "Choose an item to purchase."


func _on_inventory_changed(_items: Dictionary) -> void:
	_sync_preview_equipment()
	_refresh_inventory()
	_refresh_equipment_items()
	_update_shop()


func _on_coin_collected(total_coins: int) -> void:
	coin_count.text = str(total_coins)
	_update_shop()


func _on_health_changed(_current_health: int, _maximum_health: int) -> void:
	_refresh_inventory()
