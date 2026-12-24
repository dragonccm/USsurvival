class_name BuildRules
extends RefCounted
## Chỗ nào được dựng, chỗ nào không. Chỉ đọc thế giới, trả lời bằng câu cho người chơi.

const RUIN_RADIUS := 21.0 ## vòng đá, hàng cột và cổng vòm
const CAMP_RADIUS := 5.0
const ARENA_MARGIN := 4.0
const DEEPEST := -0.9 ## m, đất thấp hơn mức này so với mặt biển thì không cắm được gì
const DRY := 0.35 ## m, mặt sàn nền phải cao hơn mặt biển
const SKIRT := 2.05 ## m, kè đá của nền với xuống được bấy nhiêu
const BUMP := 0.05 ## đất được phép nhô khỏi mặt sàn
const BURIED := 0.9 ## chân tường được phép lún
const LIVING := 0b110 ## người chơi và quái
const BLOCKERS := 0b1001
const SHRINK := 0.24 ## m, vật cản chạm nhẹ ở mép thì bỏ qua

var judged := 0 ## số lần đã xét, để test canh chi phí mà không cần đồng hồ
var zones: Array[Dictionary] = [] ## {at: Vector2, radius, reason}

var _world: Node
var _stability: Stability
var _library: PieceLibrary
var _space: Callable ## () -> PhysicsDirectSpaceState3D


func _init(world: Node, stability: Stability, library: PieceLibrary, space: Callable) -> void:
	_world = world
	_stability = stability
	_library = library
	_space = space


func forbid(at: Vector3, radius: float, reason: String) -> void:
	zones.append({"at": Vector2(at.x, at.z), "radius": radius, "reason": reason})


## Điền refusal và support. Phần rẻ trước, phần hỏi vật lý sau cùng.
func judge(plan: BuildPlan) -> BuildPlan:
	judged += 1
	plan.support = _stability.forecast(plan.def, plan.box)
	plan.refusal = _zone(plan)
	if plan.refusal == "":
		plan.refusal = _ground(plan)
	if plan.refusal == "":
		plan.refusal = _neighbours(plan)
	if plan.refusal == "" and plan.support <= 0:
		plan.refusal = "Chưa có gì đỡ mảnh này"
	if plan.refusal == "":
		plan.refusal = _obstacles(plan)
	return plan


func _zone(plan: BuildPlan) -> String:
	var flat := Vector2(plan.origin.x, plan.origin.z)
	for zone in zones:
		if flat.distance_to(zone.at) < zone.radius:
			return zone.reason
	return ""


func _ground(plan: BuildPlan) -> String:
	var heights := ground_under(plan.def, plan.place())
	if heights.x < DEEPEST:
		return "Nước ở đây quá sâu"
	var bottom := plan.origin.y
	if plan.def.place == PieceDef.Place.FOUNDATION:
		if heights.y > bottom + BUMP:
			return "Đất ở đây gồ cao hơn mặt sàn"
		if heights.x < bottom - SKIRT:
			return "Đất trũng quá, kè đá không với tới"
		return "" if bottom > DRY else "Nền quá sát mặt nước"
	if heights.y > maxf(bottom, plan.box.bounds.position.y) + BURIED:
		return "Mảnh này chìm trong đất"
	return ""


## Đất dưới chân mảnh: (thấp nhất, cao nhất).
func ground_under(def: PieceDef, at: Transform3D) -> Vector2:
	var low := INF
	var high := -INF
	var reach := Vector2(def.contact_size.x, minf(def.contact_size.z, 2.0)) * 0.5
	for x: float in [-1.0, 0.0, 1.0]:
		for z: float in [-1.0, 0.0, 1.0]:
			var spot := at * Vector3(x * reach.x, 0.0, z * reach.y)
			var height: float = _world.height_at(spot.x, spot.z)
			low = minf(low, height)
			high = maxf(high, height)
	return Vector2(low, high)


func _neighbours(plan: BuildPlan) -> String:
	var here := _stability.near(plan.box.bounds.grow(0.05))
	if plan.def.place == PieceDef.Place.HOST:
		return _host(plan, here)
	for piece in here:
		if ignores(plan.def, piece.def) or not plan.box.digs_into(piece.box):
			continue
		return "Vướng %s" % piece.def.display_name.to_lower()
	return ""


func _host(plan: BuildPlan, here: Array[Piece]) -> String:
	var framed := false
	for piece in here:
		if piece.at.origin.distance_to(plan.origin) > 0.05:
			continue
		if piece.def.id == plan.def.id:
			return "Khung cửa này đã có cánh"
		framed = framed or piece.def.id == plan.def.host
	return "" if framed else "Cánh cửa cần một khung cửa"


## Cột, xà ghép thẳng vào tường, sàn, mái; cánh cửa nằm lọt trong khung; đồ trang trí không vướng ai.
static func ignores(a: PieceDef, b: PieceDef) -> bool:
	const TIMBER := 2 # nhóm Khung
	if a.id != b.id and (a.category == TIMBER or b.category == TIMBER):
		return a.place != PieceDef.Place.FLOOR and b.place != PieceDef.Place.FLOOR
	return a.host == b.id or b.host == a.id or (a.boxes.is_empty() and a.id != b.id) or (b.boxes.is_empty() and a.id != b.id)


func _obstacles(plan: BuildPlan) -> String:
	var space: PhysicsDirectSpaceState3D = _space.call()
	if space == null:
		return ""
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = BLOCKERS | LIVING
	for solid: Array in _library.shapes(plan.def):
		var box := BoxShape3D.new()
		box.size = (solid[1].size - Vector3.ONE * SHRINK).max(solid[1].size * 0.4)
		query.shape = box
		query.transform = plan.place() * solid[0]
		for hit in space.intersect_shape(query, 32):
			if hit.collider.collision_layer & LIVING:
				return "Có kẻ đang đứng chắn chỗ này"
			if not _is_ground(hit) and PieceBody.piece_of(hit.collider) == null:
				return "Vướng cây hoặc đá"
	return ""


## Đất chung một thân va chạm với cây: phải hỏi đúng khối nào bị chạm.
static func _is_ground(hit: Dictionary) -> bool:
	var solid := hit.collider as CollisionObject3D
	if solid == null or hit.shape < 0:
		return false
	var shape := PhysicsServer3D.body_get_shape(solid.get_rid(), hit.shape)
	return PhysicsServer3D.shape_get_type(shape) == PhysicsServer3D.SHAPE_HEIGHTMAP
