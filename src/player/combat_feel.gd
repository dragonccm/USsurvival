class_name CombatFeel
extends Resource
## Cảm giác chiến đấu của người chơi. Chỉnh trong data/characters/*_feel.tres.

@export_group("Vung vũ khí")
@export var combo_grace := 0.4 ## sau khi ra đòn xong còn chừng này giây để nối nhát kế
@export var swing_move_factor := 0.35
@export var swing_turn_speed := 22.0
@export var swing_turn_time := 0.16 ## chỉ bẻ hướng được ở đầu nhát, sau đó đòn đã cam kết
@export var lunge_speed := 2.4
@export var lunge_time := 0.16 ## bước tới ngay trước lúc lưỡi rìu chạm
@export var hit_stop := 0.07
@export var hit_shake := 0.22

@export_group("Khiên")
@export var block_move_factor := 0.45
@export var block_turn_speed := 30.0
@export var block_shake := 0.18
@export var parry_rearm := 0.45 ## khiên phải hạ đủ lâu thì lần giơ sau mới đỡ chuẩn được
@export var parry_stop := 0.11
@export var guard_break_time := 1.3

@export_group("Trúng đòn")
@export var stagger_limit := 60.0
@export var stagger_decay := 14.0 ## mỗi giây
@export var stagger_time := 0.95
@export var hurt_shake := 0.4
@export var shove_time := 0.18 ## thời gian đà bị đẩy lùi lấn át điều khiển

@export_group("Phép")
@export var cast_move_factor := 0.5
