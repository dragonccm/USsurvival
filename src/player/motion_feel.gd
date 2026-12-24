class_name MotionFeel
extends Resource
## Cảm giác di chuyển: sức nặng, độ nghiêng, hướng nhìn, áo choàng, camera. Chỉnh trong data/characters/*_motion.tres.

@export_group("Đà")
@export var deceleration := 22.0 ## m/s²; nhỏ hơn gia tốc một chút để dừng có sức nặng
@export var turn_sharpness := 19.0 ## lò xo xoay thân khi đứng hoặc đi chậm
@export var turn_sharpness_sprint := 12.0 ## nước rút thì cua rộng hơn
@export var turn_rate_max := 15.0 ## radian/giây

@export_group("Thân")
@export var lean_per_accel := 0.42 ## độ nghiêng cho mỗi m/s²
@export var lean_max := 10.0
@export var lean_rate := 9.0
@export var lean_whole_body := 0.4 ## phần nghiêng cả người, còn lại dồn vào lưng
@export var look_yaw_max := 62.0
@export var look_pitch_max := 24.0
@export var look_rate := 7.0
@export var breath_angle := 1.1
@export var breath_tired := 2.6 ## hệ số thở khi cạn thể lực
@export var flinch_kick := 5.0 ## radian/giây khi trúng đòn
@export var fidget_after := 9.0 ## giây đứng yên trước khi làm động tác nghỉ
@export var pivot_rate := 1.2 ## radian/giây; xoay tại chỗ nhanh hơn mức này thì bước chân theo

@export_group("Áo choàng")
@export var cape_accel := 1.0 ## độ cho mỗi m/s²
@export var cape_turn := 4.0 ## độ cho mỗi radian/giây
@export var cape_max := 24.0

@export_group("Camera")
@export var camera_follow := 12.0
@export var camera_sprint_pull := 0.35 ## m lùi thêm khi nước rút
@export var camera_bank := 0.07 ## độ nghiêng cho mỗi m/s² ngang
@export var camera_land_dip := 0.022 ## m cho mỗi m/s lúc chạm đất
