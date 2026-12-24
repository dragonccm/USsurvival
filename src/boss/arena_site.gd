class_name ArenaSite
## Chọn chỗ dựng đấu trường từ seed. Thuần toán: cùng seed thì mọi máy ra cùng một chỗ.

const FLAT := 23.0 ## bán kính san phẳng; mép thoải ra tới FLAT × PAD_SLOPE nên phải tránh công trình khác
const NEAR := 135.0
const FAR := 255.0
const RUIN_GAP := 92.0
const DRY := 3.2 ## m trên mặt biển
const TRIES := 260
const FINALISTS := 14
const STEP := 7.0 ## m, ô lưới dò đường đi
const CLIMB := 0.80 ## độ dốc còn đi bộ lên được (khoảng 39°)
const ARRIVE := 34.0
const WALK_LIMIT := 5000


## Tâm đấu trường, y là độ cao nền sẽ san.
static func find(generator: IslandGenerator, spawn: Vector3) -> Vector3:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([generator.world_seed, "arena"])
	var ranked: Array[Vector4] = [] # x, cao, z, điểm (thấp là tốt)
	for i in TRIES:
		var out := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf_range(NEAR * NEAR, FAR * FAR))
		var at := Vector2(spawn.x, spawn.z) + out
		if at.length() > IslandGenerator.RADIUS - 70.0 or at.distance_to(generator.ruin_center) < RUIN_GAP:
			continue
		var spot := _survey(generator, at, out.length())
		if spot.w < INF:
			ranked.append(spot)
	ranked.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.w < b.w)
	for spot in ranked.slice(0, FINALISTS):
		var at := Vector3(spot.x, spot.y, spot.z)
		if is_reachable(generator, spawn, at):
			return at
	if ranked.is_empty(): # đảo quá gồ ghề: đành lấy chỗ cao ráo đối diện đền
		var back := -generator.ruin_center.normalized() * 150.0
		return Vector3(back.x, maxf(generator.height(back.x, back.y), DRY), back.y)
	return Vector3(ranked[0].x, ranked[0].y, ranked[0].z)


static func _survey(generator: IslandGenerator, at: Vector2, distance: float) -> Vector4:
	var low := INF
	var high := -INF
	var sum := 0.0
	var count := 0
	for ring: float in [0.0, 11.0, 22.0]:
		for i in (1 if ring == 0.0 else 6):
			var p := at + Vector2.from_angle(i * TAU / 6.0 + ring) * ring
			var h := generator.height(p.x, p.y)
			low = minf(low, h)
			high = maxf(high, h)
			sum += h
			count += 1
		if low < DRY * 0.6 or high - low > 11.0:
			return Vector4(0, 0, 0, INF)
	var level := sum / count
	if level < DRY:
		return Vector4(0, 0, 0, INF)
	var brink := 0.0 ## mép nền phải gặp đất tự nhiên mà không thành vách
	for i in 8:
		var p := at + Vector2.from_angle(i * TAU / 8.0) * 44.0
		var h := generator.height(p.x, p.y)
		if h < 0.8:
			return Vector4(0, 0, 0, INF)
		brink = maxf(brink, absf(h - level))
	return Vector4(at.x, level, at.y, (high - low) + brink * 0.6 + distance * 0.02)


## Dò theo hướng gần đích nhất trước, chỉ hỏi độ cao ở ô thật sự đi tới nên rẻ.
static func is_reachable(generator: IslandGenerator, spawn: Vector3, goal: Vector3, arrive := ARRIVE) -> bool:
	var origin := Vector2(spawn.x, spawn.z)
	var target := Vector2(goal.x, goal.z)
	var heights: Dictionary[Vector2i, float] = {Vector2i.ZERO: generator.height(origin.x, origin.y)}
	var buckets: Dictionary[int, Array] = {int(origin.distance_to(target) / STEP): [Vector2i.ZERO]}
	for n in WALK_LIMIT:
		if buckets.is_empty():
			return false
		var nearest: int = buckets.keys().min()
		var cell: Vector2i = buckets[nearest].pop_back()
		if buckets[nearest].is_empty():
			buckets.erase(nearest)
		if (origin + Vector2(cell) * STEP).distance_to(target) < arrive:
			return true
		for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := cell + side
			if heights.has(next):
				continue
			var at := origin + Vector2(next) * STEP
			var h := generator.height(at.x, at.y)
			if h < 0.4 or absf(h - heights[cell]) > CLIMB * STEP:
				continue # không đánh dấu: có thể tới được từ phía khác
			heights[next] = h
			buckets.get_or_add(int(at.distance_to(target) / STEP), []).append(next)
	return false
