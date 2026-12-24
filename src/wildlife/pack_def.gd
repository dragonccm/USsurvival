class_name PackDef
extends Resource
## Một kiểu bầy: gồm những con nào, sống ở đâu, đảo có bao nhiêu bầy.

@export var id: StringName
@export var leader: StringName ## để trống thì con đầu tiên dẫn đàn
@export var members: Dictionary[StringName, Vector2i] = {} ## id thú -> (ít nhất, nhiều nhất)
@export var count := 6 ## số bầy trên cả đảo
@export var biomes := Vector3(1, 1, 0) ## xác suất nhận chỗ ở (đồng cỏ, rừng, cao nguyên)
@export var lands: PackedFloat32Array = [] ## trọng số vùng đất nối thêm: đầm lầy, thảo nguyên khô, cát, ốc đảo, đất than hồng; rỗng thì bỏ qua
@export var spacing := 70.0 ## m giữa hai bầy cùng kiểu
@export var min_from_start := 60.0
@export var greeting_ring := Vector2.ZERO ## khác 0: bầy đầu tiên nằm trong vành này quanh điểm xuất phát
@export var home_range := 24.0 ## m, đàn lang thang quanh chỗ ở
@export var return_days := 1.0 ## bầy bị săn thì bao lâu sau có con mới
@export var night_hunter := false ## ban đêm đi săn
