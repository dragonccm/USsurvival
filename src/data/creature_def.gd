class_name CreatureDef
extends Resource
## Quái vật hoặc linh hồn đồng minh.

@export var id: StringName
@export var display_name: String
@export_file("*.glb") var model_path: String
@export var faction: StringName = &"undead"
@export var max_health := 60.0
@export var resist: Dictionary[StringName, float] = {} ## hệ số: >1 yếu, <1 kháng
@export var body_radius := 0.38
@export var body_height := 1.8
@export var walk_speed := 1.3
@export var run_speed := 4.0
@export var turn_speed := 6.0

@export_group("Giác quan")
@export var sight_range := 18.0
@export var sight_arc_deg := 130.0
@export var hearing_range := 6.0
@export var leash_range := 45.0
@export var patrol_radius := 9.0

@export_group("Tấn công")
@export_enum("melee", "ranged") var style: String = "melee"
@export var damage: Dictionary[StringName, float] = {&"slash": 12.0}
@export var attack_range := 1.9
@export var keep_distance := 0.0 ## cung thủ lùi lại khi bị áp sát hơn mức này
@export var attack_cooldown := 1.6
@export var hit_time := 0.6
@export var knockback := 2.0
@export var projectile_speed := 26.0

@export_group("Choáng")
@export var stagger_limit := 60.0
@export var stagger_decay := 12.0 ## mỗi giây
@export var stagger_time := 2.2

@export var drops: Dictionary[StringName, float] = {} ## id món ăn hoặc vật liệu -> xác suất rơi
