class_name JotunnDef
extends FoeDef
## Số liệu riêng của boss, cộng thêm vào FoeDef.

@export_group("Boss")
@export_multiline var title := ""
@export var moves: Array[JotunnMove] = []
@export var phase_at := Vector2(0.66, 0.33) ## phần máu bắt đầu giai đoạn 2 và 3
@export var tempo := Vector3(1.0, 1.07, 1.14) ## nhịp đòn theo giai đoạn
@export var pace := Vector3(2.5, 2.9, 3.4) ## m/s theo giai đoạn
@export var stand_off := 3.1 ## m tính từ tâm: đứng cách người chơi chừng này để ra đòn
@export var parry_stagger := 85.0 ## phần thanh choáng được cộng khi bị đỡ chuẩn
@export var heart_bonus := 1.25 ## sát thương nhận thêm khi tim đã lộ
@export var guard_factor := 0.4 ## sát thương nhận trong lúc gầm chuyển giai đoạn
