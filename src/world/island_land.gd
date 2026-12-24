class_name IslandLand
extends RefCounted
## Một vùng đất nối vào sườn đảo: Myrkmýrr (đầm lầy) hoặc Rìa Múspell (thảo nguyên khô, cồn cát, đá đỏ).
## Toán thuần, dựng xong thì không ghi gì nữa nên gọi được từ nhiều luồng.

const WEIGHTS := 5 ## đầm lầy, thảo nguyên khô, cát, ốc đảo, đất than hồng
const NECK := 105.0 ## m, nửa bề ngang dải đất nối với đảo
const SHELF := 0.13 ## độ dốc thềm biển
const STEPPE := 78.0 ## m từ bờ đảo cũ: cỏ khô, sau đó là cát
const DUNE := 52.0 ## m giữa hai đỉnh cồn
const DUNE_HEIGHT := 6.8
const DUNE_WAY := Vector2(0.80, 0.60) ## hướng gió dựng cồn
const POOL_LEVEL := 1.75 ## m, nền đầm giữa các vũng

var id: StringName
var center: Vector2
var way: Vector2 ## từ tâm đảo ra
var root: Vector2 ## đầu dải nối, nằm trong bờ đảo cũ
var shore: float
var radius: float
var oases: Array[Vector3] = [] ## (x, z, bán kính khoảnh xanh); nước ở giữa
var mesas: Array[Vector4] = [] ## (x, z, bán kính, chiều cao)
var ember_fields: Array[Vector3] = [] ## (x, z, bán kính) đất nứt lộ than hồng

var _hub: Vector2
var _reach: float
var _coast := FastNoiseLite.new()
var _patch := FastNoiseLite.new()
var _swell := FastNoiseLite.new()
var _grain := FastNoiseLite.new()


func _init(p_id: StringName, p_way: Vector2, p_shore: float, p_radius: float, world_seed: int) -> void:
	id = p_id
	way = p_way
	shore = p_shore
	radius = p_radius
	center = way * (shore + radius * 0.80)
	root = way * (shore - 75.0)
	_hub = center - way * radius * 0.4
	_reach = radius * 1.4 + 165.0
	_setup(_coast, world_seed, 1, 1.0 / 95.0, 3)
	_setup(_patch, world_seed, 2, 1.0 / 40.0, 2)
	_setup(_swell, world_seed, 3, 1.0 / 120.0, 2)
	_setup(_grain, world_seed, 4, 1.0 / 14.0, 2)


func _setup(noise: FastNoiseLite, world_seed: int, salt: int, frequency: float, octaves: int) -> void:
	noise.seed = hash([world_seed, id, salt]) & 0x7fffffff
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = octaves
	noise.fractal_gain = 0.4


## Chỗ đặt ốc đảo, núi bàn và đất nứt trong phần cát, không chồng lên nhau.
func place_sights(rng: RandomNumberGenerator) -> void:
	var taken: Array[Vector3] = []
	for sight: Array in [["oasis", 40.0], ["mesa", 27.0], ["ember", 36.0], ["mesa", 23.0], ["oasis", 33.0], ["ember", 30.0], ["mesa", 19.0]]:
		var room: float = sight[1]
		for i in 90:
			var at := center + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * (radius - room - 12.0)
			if _along(at) < STEPPE + 34.0 + room * 0.6:
				continue
			if taken.any(func(t: Vector3) -> bool: return at.distance_to(Vector2(t.x, t.y)) < t.z + room + 8.0):
				continue
			taken.append(Vector3(at.x, at.y, room))
			match sight[0]:
				"oasis": oases.append(Vector3(at.x, at.y, room))
				"mesa": mesas.append(Vector4(at.x, at.y, room * 0.62, rng.randf_range(13.0, 21.0)))
				"ember": ember_fields.append(Vector3(at.x, at.y, room))
			break


func is_near(x: float, z: float) -> bool:
	var dx := x - _hub.x
	var dz := z - _hub.y
	return dx * dx + dz * dz < _reach * _reach


func reaches(at: Vector2, margin: float) -> bool:
	return at.distance_to(_hub) < _reach - 110.0 + margin


func touches(corner: Vector2, size: float) -> bool:
	return _hub.distance_to(_hub.clamp(corner, corner + Vector2(size, size))) < _reach


func _along(at: Vector2) -> float:
	return (at - center).dot(way) + radius * 0.80


## Khoảng cách xấp xỉ (m) từ mép nước vào trong vùng đất; âm là ngoài khơi.
func inland(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var gap := Geometry2D.get_closest_point_to_segment(p, root, center).distance_to(p)
	return maxf(radius - p.distance_to(center), NECK - gap) + _coast.get_noise_2d(x, z) * 38.0


func height(x: float, z: float, inside: float) -> float:
	if inside < 0.0:
		return maxf(IslandGenerator.SEA_FLOOR, inside * SHELF)
	return _bog_height(x, z, inside) if id == &"swamp" else _sand_height(x, z, inside)


## Đất thấp đẫm nước: vũng nông ăn thông nhau, gò rêu nhô lên ở giữa. Vũng thấp hơn mặt biển nên biển tự lấp đầy.
func _bog_height(x: float, z: float, inside: float) -> float:
	var patch := _patch.get_noise_2d(x, z)
	var pool := smoothstep(0.0, 0.30, patch)
	var h := POOL_LEVEL * (1.0 - exp(-inside / 11.0))
	h += smoothstep(0.10, 0.50, -patch) * 1.7 + smoothstep(0.12, 0.50, _swell.get_noise_2d(x, z)) * 3.6 * (1.0 - pool)
	h -= pool * (2.45 + 0.8 * smoothstep(0.25, 0.5, patch)) * smoothstep(3.0, 26.0, inside)
	return h + _grain.get_noise_2d(x, z) * 0.22


func _sand_height(x: float, z: float, inside: float) -> float:
	var p := Vector2(x, z)
	var swell := _swell.get_noise_2d(x, z)
	var sandy := _sandiness(p)
	var h := 3.4 * (1.0 - exp(-inside / 24.0)) + inside * 0.012 + swell * 2.6 * smoothstep(5.0, 40.0, inside)
	# Cồn: mặt đón gió thoải, mặt khuất gió dốc. Đỉnh cồn uốn lượn và đứt quãng.
	var u := p.dot(DUNE_WAY) / DUNE + _coast.get_noise_2d(x * 0.55 + 700.0, z * 0.55) * 0.8
	var f := u - floorf(u)
	var crest := smoothstep(0.0, 0.68, f) if f < 0.68 else 1.0 - smoothstep(0.68, 1.0, f)
	var tall := sandy * smoothstep(8.0, 46.0, inside) * (0.35 + 0.65 * smoothstep(-0.25, 0.35, _patch.get_noise_2d(x * 0.5, z * 0.5)))
	for field in ember_fields:
		tall *= 0.15 + 0.85 * smoothstep(field.z * 0.6, field.z * 1.3, p.distance_to(Vector2(field.x, field.y)))
	h += crest * DUNE_HEIGHT * tall + _patch.get_noise_2d(x, z) * lerpf(0.9, 0.5, sandy)
	for mesa in mesas:
		h = _raise_mesa(mesa, p, h)
	for oasis in oases:
		var gap := p.distance_to(Vector2(oasis.x, oasis.y)) * (1.0 + 0.35 * _patch.get_noise_2d(x, z))
		if gap < oasis.z * 1.5:
			var bowl := lerpf(-1.5, 2.3, smoothstep(oasis.z * 0.12, oasis.z * 0.72, gap))
			h = lerpf(bowl, h, smoothstep(oasis.z * 0.7, oasis.z * 1.5, gap))
	return h + _grain.get_noise_2d(x, z) * 0.16


## Núi bàn hai bậc: vách dựng, đỉnh bằng, chân có gờ đá vụn.
func _raise_mesa(mesa: Vector4, p: Vector2, h: float) -> float:
	var gap := p.distance_to(Vector2(mesa.x, mesa.y))
	if gap > mesa.z * 2.6:
		return h
	gap += _grain.get_noise_2d(p.x * 0.8, p.y * 0.8) * 5.0 + _patch.get_noise_2d(p.x, p.y) * 5.0
	var foot := 1.0 - smoothstep(mesa.z, mesa.z * 2.1, gap)
	var lower := 1.0 - smoothstep(mesa.z, mesa.z + 4.5, gap)
	var upper := 1.0 - smoothstep(mesa.z * 0.52, mesa.z * 0.52 + 4.0, gap)
	var top := 3.5 + mesa.w * (0.16 * foot + 0.50 * lower + 0.34 * upper)
	return lerpf(h, maxf(h, top), smoothstep(0.0, 0.25, foot))


func _sandiness(p: Vector2) -> float:
	return smoothstep(STEPPE - 26.0, STEPPE + 24.0, _along(p) + _patch.get_noise_2d(p.x * 0.7, p.y * 0.7) * 44.0)


func weights(x: float, z: float, share: float) -> PackedFloat32Array:
	var cover := smoothstep(-24.0, -3.0, inland(x, z)) * share
	var out := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])
	if cover <= 0.0:
		return PackedFloat32Array()
	if id == &"swamp":
		out[0] = cover
		return out
	var p := Vector2(x, z)
	var sandy := _sandiness(p)
	out[1] = cover * (1.0 - sandy)
	var rest := cover * sandy
	var wobble := _grain.get_noise_2d(x, z) * 9.0
	for oasis in oases:
		var green := 1.0 - smoothstep(oasis.z * 0.62, oasis.z, p.distance_to(Vector2(oasis.x, oasis.y)) + wobble)
		out[3] = maxf(out[3], green * rest)
	for field in ember_fields:
		var hot := 1.0 - smoothstep(field.z * 0.60, field.z, p.distance_to(Vector2(field.x, field.y)) + wobble)
		out[4] = maxf(out[4], hot * rest)
	out[2] = maxf(rest - out[3] - out[4], 0.0)
	return out
