class_name CampSite
## Chọn chỗ dựng trại từ địa hình. Thuần toán, tất định theo seed: mọi máy trong co-op ra cùng một chỗ.

const RADIUS := 4.6 ## bán kính khoảnh đất trại chiếm
const NEAR := 12.5
const FAR := 21.5
const RUIN_GAP := 23.0 ## cách tâm tàn tích; vòng đá rộng 14 m
const VIEW_GAP := 10.0 ## lệch khỏi đường nhìn từ điểm xuất phát tới Yggdrasil
const DRY := 2.0
const TREE_GAP := 1.0 ## khoảng hở giữa mép trại và thân cây
const BEST_AHEAD := 3.0 ## m dọc hướng nhìn: hơi chếch phía trước để quay đầu là thấy lửa


## {at: Vector3, facing: float}. facing là góc yaw để mặt mở (-Z) quay về điểm xuất phát.
static func find(generator: IslandGenerator) -> Dictionary:
	var spawn := generator.spawn_point()
	var trees := _obstacles(generator, spawn)
	var best := Vector3.INF
	var best_score := INF
	for ring in 10:
		var distance := lerpf(NEAR, FAR, ring / 9.0)
		for i in 72:
			var offset := Vector2.from_angle(i * TAU / 72.0) * distance
			var flat := Vector2(spawn.x, spawn.z) + offset
			var ahead := offset.dot(IslandGenerator.TREE_DIR)
			var aside := absf(offset.dot(IslandGenerator.TREE_DIR.orthogonal()))
			if flat.distance_to(generator.ruin_center) < RUIN_GAP or aside < VIEW_GAP:
				continue
			var ground := _survey(generator, flat)
			if ground.x < DRY:
				continue
			var score: float = ground.y * 6.0 + absf(ahead - BEST_AHEAD) * 0.05 + _crowding(flat, trees) * 4.0
			if score < best_score:
				best_score = score
				best = Vector3(flat.x, generator.surface_height(flat.x, flat.y), flat.y)
	var toward := spawn - best
	return {"at": best, "facing": atan2(-toward.x, -toward.z)}


## (cao độ thấp nhất, độ chênh) trong khoảnh đất.
static func _survey(generator: IslandGenerator, center: Vector2) -> Vector2:
	var low := generator.height(center.x, center.y)
	var high := low
	for i in 12:
		var p := center + Vector2.from_angle(i * TAU / 12.0) * RADIUS * (0.55 if i % 2 else 1.0)
		var h := generator.height(p.x, p.y)
		low = minf(low, h)
		high = maxf(high, h)
	return Vector2(low, high - low)


## Số mét cây và đá lấn vào khoảnh đất; 0 là trống hẳn.
static func _crowding(center: Vector2, trees: Array[Vector3]) -> float:
	var worst := 0.0
	for tree in trees:
		var gap := center.distance_to(Vector2(tree.x, tree.y)) - tree.z
		worst = maxf(worst, RADIUS + TREE_GAP - gap)
	return worst


## Cây và đá có va chạm quanh điểm xuất phát: (x, z, bán kính). Hỏi đúng bộ rải của World nên khớp từng cây.
static func _obstacles(generator: IslandGenerator, around: Vector3) -> Array[Vector3]:
	var slots := _coarse_slots()
	var builder := ChunkBuilder.new(generator, World.BIOMES, slots)
	var reach := FAR + RADIUS + 3.0
	var out: Array[Vector3] = []
	for cz in range(floori((around.z - reach) / ChunkBuilder.SIZE), floori((around.z + reach) / ChunkBuilder.SIZE) + 1):
		for cx in range(floori((around.x - reach) / ChunkBuilder.SIZE), floori((around.x + reach) / ChunkBuilder.SIZE) + 1):
			var job := ChunkJob.new()
			job.coord = Vector2i(cx, cz)
			job.lod = ChunkBuilder.LOD_STEPS.size() - 1
			job.with_coarse = true
			builder.build(job)
			for c in job.colliders:
				var trunk: float = slots[c.slot].def.collision_radius * c.scale
				out.append(Vector3(cx * ChunkBuilder.SIZE + c.position.x, cz * ChunkBuilder.SIZE + c.position.z, trunk))
	return out


## Như ScatterLibrary nhưng không nạp mesh: ở đây chỉ cần biết cái gì mọc ở đâu.
static func _coarse_slots() -> Array[ScatterSlot]:
	var slots: Array[ScatterSlot] = []
	var by_id := {}
	for b in World.BIOMES.size():
		for def in World.BIOMES[b].scatter:
			var slot: ScatterSlot = by_id.get(def.id)
			if slot == null:
				slot = ScatterSlot.new()
				slot.id = def.id
				slot.def = def
				if slot.is_fine():
					continue
				by_id[def.id] = slot
				slots.append(slot)
			slot.rules.append(def)
			slot.rule_biomes.append(b)
	return slots
