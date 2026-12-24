class_name BiomeDef
extends Resource
## Màu đất và mật độ cây cỏ của một vùng. scatter là danh sách ScatterDef.

@export var id: StringName
@export var display_name: String
@export var ground_color := Color(0.30, 0.40, 0.18)
@export var ground_color_alt := Color(0.38, 0.42, 0.20)
@export var rock_color := Color(0.36, 0.36, 0.38)
@export var shore_color := Color(0.55, 0.50, 0.38)
@export var scatter: Array[ScatterDef] = []
