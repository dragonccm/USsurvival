class_name WorldState
extends RefCounted
## Trạng thái thế giới thuần dữ liệu, không biết gì về node hay render.
## Khi có co-op, máy chủ giữ bản gốc và đồng bộ to_dict() cho máy khách.

const HOURS := 24.0

var world_seed: int = 1
var day: int = 1
var time_of_day: float = 8.0 ## giờ, [0, 24)
var day_length_sec: float = 1200.0
var weather_id: StringName = &"clear"
var wind_angle: float = 0.6 ## radian, hướng gió thổi tới trên mặt XZ
var wind_strength: float = 0.4 ## 0..1
var felled: Dictionary[Vector2i, float] = {} ## chỗ cây, đá đã bị chặt (dm trên mặt XZ, xem spot_key) -> ngày chặt
var structures: Array[Dictionary] = [] ## {id, at: [x,y,z], yaw, ...}: Building ghi và đọc
var workshops: Array[Dictionary] = [] ## mẻ nung, nấu, thuộc da đang dở ở từng trạm (xem Crafting)
var saga: Dictionary = {} ## tiến độ nhiệm vụ: Saga ghi và đọc
var camp_taken: Array[int] = [] ## món ở trại khởi đầu đã nhặt (số thứ tự trong Camp.FOOD)
var loose: Array = [] ## đồ còn nằm trên đất lúc lưu: [id, số lượng, x, y, z]; Main ghi và dựng lại
var dug: Dictionary[Vector2i, float] = {} ## đỉnh lưới 1 m đã đào (âm) hay đắp (dương), m so với đất tự nhiên: DugSoil ghi
var scorched: Dictionary[Vector2i, float] = {} ## ô 1 m đã cháy -> ngày cháy: Wildfire ghi, vài ngày sau tự xoá
var players: Dictionary = {} ## peer_id -> PlayerState.to_dict()


## Tiến thời gian. Trả về số ngày mới bắt đầu trong bước này.
func advance(delta: float) -> int:
	time_of_day += delta * HOURS / day_length_sec
	var rolled := floori(time_of_day / HOURS)
	if rolled > 0:
		time_of_day = fposmod(time_of_day, HOURS)
		day += rolled
	return rolled


func wind_vector() -> Vector2:
	return Vector2.from_angle(wind_angle)


## 0 = ban ngày, 1 = đêm hẳn; chuyển mềm lúc bình minh và hoàng hôn.
func night_amount() -> float:
	var sun_height := sin((time_of_day - 6.0) / HOURS * TAU)
	return 1.0 - smoothstep(-0.18, 0.12, sun_height)


## Khoá bền theo vị trí: cùng seed thì cây luôn mọc đúng chỗ đó.
static func spot_key(x: float, z: float) -> Vector2i:
	return Vector2i(roundi(x * 10.0), roundi(z * 10.0))


func to_dict() -> Dictionary:
	var stumps: Array = []
	for spot in felled:
		stumps.append([spot.x, spot.y, felled[spot]])
	return {
		"seed": world_seed, "day": day, "time": time_of_day, "day_length": day_length_sec,
		"weather": String(weather_id), "wind_angle": wind_angle, "wind_strength": wind_strength,
		"workshops": workshops.duplicate(true), "dug": DugSoil.pack(dug), "scorched": ScorchMap.pack(scorched),
		"felled": stumps, "structures": structures.duplicate(true), "saga": saga.duplicate(true),
		"camp_taken": camp_taken.duplicate(), "loose": loose.duplicate(true), "players": players.duplicate(true),
	}


static func from_dict(d: Dictionary) -> WorldState:
	var s := WorldState.new()
	s.world_seed = int(d.get("seed", 1))
	s.day = int(d.get("day", 1))
	s.time_of_day = float(d.get("time", 8.0))
	s.day_length_sec = float(d.get("day_length", 1200.0))
	s.weather_id = StringName(d.get("weather", "clear"))
	s.wind_angle = float(d.get("wind_angle", 0.6))
	s.wind_strength = float(d.get("wind_strength", 0.4))
	for stump: Array in d.get("felled", []):
		if stump.size() == 3:
			s.felled[Vector2i(int(stump[0]), int(stump[1]))] = float(stump[2])
	for piece: Variant in d.get("structures", []):
		if piece is Dictionary:
			s.structures.append(piece.duplicate(true))
	s.saga = (d.get("saga", {}) as Dictionary).duplicate(true)
	for index: Variant in d.get("camp_taken", []):
		s.camp_taken.append(int(index))
	for drop: Variant in d.get("loose", []):
		if drop is Array and drop.size() == 5:
			s.loose.append([String(drop[0]), int(drop[1]), float(drop[2]), float(drop[3]), float(drop[4])])
	s.workshops = _clean_workshops(d.get("workshops"))
	s.dug = DugSoil.unpack(d.get("dug"))
	s.scorched = ScorchMap.unpack(d.get("scorched"))
	s.players = (d.get("players", {}) as Dictionary).duplicate(true)
	return s


## Đọc từ file lưu: công thức lạ, số âm hay hình dạng sai đều bị bỏ.
static func _clean_workshops(raw: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not raw is Array:
		return out
	for entry: Variant in raw:
		if not entry is Dictionary or not entry.get("at") is Array or entry.at.size() != 3:
			continue
		var shop := {"at": entry.at.map(func(v: Variant) -> float: return float(v)), "station": str(entry.get("station", "")), "queue": [], "done": {}}
		var queue: Variant = entry.get("queue")
		for job: Variant in queue if queue is Array else []:
			if job is Array and job.size() == 3 and RecipeCatalog.find(StringName(str(job[0]))) and int(job[1]) > 0:
				shop.queue.append([str(job[0]), int(job[1]), clampf(float(job[2]), 0.0, 1.0)])
		var done: Variant = entry.get("done")
		for id: Variant in done if done is Dictionary else {}:
			if ItemCatalog.knows(StringName(id)) and int(done[id]) > 0:
				shop.done[str(id)] = int(done[id])
		if StringName(shop.station) in RecipeCatalog.STATIONS and not (shop.queue.is_empty() and shop.done.is_empty()):
			out.append(shop)
	return out
