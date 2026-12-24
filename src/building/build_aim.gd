class_name BuildAim
extends RefCounted
## Từ chỗ đang ngắm suy ra mảnh sẽ nằm đâu: đặt tự do, bám điểm nối, áp tường hay lắp vào khung cửa.

const REACH := 8.0 ## m tính từ người
const HOVER := 4.5 ## m, nhìn vào khoảng không thì thử bám quanh điểm này
const MASK := 0b101001 ## đất, vật cản, mảnh đi xuyên qua được
const SNAP_FLAT := 1.8 ## m từ chỗ ngắm tới điểm nối, theo mặt phẳng
const SNAP_TALL := 2.6
const TALL_WEIGHT := 0.55
const FINALISTS := 10 ## số phương án được xét kỹ
const NEAREST := 8 ## số điểm nối gần chỗ ngắm nhất được đem thử
const ROUND := 0.05
const FOUNDATION_LIFT := 0.12 ## m, mặt sàn nằm trên chỗ đất cao nhất

var yaw := 0.0
var snapping := true
var lift := 0.0 ## m, người chơi nâng hạ nền
var target: Piece ## mảnh đang ngắm vào

var _stability: Stability
var _rules: BuildRules
var _world: Node


func _init(world: Node, stability: Stability, rules: BuildRules) -> void:
	_world = world
	_stability = stability
	_rules = rules


## null khi không có chỗ nào hợp lý để vẽ bóng mờ.
func plan(def: PieceDef, eye: Vector3, forward: Vector3, player: CharacterBody3D) -> BuildPlan:
	# Bỏ qua mọi thứ nằm giữa camera và người.
	var start := eye + forward * maxf((player.global_position + Vector3.UP * 1.4 - eye).dot(forward), 0.0)
	var query := PhysicsRayQueryParameters3D.create(start, start + forward * REACH, MASK, [player.get_rid()])
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	target = PieceBody.piece_of(hit.collider) if hit else null
	var point: Vector3 = hit.position if hit else start + forward * HOVER
	var normal: Vector3 = hit.normal if hit else Vector3.ZERO
	match def.place:
		PieceDef.Place.FLOOR:
			return _rules.judge(_furniture(def, point, normal)) if hit else null
		PieceDef.Place.WALL:
			return _on_wall(def, point, normal) if hit else null
		PieceDef.Place.HOST:
			return _in_host(def, point)
	if snapping:
		var fitted := _snapped(def, point)
		if fitted:
			return fitted
	return _rules.judge(_free(def, point)) if hit else null


func _free(def: PieceDef, point: Vector3) -> BuildPlan:
	var origin := point
	var under := _rules.ground_under(def, Piece.place_of(point, yaw))
	if def.place == PieceDef.Place.FOUNDATION:
		origin.y = under.y + FOUNDATION_LIFT + lift
	elif target == null: # cắm xuống đất: chân ở chỗ thấp nhất nên không hở gầm
		origin.y = under.x - 0.02
	return BuildPlan.make(def, origin, yaw)


## Đồ đạc: đặt trên mặt ngửa; ngắm vào tường thì lùi ra vừa bề dày rồi hạ xuống sàn.
func _furniture(def: PieceDef, point: Vector3, normal: Vector3) -> BuildPlan:
	var origin := point
	if normal.y < 0.6:
		var out := Vector3(normal.x, 0.0, normal.z).normalized()
		var turn := Basis(Vector3.UP, yaw)
		var depth := absf(turn.x.dot(out)) * def.contact_size.x + absf(turn.z.dot(out)) * def.contact_size.z
		origin += out * (depth * 0.5 + 0.03)
		origin.y = _floor_below(origin)
	return BuildPlan.make(def, origin, yaw)


func _floor_below(point: Vector3) -> float:
	var best: float = _world.height_at(point.x, point.z)
	for piece in _stability.near(AABB(point - Vector3(0.05, 4.0, 0.05), Vector3(0.1, 4.0, 0.1))):
		if piece.def.category == 0 and piece.def.contact_pitch == 0.0 and piece.def.bears:
			best = maxf(best, piece.box.center.y + piece.box.half.y)
	return best


func _on_wall(def: PieceDef, point: Vector3, normal: Vector3) -> BuildPlan:
	if absf(normal.y) > 0.5 or target == null:
		var idle := BuildPlan.make(def, point + Vector3.UP * 0.9, yaw)
		idle.refusal = "Hãy ngắm vào một bức tường"
		return idle
	return _rules.judge(BuildPlan.make(def, point, atan2(-normal.x, -normal.z), true))


func _in_host(def: PieceDef, point: Vector3) -> BuildPlan:
	var best: Piece
	var closest := SNAP_TALL
	for piece in _stability.near(AABB(point, Vector3.ZERO).grow(SNAP_FLAT)):
		var gap := piece.box.center.distance_to(point)
		if piece.def.id == def.host and gap < closest:
			closest = gap
			best = piece
	if best == null:
		return _rules.judge(BuildPlan.make(def, point, yaw))
	var turn := best.at.basis.get_euler().y
	if cos(yaw - turn) < 0.0:
		turn += PI
	return _rules.judge(BuildPlan.make(def, best.at.origin, turn, true))


## Thử ghép mọi điểm nối của mảnh với các điểm nối quanh chỗ ngắm rồi chọn cách khít nhất.
func _snapped(def: PieceDef, point: Vector3) -> BuildPlan:
	if def.snaps.is_empty():
		return null
	var points := _snap_points(point)
	if points.is_empty():
		return null
	var lowest := INF
	for own in def.snaps:
		lowest = minf(lowest, own.y)
	var best_way := {} ## (chỗ, hướng) -> cách ghép gần chỗ ngắm nhất
	for spot: Dictionary in points.slice(0, NEAREST):
		for turn: Vector2 in _turns(def, spot):
			var basis := Basis(Vector3.UP, turn.x)
			for own in def.snaps:
				var origin: Vector3 = spot.at - basis * own
				var cell := (origin / ROUND).round()
				var key := Vector4(cell.x, cell.y, cell.z, roundf(turn.x * 20.0))
				var score := _distance(spot.at, point) + 0.5 * _distance(origin + basis * def.contact_at, point) + turn.y
				if own.y > lowest + 0.1: # nhà xây từ dưới lên; mái thì gác mép thấp lên đầu tường
					score += 1.6 if def.is_roof else 0.6
				if not best_way.has(key) or score < best_way[key].score:
					best_way[key] = {"origin": origin, "yaw": turn.x, "score": score}
	var options := best_way.values()
	options.sort_custom(_by_score)
	options = options.slice(0, FINALISTS)
	for option: Dictionary in options:
		option.score -= 0.35 * _matches(def, Piece.place_of(option.origin, option.yaw), points)
	options.sort_custom(_by_score)
	# Xét luật là phần đắt: đi từ cách khít nhất, gặp cách đặt được thì dừng.
	var best: BuildPlan
	var best_score := INF
	for option: Dictionary in options:
		if option.score >= best_score:
			break
		var plan := _rules.judge(BuildPlan.make(def, option.origin, option.yaw, true))
		var score: float = option.score + (0.0 if plan.is_ok() else 1.6)
		if score < best_score:
			best_score = score
			best = plan
	return best


static func _by_score(a: Dictionary, b: Dictionary) -> bool:
	return a.score < b.score


func _snap_points(point: Vector3) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var seen := {}
	for piece in _stability.near(AABB(point, Vector3.ZERO).grow(SNAP_TALL)):
		for at in piece.snaps:
			var to := at - point
			if Vector2(to.x, to.z).length() > SNAP_FLAT or absf(to.y) > SNAP_TALL:
				continue
			var key := (at / ROUND).round()
			if not seen.has(key):
				seen[key] = true
				found.append({"at": at, "piece": piece, "score": _distance(at, point)})
	found.sort_custom(_by_score)
	return found


## Các hướng đáng thử quanh một điểm nối: (góc, điểm phạt vì lệch ý người chơi).
func _turns(def: PieceDef, spot: Dictionary) -> Array[Vector2]:
	var piece: Piece = spot.piece
	var base := piece.at.basis.get_euler().y
	if def.face_out:
		var out: Vector3 = spot.at - piece.at.origin
		return [Vector2(atan2(-out.x, -out.z), 0.0)]
	var nearest := base + roundf((yaw - base) / (PI * 0.5)) * PI * 0.5
	var turns: Array[Vector2] = [Vector2(nearest, 0.0)]
	if def.auto_turn:
		turns.append_array([Vector2(nearest + PI * 0.5, 0.3), Vector2(nearest - PI * 0.5, 0.35), Vector2(nearest + PI, 0.5)])
	return turns


## Số điểm nối của mảnh trùng với điểm nối có sẵn.
static func _matches(def: PieceDef, at: Transform3D, points: Array[Dictionary]) -> int:
	var count := 0
	for own in def.snaps:
		var spot := at * own
		for point in points:
			if spot.distance_squared_to(point.at) < ROUND * ROUND:
				count += 1
				break
	return count


static func _distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length() + absf(a.y - b.y) * TALL_WEIGHT
