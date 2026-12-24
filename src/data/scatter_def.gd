class_name ScatterDef
extends Resource
## Một loại vật rải trên địa hình (cây, đá, cỏ), vẽ bằng MultiMesh theo chunk.

enum Facing { RANDOM, WINDSWEPT, DOWNHILL }

@export var id: StringName
@export_file("*.glb") var model_path: String
@export var per_hectare := 60.0
@export var min_height := 1.5
@export var max_height := 60.0
@export var min_slope_deg := 0.0 ## > 0: chỉ mọc trên sườn dốc
@export var max_slope_deg := 32.0
@export var scale_range := Vector2(0.85, 1.25)
@export_range(0, 1) var cluster := 0.5 ## 0 = rải đều, 1 = tụ thành cụm theo noise
@export_range(0, 1) var edge := 0.0 ## 1 = chỉ mọc ở bìa rừng và quanh trảng trống
@export var facing := Facing.RANDOM
@export var view_distance := 160.0
@export var lod_distance := 38.0 ## xa hơn thì vẽ lod1, nếu model có
@export var cast_shadow := true
@export var collision_radius := 0.0 ## 0 = đi xuyên qua
@export var collision_height := 4.0 ## < 2.5: vật thấp, nằm nghiêng theo dốc
@export var collision_length := 0.0 ## > 0: hộp dài nằm dọc trục Z của model (thân cây đổ)
@export var collision_posts: PackedVector3Array = [] ## (x, z, bán kính) các trụ ở cỡ 1, thay cho một trụ giữa: vòm đá chui qua được
@export var afloat := false ## nằm trên mặt nước thay vì trên đáy
