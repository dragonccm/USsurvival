extends Resource
class_name ItemDefinition

@export var item_id: StringName = &""
@export var display_name := "Item"
@export_multiline var description := ""
@export var icon: Texture2D
@export_enum("common", "uncommon", "rare", "legendary") var rarity := "common"
@export_enum("resource", "ability", "consumable", "skill") var category := "resource"
@export var ability_id: StringName = &""
@export var stackable := true
@export_flags("Left Hand", "Right Hand", "Potion", "Throwable") var equipment_slots := 0
@export_range(0, 1000, 1) var healing_amount := 0
@export var throwable_scene: PackedScene
@export_range(0.0, 100.0, 0.1) var throw_speed := 16.0
@export_range(0.0, 50.0, 0.1) var throw_upward_impulse := 3.0
