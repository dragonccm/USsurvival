class_name PlantTrim
extends RefCounted
## Tìm cây cỏ nằm trong chỗ vừa dọn. Hàng nghìn khóm nên quét ở luồng phụ; luồng chính chỉ xoá theo danh sách.

var task_id := -1
var mask: PackedByteArray
var spread: Dictionary[int, float] = {} ## slot -> tầm xoè của bụi ở cỡ 1; cỏ là 0
var buffers: Dictionary[Vector2i, PackedFloat32Array] = {} ## bản sao, xem TerrainChunk.kept
var gone: Dictionary[Vector2i, PackedInt32Array] = {} ## kết quả: những instance phải xoá


func run() -> void:
	const STRIDE := ChunkBuilder.FLOATS_PER_INSTANCE
	for key in buffers:
		var buffer := buffers[key]
		var reach: float = spread[key.x]
		var hits := PackedInt32Array()
		for i in range(0, buffer.size(), STRIDE):
			var x := buffer[i + 3]
			var z := buffer[i + 11]
			var hit := ClearMask.covers(mask, x, z) if reach == 0.0 else ClearMask.touches(mask, x, z, reach * absf(buffer[i + 5]))
			if hit and buffer[i + 5] != 0.0: # cỡ 0 là đã xoá từ trước
				hits.append(i / STRIDE)
		if not hits.is_empty():
			gone[key] = hits
