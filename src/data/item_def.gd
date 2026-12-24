class_name ItemDef
extends Resource
## Vật liệu, đồ nghề, đồ mặc hoặc vật phẩm sử thi trong túi. Món ăn và thuốc có FoodDef riêng nhưng nằm chung satchel.

enum Kind {
	MATERIAL,
	TOOL, ## cầm tay: có WeaponDef cùng tên trong data/weapons
	GEAR, ## mặc vào người: có GearDef cùng tên trong data/gear
	AMMO, ## tên bắn
}

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var icon: StringName ## tên hình trong NorseIcons
@export var color := Color.WHITE
@export var quest := false ## vật sử thi: không tiêu khi chế tạo, hiện riêng trong túi
@export var kind := Kind.MATERIAL
