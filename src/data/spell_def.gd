class_name SpellDef
extends Resource
## Một phép. behavior chọn lớp xử lý trong src/magic; còn lại là số liệu.

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export_enum("nguyên tố", "hộ mệnh", "triệu hồi") var school: String = "nguyên tố"
@export var behavior: StringName ## chain_lightning | projectile | ward | summon
@export var icon: StringName
@export var color := Color.WHITE
@export var aether_cost := 15.0
@export var cooldown := 2.0
@export var cast_time := 0.35 ## giây từ lúc bấm tới lúc phép bật ra
@export var damage: Dictionary[StringName, float] = {}
@export var stagger := 0.0
@export var power := 0.0 ## lượng hấp thụ của khiên, bán kính nổ... tuỳ behavior
@export var reach := 20.0
@export var duration := 0.0
@export var count := 1 ## số lần nảy, số linh hồn...
@export var status: EffectDef
@export var summon_id: StringName
