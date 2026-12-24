class_name IslandGenerator
extends RefCounted
## Hình dạng đảo: hàm toán thuần của (seed, x, z). Mesh, va chạm, rải cây và biển đều hỏi cùng một nơi.
## Sau khi dựng chunk đầu tiên thì không ghi gì nữa, nên gọi được từ nhiều luồng.

const RADIUS := 350.0
const SEA_FLOOR := -16.0
const HIGHLAND_RADIUS := 140.0
const PAD_SLOPE := 2.7 ## mép nền san phẳng thoải dần tới chừng này lần bán kính
const RUIN_FLAT := 21.0
const RUIN_BLEND := 50.0
const HILL := 27.0 ## m, đồi tầm trung chắn tầm mắt
const LEDGE := 5.5 ## m, độ cao một bậc đá bên sườn đồi
## Hướng nhìn về Yggdrasil trên mặt XZ. Tàn tích và khoảng trống phía trước đều căn theo hướng này.
const TREE_DIR := Vector2(-0.342, -0.9397)
const WORLD_RADIUS := 730.0 ## m, trùm cả hai vùng đất nối thêm vào đảo
## Vùng đất nối thêm chỉ được chạm vào chỗ đảo cũ thấp hơn mức này (biển và mép bãi); cao hơn thì giữ nguyên từng bit.
const OLD_SHORE := 1.2

var world_seed: int
var ruin_center: Vector2
var ruin_height: float
var highland_center: Vector2
var clearings: Array[Vector3] = [] ## (x, z, bán kính) nơi cây cỏ không mọc; chỉ thêm trước khi nạp chunk

var swamp: IslandLand ## Myrkmýrr
var desert: IslandLand ## Rìa Múspell

var pads: Array[Vector4] = [] ## (x, z, độ cao, bán kính) nền được san phẳng; chỉ thêm trước khi nạp chunk

var _warp := FastNoiseLite.new()
var _coast := FastNoiseLite.new()
var _cliff := FastNoiseLite.new()
var _roll := FastNoiseLite.new()
var _region := FastNoiseLite.new()
var _ridge := FastNoiseLite.new()
var _knoll := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _forest := FastNoiseLite.new()
var _cluster := FastNoiseLite.new()


func is_cleared(x: float, z: float) -> bool:
	for c in clearings:
		if Vector2(c.x - x, c.y - z).length_squared() < c.z * c.z:
			return true
	return false


func _init(p_seed: int) -> void:
	world_seed = p_seed
	_setup(_warp, 1, 1.0 / 130.0, 2)
	_setup(_coast, 2, 1.0 / 190.0, 3)
	_setup(_cliff, 3, 1.0 / 62.0, 1)
	_setup(_roll, 4, 1.0 / 160.0, 2)
	_roll.fractal_gain = 0.35
	_setup(_region, 5, 1.0 / 250.0, 2)
	_setup(_ridge, 6, 1.0 / 150.0, 3)
	_ridge.fractal_gain = 0.38
	_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_setup(_knoll, 10, 1.0 / 41.0, 2)
	_knoll.fractal_gain = 0.35
	_setup(_detail, 7, 1.0 / 13.0, 2)
	_setup(_forest, 8, 1.0 / 60.0, 2)
	_setup(_cluster, 9, 1.0 / 17.0, 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = hash([p_seed, "layout"])
	# Núi nằm lệch phía sau lưng người chơi để không che Yggdrasil.
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	highland_center = -TREE_DIR.rotated(side * rng.randf_range(0.5, 1.0)) * RADIUS * 0.40
	_place_ruin(rng)
	_place_lands(side)


## Hai vùng đất nằm hai bên sườn sau đảo, không bao giờ lấn vào khoảng nhìn ra Yggdrasil. Dùng bộ ngẫu nhiên riêng để đảo cũ không đổi.
func _place_lands(side: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, "lands"])
	var bog_way := -TREE_DIR.rotated(-side * rng.randf_range(0.85, 1.10))
	var sand_way := -TREE_DIR.rotated(side * rng.randf_range(1.20, 1.40))
	swamp = IslandLand.new(&"swamp", bog_way, _shore_at(bog_way), 158.0, world_seed)
	desert = IslandLand.new(&"desert", sand_way, _shore_at(sand_way), 172.0, world_seed)
	desert.place_sights(rng)


## Khoảng cách từ tâm đảo tới bờ biển ở một hướng, lấy trung bình vài tia.
func _shore_at(way: Vector2) -> float:
	var sum := 0.0
	for k in range(-3, 4):
		var ray := way.rotated(k * 0.10)
		var reach := 420.0
		while reach > 200.0 and _natural_height(ray.x * reach, ray.y * reach, Vector2.ZERO) < 0.6:
			reach -= 4.0
		sum += reach
	return clampf(sum / 7.0, 230.0, 400.0)


func _setup(noise: FastNoiseLite, salt: int, frequency: float, octaves: int) -> void:
	noise.seed = hash([world_seed, salt]) & 0x7fffffff
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM if octaves > 1 else FastNoiseLite.FRACTAL_NONE
	noise.fractal_octaves = octaves


## Thử nhiều điểm phía bờ nhìn ra cây, lấy chỗ phẳng nhất ở cao độ dễ chịu.
func _place_ruin(rng: RandomNumberGenerator) -> void:
	var best := INF
	for i in 40:
		var p := TREE_DIR.rotated(rng.randf_range(-0.45, 0.45)) * RADIUS * rng.randf_range(0.36, 0.60)
		var h := _natural_height(p.x, p.y, Vector2.ZERO)
		var rough := 0.0
		for k in 8:
			var q := p + Vector2.from_angle(k * TAU / 8.0) * 26.0
			rough += absf(_natural_height(q.x, q.y, Vector2.ZERO) - h)
		var score := rough + absf(h - 8.0) * 5.0
		if score < best:
			best = score
			ruin_center = p
			ruin_height = clampf(h, 5.5, 11.0)


## Độ cao địa hình (m, biển = 0) tại một điểm.
func height(x: float, z: float) -> float:
	return _padded(x, z, _with_lands(x, z, _shaped_height(x, z)))


func _padded(x: float, z: float, h: float) -> float:
	for pad in pads:
		var gap := Vector2(pad.x - x, pad.y - z).length()
		if gap < pad.w * PAD_SLOPE:
			h = lerpf(pad.z, h, smoothstep(pad.w, pad.w * PAD_SLOPE, gap))
	return h


## Độ cao của riêng hòn đảo cũ, chưa nối hai vùng đất. Quy hoạch theo seed có từ trước phải hỏi hàm này để không xê dịch.
func island_height(x: float, z: float) -> float:
	return _padded(x, z, _shaped_height(x, z))


func _with_lands(x: float, z: float, old: float) -> float:
	if old >= OLD_SHORE:
		return old
	for land: IslandLand in [swamp, desert]:
		if not land.is_near(x, z):
			continue
		var inland := land.inland(x, z)
		if inland < -130.0:
			continue
		return lerpf(old, maxf(old, land.height(x, z, inland)), 1.0 - smoothstep(0.1, OLD_SHORE, old))
	return old


## Vùng đất ở một điểm: &"island", &"swamp" hoặc &"desert" (tính cả thảo nguyên khô). Gọi được từ luồng phụ.
func land_at(x: float, z: float) -> StringName:
	for land: IslandLand in [swamp, desert]:
		if land.is_near(x, z) and land.inland(x, z) > -8.0 and _shaped_height(x, z) < OLD_SHORE * 0.6:
			return land.id
	return &"island"


## Trọng số (đầm lầy, thảo nguyên khô, cát, ốc đảo, đất than hồng); rỗng khi điểm này thuộc đảo cũ.
## Tổng <= 1; phần còn lại nhân vào biome_weights().
func land_weights(x: float, z: float) -> PackedFloat32Array:
	for land: IslandLand in [swamp, desert]:
		if land.is_near(x, z):
			var old := _shaped_height(x, z)
			var out := land.weights(x, z, 1.0 - smoothstep(0.1, OLD_SHORE, old)) if old < OLD_SHORE else PackedFloat32Array()
			if not out.is_empty():
				return out
	return PackedFloat32Array()


## Như land_weights() nhưng loang mềm vào mép đảo cũ: chỉ để tô màu, không quyết định cây mọc.
func land_colors(x: float, z: float) -> PackedFloat32Array:
	for land: IslandLand in [swamp, desert]:
		if land.is_near(x, z):
			var out := land.weights(x, z, 1.0 - smoothstep(1.4, 3.6, _shaped_height(x, z)))
			if not out.is_empty():
				return out
	return PackedFloat32Array()


## Khoảnh vuông này có dính vùng đất nối thêm không; không thì khỏi hỏi từng điểm.
func touches_lands(corner: Vector2, size: float) -> bool:
	return swamp.touches(corner, size) or desert.touches(corner, size)


## 0..1: cỏ ở đây khô tới đâu. Lửa lan nhanh nhất ở thảo nguyên giữa đảo và sa mạc.
func dryness(x: float, z: float) -> float:
	var w := land_weights(x, z)
	if w.is_empty():
		return 0.35 * smoothstep(0.35, 0.8, cluster(z * 1.9 + 400.0, x * 1.9))
	return clampf(w[1] + w[2] * 0.7 + w[4] * 0.8 - w[0], 0.0, 1.0)


## Có đất (hoặc thềm nông) trong vòng margin quanh điểm này không; ngoài ra chỉ là đáy biển phẳng.
func has_ground(at: Vector2, margin: float) -> bool:
	return at.length() < RADIUS * 1.2 + margin or swamp.reaches(at, margin) or desert.reaches(at, margin)


func _shaped_height(x: float, z: float) -> float:
	var dx := x - ruin_center.x
	var dz := z - ruin_center.y
	var dist := sqrt(dx * dx + dz * dz)
	var blend := smoothstep(RUIN_FLAT, RUIN_BLEND, dist)
	var flat := ruin_height + _detail.get_noise_2d(x, z) * 0.12
	if blend <= 0.0:
		return flat
	return lerpf(flat, _natural_height(x, z, _view_frame(x, z)), blend)


## frame: (dải trống nhìn ra cây thế giới, mũi đất kẹp hai bên), xem _view_frame().
func _natural_height(x: float, z: float, frame: Vector2) -> float:
	var wx := x + _warp.get_noise_2d(x, z) * 46.0
	var wz := z + _warp.get_noise_2d(z + 900.0, x - 400.0) * 46.0
	var d := sqrt(wx * wx + wz * wz) / RADIUS
	if d > 1.35:
		return SEA_FLOOR
	# inland: khoảng cách xấp xỉ (m) tính từ mép nước vào trong đất liền.
	var inland := (0.95 - d - _coast.get_noise_2d(x, z) * 0.24) * RADIUS + frame.y * 34.0
	if inland < 0.0:
		return maxf(SEA_FLOOR, inland * 0.13)

	var open := 1.0 - frame.x
	var roll := _roll.get_noise_2d(x, z)
	var ridge := _ridge.get_noise_2d(x, z) * 0.5 + 0.5
	# Đáy thung lũng phẳng (trảng để dựng nhà), sườn dốc vừa, đỉnh đồi tròn.
	var hill := smoothstep(-0.24, 0.80, roll + hilliness(x, z) * 0.16 + frame.y * 0.30) * smoothstep(16.0, 85.0, inland) * open
	var h := 6.0 * (1.0 - exp(-inland / 46.0)) + inland * 0.012 + roll * 2.0
	h += hill * HILL * (0.95 + 0.30 * ridge)
	var high := highland(x, z) * smoothstep(0.0, 60.0, inland)
	h += high * (36.0 + 34.0 * ridge)
	if h > 65.0:
		h = 65.0 + (h - 65.0) * 0.6 # đỉnh cao nhất chừng 80-95 m
	# Bậc đá: chỉ từng khúc sườn, nên luôn có lối cỏ đi vòng lên.
	var rocky := maxf(smoothstep(0.16, 0.5, _cliff.get_noise_2d(x, z)) * smoothstep(0.10, 0.35, hill), high * 0.35)
	if rocky > 0.0:
		var size := lerpf(LEDGE, 11.0, high)
		var step := h / size
		h = lerpf(h, (floorf(step) + smoothstep(0.45, 0.95, step - floorf(step))) * size, rocky * 0.6)
	# Gò, khe rãnh: đáy trảng gần như không có.
	var rough := smoothstep(4.0, 34.0, inland) * (0.14 + 0.86 * maxf(smoothstep(0.0, 0.3, hill), high)) * (1.0 - frame.x * 0.6)
	var knoll := _knoll.get_noise_2d(x, z)
	h += rough * (knoll * 3.1 - (1.0 - smoothstep(0.0, 0.22, absf(knoll))) * 0.8)
	return h + _detail.get_noise_2d(x, z) * (0.15 + 0.5 * rough) * smoothstep(4.0, 30.0, inland)


## 0..1: vùng đồi, nơi rừng mọc dày.
func hilliness(x: float, z: float) -> float:
	return smoothstep(-0.12, 0.42, _region.get_noise_2d(x, z))


## 0..1: vùng cao nguyên đá.
func highland(x: float, z: float) -> float:
	var dx := x - highland_center.x
	var dz := z - highland_center.y
	return 1.0 - smoothstep(0.30, 1.0, sqrt(dx * dx + dz * dz) / HIGHLAND_RADIUS)


## 0..1: dải trống từ tàn tích hướng ra biển về phía cây thế giới, giữ tầm nhìn chính của game.
func view_corridor(x: float, z: float) -> float:
	return _view_frame(x, z).x


## x = dải trống ở giữa, y = hai mũi đất có rừng kẹp hai bên như cửa vịnh hẹp.
func _view_frame(x: float, z: float) -> Vector2:
	var rel := Vector2(x, z) - ruin_center
	var along := rel.dot(TREE_DIR)
	if along < -55.0:
		return Vector2.ZERO
	var across := absf(rel.dot(TREE_DIR.orthogonal())) / (32.0 + maxf(along, 0.0) * 0.26)
	across *= 1.0 + 0.22 * sin(along * 0.043 + ruin_center.x) # mép dải uốn lượn, không thẳng như đường cày
	var side := smoothstep(0.60, 1.90, across) * (1.0 - smoothstep(2.5, 3.8, across))
	return Vector2(smoothstep(-55.0, 5.0, along) * (1.0 - smoothstep(0.45, 1.70, across)),
			side * smoothstep(-10.0, 45.0, along))


## Trọng số (đồng cỏ, rừng, cao nguyên), tổng = 1. Rừng phủ gần hết; đồng cỏ là trảng ở đáy thung lũng.
func biome_weights(x: float, z: float) -> Vector3:
	var frame := _view_frame(x, z)
	var grove := _forest.get_noise_2d(x, z)
	# Lùm cây leo cả lên cao nguyên, để trên đó không trơ trụi.
	var high := smoothstep(0.38, 0.80, highland(x, z)) * (1.0 - 0.75 * smoothstep(0.02, 0.22, grove))
	var wood := smoothstep(-0.12, 0.06, _roll.get_noise_2d(x, z) * 0.9 + grove * 0.55
			+ hilliness(x, z) * 0.16 + 0.10 + frame.y * 0.3)
	wood *= 1.0 - smoothstep(0.45, 0.85, frame.x) * 0.97
	wood *= smoothstep(RUIN_FLAT + 4.0, RUIN_BLEND, Vector2(x, z).distance_to(ruin_center))
	wood *= 1.0 - high
	return Vector3(1.0 - high - wood, wood, high)


## 0..1: noise dùng để tụ cây/cỏ thành cụm.
func cluster(x: float, z: float) -> float:
	return clampf(_cluster.get_noise_2d(x, z) * 1.3 + 0.5, 0.0, 1.0)


## Độ cao trên bề mặt tam giác của lưới 1 m, trùng khít với mesh LOD0 và va chạm.
func surface_height(x: float, z: float) -> float:
	var x0 := floorf(x)
	var z0 := floorf(z)
	var fx := x - x0
	var fz := z - z0
	var a := height(x0, z0)
	var c := height(x0 + 1.0, z0 + 1.0)
	if fx > fz:
		var b := height(x0 + 1.0, z0)
		return a + (b - a) * fx + (c - b) * fz
	var d := height(x0, z0 + 1.0)
	return a + (c - d) * fx + (d - a) * fz


func normal(x: float, z: float) -> Vector3:
	return Vector3(height(x - 1.0, z) - height(x + 1.0, z), 2.0, height(x, z - 1.0) - height(x, z + 1.0)).normalized()


## Đứng sau tàn tích, nhìn xuyên qua vòng đá về phía cây thế giới.
func spawn_point() -> Vector3:
	var p := ruin_center - TREE_DIR * 27.0
	return Vector3(p.x, surface_height(p.x, p.y), p.y)
