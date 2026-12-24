class_name ProjectileSpellDef
extends SpellDef
## Đạn phép nổ. power = bán kính nổ (m), reach = quãng bay tối đa.

@export var speed := 32.0
@export var hit_radius := 0.5 ## đạn sượt cách thân mục tiêu chừng này là trúng
@export var knockback := 5.0
@export_range(0, 1) var edge_damage := 0.4 ## phần sát thương ở rìa vụ nổ
