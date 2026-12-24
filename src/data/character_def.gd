class_name CharacterDef
extends Resource
## Chỉ số gốc và cảm giác điều khiển của nhân vật. Chỉnh trong data/characters/*.tres.

@export_group("Chỉ số")
@export var max_health := 50.0
@export var max_stamina := 100.0
@export var max_aether := 50.0
@export var health_regen := 0.5
@export var stamina_regen := 18.0
@export var aether_regen := 1.5
@export var stamina_regen_delay := 0.9

@export_group("Di chuyển")
@export var walk_speed := 2.2
@export var run_speed := 5.0
@export var sprint_speed := 7.6
@export var acceleration := 28.0
@export var air_control := 0.25
@export var turn_speed := 12.0
@export var jump_velocity := 6.2
@export var gravity_scale := 1.7
@export var coyote_time := 0.12
@export var jump_buffer := 0.12
@export var swim_speed := 2.6

@export_group("Thể lực")
@export var sprint_cost := 9.0 ## mỗi giây
@export var jump_cost := 10.0
@export var dodge_cost := 16.0
@export var swim_cost := 4.0

@export_group("Né lộn")
@export var dodge_speed := 9.0
@export var dodge_time := 0.62
@export var iframe_start := 0.05
@export var iframe_end := 0.38
