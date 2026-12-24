class_name Stability
extends RefCounted
## Độ vững như Valheim: đất cho 100, mỗi lần truyền sang mảnh khác thì hao bớt; hao hết là đổ.
## Lời giải là đường truyền ít hao nhất từ mặt đất nên không phụ thuộc thứ tự dựng.

const CELL := 4.0 ## m
const REACH := 2.0 ## m, nửa bề dài lớn nhất của một mảnh
const GAP := 0.07 ## hai mảnh cách nhau chừng này vẫn coi là chạm
const ON_TOP := 0.4 ## mặt trên của cái đỡ được cao hơn đáy cái đứng trên chừng này
const GROUND_GAP := 0.12

var pieces: Array[Piece] = []

var _cells: Dictionary[Vector2i, Array] = {}
var _ground: Callable ## (x, z) -> độ cao đất


func _init(ground: Callable) -> void:
	_ground = ground


func add(piece: Piece) -> void:
	pieces.append(piece)
	piece.grounded = touches_ground(piece.box)
	piece.links = touching(piece.box)
	for other in piece.links:
		other.links.append(piece)
	var cell := _cell(piece.box.center)
	if not _cells.has(cell):
		_cells[cell] = []
	_cells[cell].append(piece)


func remove(piece: Piece) -> void:
	pieces.erase(piece)
	_cells[_cell(piece.box.center)].erase(piece)
	for other in piece.links:
		other.links.erase(piece)
	piece.links = [] # không clear(): mảng này có thể đang được duyệt


## Mảnh có khối bao cắt vùng này.
func near(region: AABB) -> Array[Piece]:
	var found: Array[Piece] = []
	var from := _cell(region.position - Vector3.ONE * REACH)
	var to := _cell(region.end + Vector3.ONE * REACH)
	for x in range(from.x, to.x + 1):
		for z in range(from.y, to.y + 1):
			for piece: Piece in _cells.get(Vector2i(x, z), []):
				if piece.box.bounds.intersects(region):
					found.append(piece)
	return found


func touching(box: PieceBox) -> Array[Piece]:
	return near(box.bounds.grow(GAP)).filter(func(piece: Piece) -> bool: return box.touches(piece.box, GAP))


func touches_ground(box: PieceBox) -> bool:
	for x: float in [0.0, -0.9, 0.9]:
		for z: float in [0.0, -0.9, 0.9]:
			if (x == 0.0) != (z == 0.0):
				continue
			var foot := box.center + box.axes.x * box.half.x * x - box.axes.y * box.half.y + box.axes.z * box.half.z * z
			if _ground.call(foot.x, foot.z) >= foot.y - GROUND_GAP:
				return true
	return false


## Độ vững nếu đặt thêm một mảnh ở đây; không đổi gì.
func forecast(def: PieceDef, box: PieceBox) -> int:
	if touches_ground(box):
		return Piece.FULL
	var best := 0
	for other in touching(box):
		if other.def.bears:
			best = maxi(best, other.support - _loss(def, box, other.box))
	return best


## Tính lại toàn bộ. Hàng đợi theo bậc 100..1: mỗi mảnh chốt đúng một lần.
func solve() -> void:
	var levels: Array[Array] = []
	for i in Piece.FULL + 1:
		levels.append([])
	for piece in pieces:
		piece.support = Piece.FULL if piece.grounded else 0
		if piece.grounded:
			levels[Piece.FULL].append(piece)
	for level in range(Piece.FULL, 0, -1):
		for piece: Piece in levels[level]:
			if piece.support == level and piece.def.bears:
				_pass_on(piece, levels)


## Thêm một mảnh chỉ làm vững hơn: chỉ cần lan từ nó ra.
func solve_added(piece: Piece) -> void:
	piece.support = forecast(piece.def, piece.box)
	var levels: Array[Array] = []
	for i in Piece.FULL + 1:
		levels.append([])
	levels[piece.support].append(piece)
	for level in range(piece.support, 0, -1):
		for other: Piece in levels[level]:
			if other.support == level and other.def.bears:
				_pass_on(other, levels)


func fallen() -> Array[Piece]:
	return pieces.filter(func(piece: Piece) -> bool: return piece.support <= 0)


func _pass_on(from: Piece, levels: Array[Array]) -> void:
	for other in from.links:
		if other.support >= from.support:
			continue
		var value := from.support - _loss(other.def, other.box, from.box)
		if value > other.support:
			other.support = value
			levels[value].append(other)


## Đứng trên thì hao ít, bám ngang hoặc treo xuống thì hao nhiều. Ít nhất 1 để lời giải luôn dừng.
static func _loss(def: PieceDef, box: PieceBox, under: PieceBox) -> int:
	var stands := under.bounds.end.y - box.bounds.position.y < ON_TOP and under.center.y < box.center.y - 0.02
	return maxi(roundi(def.loss_up if stands else def.loss_side), 1)


static func _cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / CELL), floori(at.z / CELL))
