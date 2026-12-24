class_name JotunnMove
extends Resource
## Một đòn của Jötunn: số liệu để chọn đòn và ra đòn; cách đòn diễn ra nằm ở JotunnMoves.

@export var id: StringName
@export var clip: StringName
@export var hit_time := 1.0 ## giây trong clip lúc đòn trúng; phải khớp tools/blender/jotunn_anim.py
@export var lock := 0.35 ## giây trước khi trúng thì thôi xoay theo người chơi: khoảng để né
@export var weight := 1.0
@export_range(1, 3) var from_phase := 1
@export_range(1, 3) var to_phase := 3
@export var distance := Vector2(0.0, 6.0) ## chỉ chọn khi người chơi ở trong khoảng này
@export var cooldown := 4.0
@export var rest := 0.9 ## giây đứng thở sau đòn: lúc người chơi phản công

@export_group("Trúng đòn")
@export var damage: Dictionary[StringName, float] = {}
@export var radius := 2.5 ## bán kính vùng trúng, hoặc nửa bề rộng của vệt
@export var stagger := 30.0
@export var knockback := 8.0
@export var can_parry := false
@export var status: EffectDef
