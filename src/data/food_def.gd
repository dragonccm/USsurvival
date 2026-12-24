class_name FoodDef
extends Resource
## Món ăn hoặc rượu: cộng giới hạn và tốc độ hồi trong một khoảng thời gian. Tối đa 3 món khác nhau.
## Thuốc (potion): uống vào có tác dụng ngay, không chiếm chỗ trong bụng, uống dồn phải chờ.

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var icon: StringName
@export var tint := Color.WHITE
@export var max_health := 0.0
@export var max_stamina := 0.0
@export var max_aether := 0.0
@export var health_regen := 0.0 ## cộng thêm mỗi giây
@export var stamina_regen := 0.0
@export var aether_regen := 0.0
@export var duration := 600.0

@export_group("Thuốc")
@export var potion := false
@export var heal := 0.0 ## máu hồi ngay
@export var effect: EffectDef
@export var cures: Array[StringName] = [] ## trạng thái xấu được gỡ
