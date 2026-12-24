class_name OceanWaves
extends RefCounted
## Bộ sóng Gerstner. CPU là nguồn duy nhất: shader nhận đúng các số này qua uniform,
## nên water_height_at() và mặt biển vẽ ra trùng nhau.

const COUNT := 4
const LENGTHS: PackedFloat32Array = [41.0, 23.0, 13.0, 7.1]
const AMPLITUDES: PackedFloat32Array = [1.05, 0.52, 0.24, 0.10] ## ở gió = 1
const SPREAD: PackedFloat32Array = [0.0, 0.42, -0.55, 0.95] ## lệch so với hướng gió (rad)
const STEEPNESS := 0.75
const CALM := 0.13 ## biên độ còn lại khi lặng gió
const FULL_DEPTH := 9.0 ## nông hơn mức này sóng thấp dần
const SHORE_SWELL := 0.12
const MAP_SIZE := 384
const MAP_EXTENT := 1536.0 ## m; bản đồ độ sâu phủ [-768, 768], ô 4 m

var params: PackedVector4Array = [] ## xy = hướng * k, z = biên độ, w = pha
var depth_map: PackedFloat32Array ## độ cao đáy, lấy mẫu song tuyến như GPU
var _phases: PackedFloat32Array = [0.0, 1.7, 3.9, 5.2]


func _init(generator: IslandGenerator) -> void:
	params.resize(COUNT)
	depth_map = _bake_depth(generator)
	advance(0.0, 0.0, 0.4)


## Tích phân pha thay vì nhân thời gian tuyệt đối: không mất chính xác khi chơi lâu.
func advance(delta: float, wind_angle: float, wind: float) -> void:
	var gain := CALM + (1.0 - CALM) * wind * wind
	for i in COUNT:
		var k := TAU / LENGTHS[i]
		_phases[i] = fposmod(_phases[i] + sqrt(9.81 * k) * delta, TAU)
		var dir := Vector2.from_angle(wind_angle + SPREAD[i])
		params[i] = Vector4(dir.x * k, dir.y * k, AMPLITUDES[i] * gain, _phases[i])


## Độ dịch của điểm lưới p; phải giống hệt wave_offset() trong ocean.gdshader.
func offset(p: Vector2) -> Vector3:
	var shelter := lerpf(SHORE_SWELL, 1.0, smoothstep(0.0, FULL_DEPTH, -floor_height(p)))
	var out := Vector3.ZERO
	for w in params:
		var k := sqrt(w.x * w.x + w.y * w.y)
		var phase := w.x * p.x + w.y * p.y - w.w
		var side := cos(phase) * w.z * STEEPNESS / k
		out += Vector3(w.x * side, sin(phase) * w.z, w.y * side) * shelter
	return out


## Mặt sóng tại toạ độ thế giới: lặp ngược độ dịch ngang của Gerstner.
func height_at(x: float, z: float) -> float:
	var target := Vector2(x, z)
	var p := target
	var o := Vector3.ZERO
	for i in 4:
		o = offset(p)
		p = target - Vector2(o.x, o.z)
	return offset(p).y


func floor_height(p: Vector2) -> float:
	var g := (p / MAP_EXTENT + Vector2(0.5, 0.5)) * MAP_SIZE - Vector2(0.5, 0.5)
	g = g.clamp(Vector2.ZERO, Vector2.ONE * (MAP_SIZE - 1.001))
	var x := int(g.x)
	var y := int(g.y)
	var i := y * MAP_SIZE + x
	return lerpf(lerpf(depth_map[i], depth_map[i + 1], g.x - x),
			lerpf(depth_map[i + MAP_SIZE], depth_map[i + MAP_SIZE + 1], g.x - x), g.y - y)


func depth_texture() -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(
			MAP_SIZE, MAP_SIZE, false, Image.FORMAT_RF, depth_map.to_byte_array()))


static func _bake_depth(generator: IslandGenerator) -> PackedFloat32Array:
	var rows: Array[PackedFloat32Array] = []
	rows.resize(MAP_SIZE)
	var cell := MAP_EXTENT / MAP_SIZE
	var bake_row := func(j: int) -> void:
		var row := PackedFloat32Array()
		row.resize(MAP_SIZE)
		var z := (j + 0.5) * cell - MAP_EXTENT * 0.5
		for i in MAP_SIZE:
			row[i] = generator.height((i + 0.5) * cell - MAP_EXTENT * 0.5, z)
		rows[j] = row
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(bake_row, MAP_SIZE, -1, true, "depth"))
	var out := PackedFloat32Array()
	for row in rows:
		out.append_array(row)
	return out
