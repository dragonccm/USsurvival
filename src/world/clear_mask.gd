class_name ClearMask
extends RefCounted
## Chỗ đã dọn cây cỏ trong một chunk: một byte cho mỗi ô nửa mét. Mảng rỗng = chưa dọn gì.
## Tra một phép tính bất kể nhà có bao nhiêu mảnh, và dọn trùng chỗ thì biết ngay.

const CELL := 0.5
const SIDE := int(ChunkBuilder.SIZE / CELL)


## Đánh dấu hình tròn (toạ độ trong chunk). false nếu chỗ đó đã trống từ trước.
static func stamp(mask: PackedByteArray, at: Vector2, radius: float) -> bool:
	if mask.is_empty():
		mask.resize(SIDE * SIDE)
	var reach := radius + CELL * 0.71 # nửa đường chéo ô: không khóm nào trong vòng bị sót
	var fresh := false
	for j in range(maxi(floori((at.y - reach) / CELL), 0), mini(ceili((at.y + reach) / CELL), SIDE)):
		var dz := (j + 0.5) * CELL - at.y
		var half := sqrt(maxf(reach * reach - dz * dz, 0.0))
		for i in range(maxi(roundi((at.x - half) / CELL), 0), mini(roundi((at.x + half) / CELL), SIDE)):
			if mask[j * SIDE + i] == 0:
				mask[j * SIDE + i] = 1
				fresh = true
	return fresh


static func covers(mask: PackedByteArray, x: float, z: float) -> bool:
	if mask.is_empty():
		return false
	return mask[clampi(int(z / CELL), 0, SIDE - 1) * SIDE + clampi(int(x / CELL), 0, SIDE - 1)] != 0


## Bụi rậm xoè rộng hơn gốc của nó: cành thò vào nền nhà cũng tính.
static func touches(mask: PackedByteArray, x: float, z: float, spread: float) -> bool:
	return covers(mask, x, z) or (not mask.is_empty() and spread > 0.0 and (
			covers(mask, x - spread, z) or covers(mask, x + spread, z) or covers(mask, x, z - spread) or covers(mask, x, z + spread)))
