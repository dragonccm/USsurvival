class_name DugSoil
extends RefCounted
## Đất người chơi đã đào hoặc đắp: độ lệch (m) so với đất tự nhiên ở từng đỉnh lưới 1 m, ghi trong WorldState.dug.
## IslandGenerator không biết gì về lớp này: cây cối và địa danh vẫn mọc đúng chỗ theo đất tự nhiên.
## Chỉ luồng chính đụng vào; mỗi ChunkJob mang theo bản chụp riêng.

const DEEPEST := 3.0
const HIGHEST := 2.0
const SLUMP := 0.95 ## m mỗi mét: dốc hơn thì đất lở xuống, nên luôn đi bộ ra khỏi hố được
const BED := -1.8 ## không đào sâu hơn mức này so với mặt biển
const MARGIN := 8 ## m quanh chunk: pháp tuyến ở mép của LOD thưa nhất nhìn xa chừng ấy
const LEAST := 0.02 ## lệch ít hơn thì coi như chưa đụng tới

var _state: WorldState
var _by_chunk: Dictionary[Vector2i, Dictionary] = {} ## chunk -> {đỉnh: độ lệch}, tính cả vành MARGIN
var _versions: Dictionary[Vector2i, int] = {}


func _init(state: WorldState) -> void:
	_state = state
	for v in state.dug:
		_index(v, state.dug[v])


func offset(v: Vector2i) -> float:
	return _state.dug.get(v, 0.0)


func is_empty() -> bool:
	return _state.dug.is_empty()


## Độ lệch trên mặt tam giác, cùng cách chia ô với IslandGenerator.surface_height.
func surface(x: float, z: float) -> float:
	if _state.dug.is_empty():
		return 0.0
	var at := Vector2i(floori(x), floori(z))
	var fx := x - at.x
	var fz := z - at.y
	var a := offset(at)
	var c := offset(at + Vector2i.ONE)
	if fx > fz:
		var b := offset(at + Vector2i(1, 0))
		return a + (b - a) * fx + (c - b) * fz
	var d := offset(at + Vector2i(0, 1))
	return a + (c - d) * fx + (d - a) * fz


func version_of(coord: Vector2i) -> int:
	return _versions.get(coord, 0)


func brief(job: ChunkJob) -> void:
	job.dug_version = version_of(job.coord)
	if _by_chunk.has(job.coord):
		job.dug = _by_chunk[job.coord].duplicate()


## Nhát xẻng tròn. depth > 0 đào xuống, < 0 đắp lên. natural(v) là cao độ tự nhiên, locked(v) là đỉnh không được đụng.
## Trả về đỉnh -> phần cao độ vừa đổi.
func stroke(at: Vector2, radius: float, depth: float, natural: Callable, locked: Callable) -> Dictionary[Vector2i, float]:
	var was: Dictionary[Vector2i, float] = {}
	var frontier: Array[Vector2i] = []
	var from := Vector2i((at - Vector2.ONE * radius).ceil())
	var to := Vector2i((at + Vector2.ONE * radius).floor())
	for z in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			var v := Vector2i(x, z)
			var share := 1.0 - at.distance_squared_to(v) / (radius * radius)
			if share <= 0.0 or locked.call(v):
				continue
			if _assign(v, offset(v) - depth * share, natural, was):
				frontier.append(v)
	# Đất lở: đỉnh bên cạnh chênh quá thì tụt (khi đào) hoặc dâng (khi đắp) theo.
	var guard := 0
	while not frontier.is_empty() and guard < 400:
		guard += 1
		var v: Vector2i = frontier.pop_front()
		var mine := offset(v)
		for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := v + side
			var theirs := offset(next)
			var want := minf(theirs, mine + SLUMP) if depth > 0.0 else maxf(theirs, mine - SLUMP)
			if absf(want - theirs) < 0.001 or locked.call(next):
				continue
			if _assign(next, want, natural, was):
				frontier.append(next)
	var changed: Dictionary[Vector2i, float] = {}
	for v in was:
		var now := offset(v)
		if absf(now) < LEAST:
			_state.dug.erase(v)
			now = 0.0
		_index(v, now)
		if now != was[v]:
			changed[v] = now - was[v]
	return changed


## Các chunk có đỉnh vừa đổi nằm trong lưới 65x65 của mình hoặc sát mép (pháp tuyến).
static func chunks_of(changed: Dictionary[Vector2i, float]) -> Dictionary[Vector2i, Rect2i]:
	var out: Dictionary[Vector2i, Rect2i] = {}
	for v in changed:
		for side: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
			var coord := Vector2i((Vector2(v + side) / ChunkBuilder.SIZE).floor())
			var here := Rect2i(v, Vector2i.ZERO)
			out[coord] = out[coord].merge(here) if out.has(coord) else here
	return out


## Cộng lớp đào đắp vào lưới độ cao của ChunkBuilder (rộng hơn chunk một ô mỗi phía). Gọi trên luồng phụ.
static func raise(grid: PackedFloat32Array, dug: Dictionary, coord: Vector2i, step: int) -> PackedFloat32Array:
	if dug.is_empty():
		return grid
	var out := grid.duplicate()
	var side := ChunkBuilder.SIZE / step + 3
	for v: Vector2i in dug:
		var local := v - coord * ChunkBuilder.SIZE
		if posmod(local.x, step) != 0 or posmod(local.y, step) != 0:
			continue
		var i := local.x / step + 1
		var j := local.y / step + 1
		if i >= 0 and j >= 0 and i < side and j < side:
			out[j * side + i] += dug[v]
	return out


## Phẳng thành [x, z, mm, x, z, mm, ...]: gọn khi ghi JSON.
static func pack(dug: Dictionary[Vector2i, float]) -> Array:
	var out: Array = []
	for v in dug:
		out.append_array([v.x, v.y, roundi(dug[v] * 1000.0)])
	return out


static func unpack(data: Variant) -> Dictionary[Vector2i, float]:
	var out: Dictionary[Vector2i, float] = {}
	if data is Array:
		for i in range(0, (data as Array).size() - 2, 3):
			var off := float(data[i + 2]) / 1000.0
			if is_finite(off) and absf(off) >= LEAST * 0.5:
				out[Vector2i(int(data[i]), int(data[i + 1]))] = clampf(off, -DEEPEST, HIGHEST)
	return out


func _assign(v: Vector2i, want: float, natural: Callable, was: Dictionary[Vector2i, float]) -> bool:
	var ground: float = natural.call(v)
	var now := offset(v)
	# Đất tự nhiên vốn đã thấp hơn BED thì chỉ được đắp lên.
	var next := clampf(want, -DEEPEST, HIGHEST)
	if next < now:
		next = minf(maxf(next, BED - ground), now)
	if absf(next - now) < 0.001:
		return false
	if not was.has(v):
		was[v] = now
	_state.dug[v] = next
	return true


func _index(v: Vector2i, off: float) -> void:
	var from := Vector2i((Vector2(v - Vector2i.ONE * MARGIN) / ChunkBuilder.SIZE).floor())
	var to := Vector2i((Vector2(v + Vector2i.ONE * MARGIN) / ChunkBuilder.SIZE).floor())
	for z in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			var coord := Vector2i(x, z)
			if not _by_chunk.has(coord):
				_by_chunk[coord] = {}
			if off == 0.0:
				_by_chunk[coord].erase(v)
			else:
				_by_chunk[coord][v] = off
			_versions[coord] = version_of(coord) + 1
