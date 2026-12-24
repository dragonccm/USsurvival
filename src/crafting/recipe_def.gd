class_name RecipeDef
extends Resource
## Một công thức: tốn gì, ra gì, làm ở đâu.

@export var id: StringName
@export var output: StringName ## id trong ItemCatalog hoặc FoodCatalog
@export_range(1, 99) var count := 1
@export var station: StringName ## rỗng = làm bằng tay ở đâu cũng được
@export var category: StringName = &"tools"
@export var seconds := 1.0
@export var cost: Dictionary[StringName, int] = {}
