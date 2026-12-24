class_name GearDef
extends Resource
## Đồ mặc. modifiers dùng cùng khoá với EffectDef (resist_<loại>, stamina_regen, move_speed...);
## shorten rút ngắn trạng thái xấu: id hiệu ứng -> phần thời gian còn lại.

@export var id: StringName
@export var slot: StringName ## head, body, back, feet, neck
@export var modifiers: Dictionary[StringName, float] = {}
@export var shorten: Dictionary[StringName, float] = {}
@export var max_health := 0.0
@export var max_stamina := 0.0
@export var warmth := 0.0 ## 0..1: chống rét, vùng lạnh hỏi PlayerState.warmth()
