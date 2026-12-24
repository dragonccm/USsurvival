class_name EffectDef
extends Resource
## Trạng thái có thời hạn: Ấm Bụng, Ướt, Tê Cóng, Cháy...
## modifiers là hệ số nhân; khoá dùng chung: stamina_regen, aether_regen, health_regen, move_speed, xp,
## và "resist_<loại>" (vd resist_fire 0.8 = nhận 80% sát thương lửa).

@export var id: StringName
@export var display_name: String
@export var icon: StringName ## tên hình vẽ trong HUD
@export var harmful := false
@export var duration := 60.0
@export var modifiers: Dictionary[StringName, float] = {}
@export var damage_per_second: Dictionary[StringName, float] = {}
