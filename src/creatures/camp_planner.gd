class_name CampPlanner
## Chọn chỗ đặt trại quái từ seed. Thuần toán: cùng seed thì mọi máy ra cùng bản đồ.

const SPAWN_CLEAR := 45.0 ## không con nào được đứng gần điểm xuất phát hơn mức này
const CAMP_GAP := 52.0
const CAMP_COUNT := 18
const ATTEMPTS := 420
const FIELD := 300.0 ## m, nửa cạnh vùng thử
const GROUND_GAP := 34.0 ## m tính từ mép một bãi rộng (đấu trường)
const WIDE := 20.0 ## khoảnh dọn cây rộng hơn mức này là nơi có chủ


## Mỗi trại: {id, kind: "grave"|"field", at: Vector3, members: Array[Dictionary{id, at}]}
static func plan(world_seed: int, spawn: Vector3, ground: GroundMap, generator: IslandGenerator) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, "camps"])
	var camps: Array[Dictionary] = []
	for i in ATTEMPTS:
		if camps.size() >= CAMP_COUNT:
			break
		var flat := Vector3(rng.randf_range(-FIELD, FIELD), 0.0, rng.randf_range(-FIELD, FIELD))
		var kind := "grave" if camps.size() % 5 < 3 else "field"
		if not _fits(flat, kind, spawn, camps, ground, generator):
			continue
		var at := ground.at(flat)
		camps.append({"id": camps.size(), "kind": kind, "at": at, "members": _muster(rng, kind, at, spawn, ground)})
	return camps


static func _fits(at: Vector3, kind: String, spawn: Vector3, camps: Array[Dictionary],
		ground: GroundMap, generator: IslandGenerator) -> bool:
	if _flat_distance(at, spawn) < SPAWN_CLEAR + 18.0:
		return false
	for camp in camps:
		if _flat_distance(at, camp.at) < CAMP_GAP:
			return false
	if not ground.is_standable(at, 6.0, 2.6) or ground.height(at.x, at.z) < 1.5:
		return false
	if generator == null:
		return true
	for bare in generator.clearings:
		if bare.z >= WIDE and Vector2(at.x - bare.x, at.z - bare.y).length() < bare.z + GROUND_GAP:
			return false
	# Mộ nằm trong rừng hoặc trên cao; cung thủ cần đồng trống để bắn.
	var open := generator.biome_weights(at.x, at.z).x
	return open < 0.6 if kind == "grave" else open > 0.6


static func _muster(rng: RandomNumberGenerator, kind: String, at: Vector3, spawn: Vector3, ground: GroundMap) -> Array[Dictionary]:
	# Càng xa điểm xuất phát nhóm càng đông.
	var far := clampf((_flat_distance(at, spawn) - 60.0) / 240.0, 0.0, 1.0)
	var size := clampi(1 + roundi(rng.randf() * (1.0 + 2.4 * far)), 1, 4)
	var members: Array[Dictionary] = []
	for i in size:
		var id := &"draugr" if kind == "grave" else &"skeleton_archer"
		if size >= 3 and i == size - 1:
			id = &"skeleton_archer" if kind == "grave" else &"draugr"
		var spot := at + Vector3.FORWARD.rotated(Vector3.UP, TAU * (i + rng.randf() * 0.6) / size) * rng.randf_range(2.5, 5.0)
		members.append({"id": id, "at": ground.at(spot)})
	return members


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
