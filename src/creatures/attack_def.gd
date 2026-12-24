class_name AttackDef
extends Resource
## Một đòn cận chiến của sinh vật. Sát thương gốc lấy từ CreatureDef.damage.

@export var clip: StringName = &"attack"
@export var hit_time := 0.6 ## giây từ đầu clip tới lúc trúng, phải khớp hoạt ảnh
@export var recover := 0.7 ## giây đứng hở sau cú đánh, để người chơi phản công
@export var damage_scale := 1.0
@export var stagger := 20.0
@export var knockback_scale := 1.0
@export var reach := 1.9
@export var arc_deg := 85.0
@export var lunge := 0.0 ## m/s lao tới ngay trước khi trúng
@export var weight := 1.0 ## xác suất tương đối khi chọn đòn
