class_name FoeDef
extends CreatureDef
## CreatureDef cộng thêm các số chỉ mô-đun sinh vật cần.

@export_group("Đòn đánh")
@export var attacks: Array[AttackDef] = [] ## chỉ dùng cho style melee
@export var shot_stagger := 14.0
@export var aim_time := Vector2(0.45, 0.9) ## giữ cung căng bao lâu trước khi bắn
@export_range(0, 1) var lead := 0.7 ## phần bù chuyển động của mục tiêu; < 1 để đổi hướng là né được

@export_group("Phản ứng")
@export var flinch_threshold := 12.0 ## cú đánh yếu hơn mức này không làm khựng
@export var armored_swing := false ## đang vung thì không bị khựng, chỉ bị choáng
@export var flinch_immunity := 1.6 ## giây miễn khựng sau mỗi lần khựng, chống khoá đòn
@export var memory := 7.0 ## giây còn đuổi sau khi mất dấu
@export var alert_range := 15.0
@export var home_heal := 0.12 ## phần máu hồi mỗi giây khi đã về nhà

@export_group("Linh hồn đồng minh")
@export var follow_distance := 2.4
@export var guard_range := 14.0
@export var teleport_distance := 26.0

@export_group("Hình")
@export var spawn_clip: StringName = &"" ## clip xuất hiện: rise, howl
@export var fades := false ## linh hồn: hiện và tan bằng độ trong suốt thay vì chìm xuống đất
@export var bar_height := 2.15
