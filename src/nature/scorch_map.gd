class_name ScorchMap
extends RefCounted
## Đất đã cháy: ô 1 m -> ngày cháy, trong WorldState.scorched. Đen nửa ngày đầu rồi cỏ mọc lại dần.

const HOLD := 0.5 ## ngày
const HEAL := 3.0 ## ngày từ lúc bắt đầu liền tới khi sạch
const TILE := 16
const GRAIN := 8.0 ## khi lưu, ngày cháy làm tròn tới 1/8 ngày để các ô cùng đám gộp chung


static func amount(burnt_day: float, today: float) -> float:
	return clampf(1.0 - (today - burnt_day - HOLD) / HEAL, 0.0, 1.0)


## [[x, z, ngày, mặt nạ 32 byte ở dạng base64], ...] theo mảnh 16 m: cả nghìn ô vẫn chỉ vài chục mục.
static func pack(scorched: Dictionary[Vector2i, float]) -> Array:
	var tiles: Dictionary[Vector3i, PackedByteArray] = {}
	for v in scorched:
		var tile := Vector2i((Vector2(v) / TILE).floor())
		var key := Vector3i(tile.x, tile.y, floori(scorched[v] * GRAIN))
		if not tiles.has(key):
			var blank := PackedByteArray()
			blank.resize(32)
			tiles[key] = blank
		var local := v - tile * TILE
		var bit := local.y * TILE + local.x
		tiles[key][bit >> 3] |= 1 << (bit & 7)
	var out: Array = []
	for key in tiles:
		out.append([key.x, key.y, key.z / GRAIN, Marshalls.raw_to_base64(tiles[key])])
	return out


static func unpack(data: Variant) -> Dictionary[Vector2i, float]:
	var out: Dictionary[Vector2i, float] = {}
	if not data is Array:
		return out
	for entry: Variant in data:
		if not entry is Array or entry.size() != 4 or not entry[3] is String:
			continue
		var mask := Marshalls.base64_to_raw(entry[3])
		if mask.size() != 32:
			continue
		var corner := Vector2i(int(entry[0]), int(entry[1])) * TILE
		for bit in TILE * TILE:
			if mask[bit >> 3] & (1 << (bit & 7)):
				out[corner + Vector2i(bit % TILE, bit / TILE)] = float(entry[2])
	return out
