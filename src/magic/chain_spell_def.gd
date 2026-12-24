class_name ChainSpellDef
extends SpellDef
## Sét nảy. count = số lần nảy sau mục tiêu đầu, power = tầm nảy (m), reach = tầm mục tiêu đầu.

@export_range(0, 1) var falloff := 0.75 ## sát thương còn lại sau mỗi lần nảy
@export var wet_bonus := 1.35 ## nhân thêm khi mục tiêu đứng dưới mưa; bằng mức resist_lightning của trạng thái Ướt
@export var aim_assist_deg := 9.0 ## lệch tâm ngắm chừng này vẫn bắt được mục tiêu
