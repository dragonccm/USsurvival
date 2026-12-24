class_name PieceMotion
extends Node
## Cử động ngắn của các mảnh (dựng lên, đổ xuống, cánh cửa) và bụi gỗ đi kèm. Chỉ chạm vào mảnh đang động.

const RAISE_TIME := 0.24
const RAISE_FROM := 0.42 ## m, trồi lên từ dưới
const FALL_GRAVITY := 15.0
const FALL_TIME := 1.1
const SWING_TIME := 0.38
const DUST := Color(0.60, 0.42, 0.24)

class Fall:
	var piece: Piece
	var wait := 0.0
	var age := 0.0
	var speed := Vector3.ZERO
	var spin := Vector3.ZERO
	var floor_y := 0.0


var _batches: PieceBatches
var _vfx: Vfx
var _ground: Callable
var _raising: Dictionary[Piece, float] = {}
var _falls: Array[Fall] = []
var _doors: Array[PieceDoor] = []
var _rng := RandomNumberGenerator.new()
var _dust := ParticleStyle.make(ParticleStyle.Tile.SMOKE, DUST, Vector2(0.18, 0.55), Vector2(0.4, 0.85),
		{"frames": 4, "glow": 0.0, "gravity": -0.3, "drag": 3.2, "wind": 0.5})
var _splinter := ParticleStyle.make(ParticleStyle.Tile.SPLINTER, Color(0.72, 0.50, 0.26), Vector2(0.11, 0.06), Vector2(0.45, 0.85), {"glow": 0.0, "drag": 1.2})
var _chip := ParticleStyle.make(ParticleStyle.Tile.DIRT, Color(0.55, 0.53, 0.50), Vector2(0.10, 0.05), Vector2(0.4, 0.8), {"glow": 0.0, "drag": 0.8})
var _spark := ParticleStyle.make(ParticleStyle.Tile.EMBER, Color(1.0, 0.72, 0.28), Vector2(0.05, 0.01), Vector2(0.5, 1.0), {"gravity": 0.8, "drag": 1.8, "glow": 1.4})


func _init(batches: PieceBatches, vfx: Vfx, ground: Callable) -> void:
	_batches = batches
	_vfx = vfx
	_ground = ground


func raise(piece: Piece) -> void:
	_raising[piece] = 0.0
	_puff(piece, 1.0)


func dismantle(piece: Piece) -> void:
	_raising.erase(piece)
	_puff(piece, 1.5)


## Mảnh đã mất va chạm và đã rời độ vững; ở đây chỉ còn cảnh rơi, xong thì tự xoá khỏi mẻ vẽ.
func collapse(piece: Piece, delay: float) -> void:
	_raising.erase(piece)
	var fall := Fall.new()
	fall.piece = piece
	fall.wait = delay
	fall.speed = Vector3(_rng.randf_range(-0.8, 0.8), 0.0, _rng.randf_range(-0.8, 0.8))
	fall.spin = Vector3(_rng.randf_range(-1.6, 1.6), _rng.randf_range(-0.5, 0.5), _rng.randf_range(-1.6, 1.6))
	var center := piece.box.center
	fall.floor_y = _ground.call(center.x, center.z)
	_falls.append(fall)


func swing(door: PieceDoor) -> void:
	if not _doors.has(door):
		_doors.append(door)


func is_busy() -> bool:
	return not (_raising.is_empty() and _falls.is_empty() and _doors.is_empty())


func _process(delta: float) -> void:
	for piece: Piece in _raising.keys():
		_raise_step(piece, delta)
	for i in range(_falls.size() - 1, -1, -1):
		if _fall_step(_falls[i], delta):
			_batches.remove(_falls[i].piece)
			_falls.remove_at(i)
	for i in range(_doors.size() - 1, -1, -1):
		if not is_instance_valid(_doors[i]) or _doors[i].swing_step(delta / SWING_TIME):
			_doors.remove_at(i)


func _raise_step(piece: Piece, delta: float) -> void:
	var t := minf(_raising[piece] + delta / RAISE_TIME, 1.0)
	_raising[piece] = t
	# Quá đà một chút rồi lắng xuống: có sức nặng mà không lắc.
	var back := 1.0 + 2.4 * pow(t - 1.0, 3.0) + 1.4 * pow(t - 1.0, 2.0)
	piece.shown = piece.at.translated(Vector3.DOWN * RAISE_FROM * (1.0 - back))
	piece.shown.basis = piece.at.basis.scaled_local(Vector3.ONE * lerpf(0.94, 1.0, back))
	piece.glow = (1.0 - t) * 0.6
	if t >= 1.0:
		piece.shown = piece.at
		piece.glow = 0.0
		_raising.erase(piece)
	_batches.refresh(piece)


## true khi đã chạm đất hoặc hết giờ.
func _fall_step(fall: Fall, delta: float) -> bool:
	fall.wait -= delta
	if fall.wait > 0.0:
		return false
	if fall.age == 0.0:
		_puff(fall.piece, 0.5)
	fall.age += delta
	fall.speed.y -= FALL_GRAVITY * delta
	var center := fall.piece.shown * fall.piece.def.contact_at
	var turned := Basis.from_euler(fall.spin * delta) * fall.piece.shown.basis
	center += fall.speed * delta
	fall.piece.shown = Transform3D(turned, center - turned * fall.piece.def.contact_at)
	_batches.refresh(fall.piece)
	if center.y > fall.floor_y + 0.25 and fall.age < FALL_TIME:
		return false
	_vfx.burst(_dust, 7, center, Vector3.UP * 0.5, 1.8, 0.7)
	_vfx.burst(_splinter, 5, center, Vector3.UP * 2.2, 2.0, 0.5)
	return true


func _puff(piece: Piece, share: float) -> void:
	var box := piece.box
	var foot := Vector3(box.center.x, box.bounds.position.y, box.center.z)
	if piece.def.place == PieceDef.Place.FOUNDATION: # phần chân kè nằm dưới đất
		foot.y = piece.at.origin.y - 0.1
	for side: float in [-0.7, 0.0, 0.7]:
		var at := foot + piece.at.basis.x * box.half.x * side
		_vfx.burst(_dust, ceili(3 * share), at, Vector3.UP * 0.35, 1.3, 0.25)
	var stony: bool = piece.def.cost.get(&"stone", 0) > 0
	_vfx.burst(_chip if stony else _splinter, ceili(6 * share), box.center.max(foot), Vector3.UP * 1.6, 2.0, 0.5)
	if share == 1.0:
		_vfx.burst(_spark, 6, foot + Vector3.UP * 0.3, Vector3.UP * 0.8, 1.0, 0.7)
