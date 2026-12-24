class_name GroundMarks
extends RefCounted
## Tấm nature_map cho shader đất và cây cỏ: đất đào, cháy sém, tàn lửa, hố nước. 1 m một điểm, cuộn vòng quanh người chơi.
## Bản đầy đủ của cả đảo nằm trong _tiles; tấm ảnh chỉ giữ 256 m gần nhất. Xem shaders/nature_bend.gdshaderinc.

const SIDE := 256
const TILE := 16
const HALF := SIDE / TILE / 2 ## số mảnh mỗi phía
const TILES_PER_FRAME := 3
const GAP := 0.10 ## giây giữa hai lần đưa lên GPU khi lửa đang lan

var _tiles: Dictionary[Vector2i, Dictionary] = {} ## mảnh -> {đỉnh: rgba gói 32 bit}
var _bytes := PackedByteArray()
var _texture: ImageTexture
var _center := Vector2i(1 << 20, 0) ## tính theo mảnh
var _pending: Array[Vector2i] = []
var _dirty := true
var _wait := 0.0


func _init() -> void:
	_bytes.resize(SIDE * SIDE * 4)
	_texture = ImageTexture.create_from_image(Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RGBA8, _bytes))
	RenderingServer.global_shader_parameter_set(&"nature_map", _texture.get_rid())


func free_all() -> void:
	RenderingServer.global_shader_parameter_set(&"nature_map", preload("res://shaders/textures/nature_none.png").get_rid())
	RenderingServer.global_shader_parameter_set(&"nature_at", Vector4.ZERO)


## off: độ lệch của DugSoil; height: cao độ sau khi đào.
func set_dug(v: Vector2i, off: float, height: float) -> void:
	_put(v, 0, 0.0 if off == 0.0 else 0.35 + 0.65 * clampf(absf(off) / DugSoil.DEEPEST, 0.0, 1.0))
	_put(v, 3, clampf(-height / 3.0, 0.0, 1.0) if off < 0.0 else 0.0)
	_wait = 0.0


func set_scorch(v: Vector2i, amount: float) -> void:
	_put(v, 1, amount)


func set_heat(v: Vector2i, amount: float) -> void:
	_put(v, 2, amount)


func value(v: Vector2i, channel: int) -> float:
	var tile: Dictionary = _tiles.get(_tile_of(v), {})
	return ((int(tile.get(v, 0)) >> (channel * 8)) & 255) / 255.0


func update(center: Vector3, clock: float, delta: float) -> void:
	var want := _tile_of(Vector2i(roundi(center.x), roundi(center.z)))
	if want != _center:
		_slide(want)
	for i in mini(TILES_PER_FRAME, _pending.size()):
		_draw_tile(_pending.pop_back())
	_wait -= delta
	if _dirty and _wait <= 0.0:
		_wait = GAP
		_dirty = false
		_texture.update(Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RGBA8, _bytes))
	var middle := Vector2(_center * TILE)
	RenderingServer.global_shader_parameter_set(&"nature_at", Vector4(middle.x, middle.y, clock, 0.0))


func _slide(want: Vector2i) -> void:
	var window := Rect2i(want - Vector2i.ONE * HALF, Vector2i.ONE * HALF * 2)
	var old := Rect2i(_center - Vector2i.ONE * HALF, Vector2i.ONE * HALF * 2)
	_center = want
	_pending = _pending.filter(func(tile: Vector2i) -> bool: return window.has_point(tile))
	for y in range(window.position.y, window.end.y):
		for x in range(window.position.x, window.end.x):
			if not old.has_point(Vector2i(x, y)):
				_pending.append(Vector2i(x, y))
	if _pending.size() > 64: # vừa vào game hoặc vừa hồi sinh ở xa
		for tile in _pending:
			_draw_tile(tile)
		_pending.clear()


func _draw_tile(tile: Vector2i) -> void:
	var corner := tile * TILE
	for z in TILE:
		var row := (((corner.y + z) & 255) * SIDE + (corner.x & 255)) * 4
		for k in range(0, TILE * 4, 8):
			_bytes.encode_u64(row + k, 0)
	var spots: Dictionary = _tiles.get(tile, {})
	for v: Vector2i in spots:
		_bytes.encode_u32(((v.y & 255) * SIDE + (v.x & 255)) * 4, spots[v])
	_dirty = true


func _put(v: Vector2i, channel: int, amount: float) -> void:
	var tile := _tile_of(v)
	if not _tiles.has(tile):
		_tiles[tile] = {}
	var spots := _tiles[tile]
	var was := int(spots.get(v, 0))
	var now := (was & ~(255 << (channel * 8))) | (roundi(clampf(amount, 0.0, 1.0) * 255.0) << (channel * 8))
	if now == was:
		return
	if now == 0:
		spots.erase(v)
	else:
		spots[v] = now
	var gap := tile - _center
	if gap.x >= -HALF and gap.y >= -HALF and gap.x < HALF and gap.y < HALF and not _pending.has(tile):
		_bytes.encode_u32(((v.y & 255) * SIDE + (v.x & 255)) * 4, now)
		_dirty = true


static func _tile_of(v: Vector2i) -> Vector2i:
	return Vector2i(v.x >> 4, v.y >> 4)
