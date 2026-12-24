class_name ChunkJob
extends RefCounted
## Gói vào/ra của một lượt dựng chunk trên luồng phụ.
## Luồng chính không đụng vào phần kết quả cho tới khi task báo xong.

var coord: Vector2i
var lod: int
var with_coarse: bool ## dựng cây/đá (chỉ cần một lần cho mỗi chunk)
var with_fine: bool ## dựng cỏ (chỉ với LOD0)
var cleared: PackedByteArray ## ClearMask: chỗ đã dọn để xây (bản chụp của PlantLedger)
var felled: Dictionary = {} ## spot_key của cây, đá đã bị đốn (bản chụp)
var dug: Dictionary = {} ## đỉnh lưới đã đào đắp -> độ lệch (bản chụp của DugSoil)
var dug_version := 0
var cancelled := false ## luồng chính đặt; luồng phụ thấy thì nghỉ sớm
var task_id := -1

var arrays: Array = []
var heights: PackedFloat32Array ## lưới 65x65 đã tính cả đào đắp, chỉ có ở LOD0
var min_height := 0.0
var max_height := 0.0
var buffers: Dictionary = {} ## Vector2i(slot, ô) -> PackedFloat32Array của MultiMesh
var colliders: Array[Dictionary] = [] ## {slot, index, key, position, scale, basis}
var saplings: Array[Dictionary] = [] ## như trên, cây non đi xuyên qua được nhưng vẫn chặt được
var stumps: Array[Dictionary] = [] ## như trên, cây đã đốn
var shades: PackedVector3Array = [] ## (x, z, bán kính) trong chunk: chỗ đất sẫm dưới gốc cây, bụi, đá; vào nếu with_coarse = false, ngược lại là ra
