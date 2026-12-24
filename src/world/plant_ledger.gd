class_name PlantLedger
extends RefCounted
## Sổ những gì người chơi đã làm với cây cỏ: gốc đã đốn (ghi vào WorldState.felled) và chỗ đã dọn để xây.
## Chỉ luồng chính đụng vào; mỗi ChunkJob mang theo bản chụp riêng.

const REGROW_DAYS := 4.0
const EDGE := 0.06 ## m; khoá làm tròn tới dm nên cây sát mép có thể mang số của chunk bên cạnh

var occupied: Callable ## (at: Vector2) -> bool: có nhà quanh đó thì cây chưa mọc lại. Building gán

var _state: WorldState
var _felled: Dictionary[Vector2i, Dictionary] = {} ## chunk -> {spot_key: true}
var _masks: Dictionary[Vector2i, PackedByteArray] = {}


func _init(state: WorldState) -> void:
	_state = state
	for key in state.felled:
		_index(key)


func today() -> float:
	return _state.day + _state.time_of_day / WorldState.HOURS


func fell(key: Vector2i) -> void:
	_state.felled[key] = today()
	_index(key)


func mask_of(coord: Vector2i) -> PackedByteArray:
	return _masks.get(coord, PackedByteArray())


## Trả về các chunk có chỗ mới trống.
func clear(at: Vector2, radius: float) -> Array[Vector2i]:
	var changed: Array[Vector2i] = []
	var reach := Vector2.ONE * (radius + ClearMask.CELL)
	var from := Vector2i(((at - reach) / ChunkBuilder.SIZE).floor())
	var to := Vector2i(((at + reach) / ChunkBuilder.SIZE).floor())
	for z in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			var coord := Vector2i(x, z)
			var mask := mask_of(coord)
			if ClearMask.stamp(mask, at - Vector2(coord) * ChunkBuilder.SIZE, radius):
				_masks[coord] = mask
				changed.append(coord)
	return changed


## Chụp lại cho luồng phụ: từ đây hai bên không còn chung dữ liệu.
func brief(job: ChunkJob) -> void:
	job.cleared = mask_of(job.coord).duplicate()
	job.felled = (_felled.get(job.coord, {}) as Dictionary).duplicate()


func felled_in(coord: Vector2i) -> Array:
	return (_felled.get(coord, {}) as Dictionary).keys()


func felled_chunks() -> Array[Vector2i]:
	return _felled.keys()


## Xoá sổ những cây đã đủ ngày mọc lại, trừ chỗ đã dọn làm nền nhà. true nếu có cây mọc lại.
func regrow(coord: Vector2i) -> bool:
	var grown := false
	var now := today()
	var mask := mask_of(coord)
	var spots: Dictionary = _felled.get(coord, {})
	for key: Vector2i in spots.keys():
		var local := Vector2(key) / 10.0 - Vector2(coord) * ChunkBuilder.SIZE
		if now - float(_state.felled.get(key, -INF)) < REGROW_DAYS or ClearMask.touches(mask, local.x, local.y, 1.0):
			continue
		if occupied.is_valid() and occupied.call(Vector2(key) / 10.0):
			continue
		_state.felled.erase(key)
		spots.erase(key)
		grown = true
	if spots.is_empty():
		_felled.erase(coord)
	return grown


func _index(key: Vector2i) -> void:
	for side: Vector2 in [Vector2(-EDGE, -EDGE), Vector2(EDGE, -EDGE), Vector2(-EDGE, EDGE), Vector2(EDGE, EDGE)]:
		var coord := Vector2i(((Vector2(key) / 10.0 + side) / ChunkBuilder.SIZE).floor())
		if not _felled.has(coord):
			_felled[coord] = {}
		_felled[coord][key] = true
