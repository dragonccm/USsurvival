class_name RuneSites
## Chọn ba trại quái làm nơi giữ rune. Thuần toán: cùng seed thì mọi máy ra cùng ba chỗ.

const NEAR := 75.0 ## m từ điểm xuất phát
const FAR := 300.0
const APART := 80.0 ## hai bệ không chen nhau trong một tầm mắt
const RUIN_GAP := 48.0
const REACH := 10.0 ## dò đường đi bộ phải tới sát chừng này
const FLAT := 2.0 ## m, bán kính chân bệ
const ROUGH_LIMIT := 1.5 ## chênh cao dưới chân bệ nhiều hơn mức này thì kè đá không che nổi


## Chỉ số trại cho [lửa, băng, sấm]: lửa gần nhất, trong hai chỗ còn lại sấm ở trên cao hơn.
static func pick(camps: Array[Dictionary], generator: IslandGenerator, spawn: Vector3) -> Array[int]:
	var ranked: Array[Dictionary] = []
	for camp in camps:
		var at := Vector2(camp.at.x, camp.at.z)
		var away := at.distance_to(Vector2(spawn.x, spawn.z))
		if at.distance_to(generator.ruin_center) < RUIN_GAP or camp.at.y < 1.8:
			continue
		var rough := roughness(generator, camp.at)
		var over := maxf(NEAR - away, 0.0) + maxf(away - FAR, 0.0)
		ranked.append({"id": int(camp.id), "at": at, "away": away, "cost": rough * 60.0 + away * 0.5 + over * 4.0, "bad": rough > ROUGH_LIMIT})
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (not a.bad and b.bad) if a.bad != b.bad else a.cost < b.cost)
	# Nới dần khoảng cách nếu đảo chật, để luôn đủ ba.
	for apart: float in [APART, 60.0, 0.0]:
		for strict: bool in [true, false]:
			var chosen: Array[Dictionary] = []
			for spot in ranked:
				if chosen.all(func(other: Dictionary) -> bool: return other.at.distance_to(spot.at) >= apart) \
						and (not strict or ArenaSite.is_reachable(generator, spawn, camps[spot.id].at, REACH)):
					chosen.append(spot)
					if chosen.size() == 3:
						return _assign(chosen, camps)
	return []


## Chênh cao dưới chân bệ.
static func roughness(generator: IslandGenerator, at: Vector3) -> float:
	var span := _span(generator, at)
	return span.y - span.x


## Độ cao đặt bệ: ngang chỗ đất cao nhất dưới chân, phía thấp đã có kè.
static func seat(generator: IslandGenerator, at: Vector3) -> Vector3:
	return Vector3(at.x, _span(generator, at).y - 0.08, at.z)


static func _span(generator: IslandGenerator, at: Vector3) -> Vector2:
	var low := generator.surface_height(at.x, at.z)
	var high := low
	for i in 8:
		var p := Vector2.from_angle(i * TAU / 8.0) * FLAT
		var h := generator.surface_height(at.x + p.x, at.z + p.y)
		low = minf(low, h)
		high = maxf(high, h)
	return Vector2(low, high)


static func _assign(chosen: Array[Dictionary], camps: Array[Dictionary]) -> Array[int]:
	chosen.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.away < b.away)
	var pair: Array[int] = [chosen[1].id, chosen[2].id]
	if camps[pair[0]].at.y > camps[pair[1]].at.y:
		pair.reverse()
	return [chosen[0].id, pair[0], pair[1]]
