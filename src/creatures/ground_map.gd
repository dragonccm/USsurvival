class_name GroundMap
extends RefCounted
## Độ cao địa hình cho AI. Nhớ lại các đỉnh lưới 1 m vì mỗi lần hỏi World tốn cỡ 10 µs noise.
## Nội suy đúng hai tam giác mỗi ô như IslandGenerator.surface_height nên khớp với mặt va chạm.

const DEEP := -0.5 ## đất thấp hơn mức này là nước sâu; mặt biển ở y = 0
const CACHE_LIMIT := 12000

var _world: Node ## chỉ cần height_at
var _corners: Dictionary[Vector2i, float] = {}


func _init(world: Node) -> void:
	_world = world


func height(x: float, z: float) -> float:
	var x0 := floori(x)
	var z0 := floori(z)
	var fx := x - x0
	var fz := z - z0
	var a := _corner(x0, z0)
	var c := _corner(x0 + 1, z0 + 1)
	if fx > fz:
		var b := _corner(x0 + 1, z0)
		return a + (b - a) * fx + (c - b) * fz
	var d := _corner(x0, z0 + 1)
	return a + (c - d) * fx + (d - a) * fz


func at(point: Vector3) -> Vector3:
	return Vector3(point.x, height(point.x, point.z), point.z)


func normal(x: float, z: float) -> Vector3:
	return Vector3(height(x - 0.6, z) - height(x + 0.6, z), 1.2, height(x, z - 0.6) - height(x, z + 0.6)).normalized()


## Đường ngắm có bị đồi che không. Cần vì ngoài 20 m địa hình không có va chạm để bắn tia.
func clear_line(a: Vector3, b: Vector3) -> bool:
	var steps := int(a.distance_to(b) / 4.0)
	for i in range(1, steps):
		var p := a.lerp(b, float(i) / steps)
		if height(p.x, p.z) > p.y:
			return false
	return true


## Chỗ đứng được: trên cạn và không dốc trong bán kính radius.
func is_standable(point: Vector3, radius: float, max_rise: float) -> bool:
	var h := height(point.x, point.z)
	if h < 0.6:
		return false
	for i in 6:
		var p := Vector2.from_angle(i * TAU / 6.0) * radius
		var edge := height(point.x + p.x, point.z + p.y)
		if absf(edge - h) > max_rise or edge < 0.3:
			return false
	return true


func _corner(x: int, z: int) -> float:
	var key := Vector2i(x, z)
	if _corners.has(key):
		return _corners[key]
	if _corners.size() >= CACHE_LIMIT:
		_corners.clear()
	var h: float = _world.height_at(x, z)
	_corners[key] = h
	return h
