class_name PieceDef
extends Resource
## Một mảnh nhà. Toạ độ cục bộ khớp gốc của model cùng tên trong homestead.glb (mặt trước là -Z).

enum Place {
	FOUNDATION, ## đặt trên đất, mặt sàn nằm trên chỗ đất cao nhất
	FRAME, ## bám điểm nối của mảnh khác hoặc cắm xuống đất
	FLOOR, ## đồ đạc: đứng trên sàn hoặc trên đất, đặt chỗ nào cũng được
	WALL, ## treo lên tường
	HOST, ## chỉ lắp vào đúng một loại mảnh (cửa vào khung cửa)
}

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var category := 0 ## thứ tự trong PieceCatalog.CATEGORIES
@export var place := Place.FRAME
@export var host: StringName ## chỉ dùng với Place.HOST
@export var cost: Dictionary[StringName, int] = {}

@export_group("Hình khối")
@export var model: StringName ## node trong homestead.glb; rỗng thì mảnh tự dựng hình (bếp lửa)
@export var snaps: PackedVector3Array ## điểm nối
@export var contact_at := Vector3.ZERO ## khối bao dùng để tìm mảnh chạm nhau và chỗ vướng
@export var contact_size := Vector3.ONE
@export var contact_pitch := 0.0 ## độ, xoay quanh trục X (mái, cầu thang)
@export var boxes: PackedVector3Array ## va chạm: từng cặp (tâm, kích thước); rỗng thì đi xuyên qua được
@export var box_pitch := 0.0 ## độ, chung cho mọi khối va chạm

@export_group("Độ vững")
@export var loss_up := 12.0 ## mất bao nhiêu khi đứng trên mảnh khác (đất = 100)
@export var loss_side := 26.0 ## mất bao nhiêu khi bám ngang hoặc treo xuống
@export var bears := true ## có đỡ được mảnh khác không

@export_group("Đồ đạc")
@export var is_roof := false
@export var face_out := false ## tự quay lưng về phía mảnh nó bám vào (đầu rồng)
@export var auto_turn := true ## khi bám điểm nối thì tự chọn hướng khít nhất
@export var small := false ## ở xa không cần vẽ
@export var comfort_kind: StringName
@export var comfort_points := 0


func size_across() -> float:
	return maxf(contact_size.x, contact_size.z)
