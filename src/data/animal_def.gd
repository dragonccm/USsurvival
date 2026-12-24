class_name AnimalDef
extends FoeDef
## Thú rừng. Dùng lại số liệu máu, giác quan, đòn đánh của FoeDef; drops ở đây là số món trung bình (2.5 = hai hoặc ba).

@export_enum("herd", "fox", "wolf", "bull") var temper: String = "herd"

@export_group("Cảnh giác")
@export var alert_walk := 11.0 ## m: kẻ đi bộ tới gần chừng này thì ngẩng đầu nhìn
@export var alert_run := 26.0 ## kẻ chạy nước rút thì nghe từ xa hơn
@export_range(0, 1) var bolt_part := 0.55 ## gần hơn phần này của tầm cảnh giác thì chạy ngay
@export var patience := Vector2(2.0, 4.0) ## giây đứng nhìn trước khi quyết định
@export var settle_range := 46.0 ## cách kẻ đe doạ chừng này thì dừng chạy

@export_group("Nhịp sống")
@export var stray := 9.0 ## m quanh con đầu đàn
@export var graze_time := Vector2(5.0, 12.0)
@export var leaps := false ## vừa chạy trốn vừa phóng qua bụi

@export_group("Hình thú")
@export var body_length := 1.6 ## để nghiêng thân theo dốc
@export var night_glow := 0.0 ## năng lượng phát sáng của gạc lúc nửa đêm
@export var day_glow := 0.0
@export var corpse_time := 16.0
