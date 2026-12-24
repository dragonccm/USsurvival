class_name Digger
extends RefCounted
## Nhát xẻng: chỗ nào đào được, mỗi nhát ăn bao nhiêu, moi lên được gì. Đất thật nằm ở DugSoil.

const RADIUS := 1.75 ## m
const DEPTH := 0.45 ## m ở tâm mỗi nhát
const HEAP := 0.40 ## m mỗi nhát đắp
const REACH := 1.55 ## m trước mặt
const DIRT := 2 ## đất được mỗi nhát đào, và tốn mỗi nhát đắp: đào rồi lấp lại thì hoà
const ROCK_SLOPE := 0.30 ## dốc hơn mức này là đá gốc, khớp với lớp đá trong terrain.gdshader
const DEEP_WATER := -0.9
const ROOTS := 0.95 ## m quanh gốc cây đất bị rễ giữ chặt
const FOOTING := 1.3 ## m quanh chân mảnh nhà
const LIMIT: Array[String] = ["Đá tảng chặn dưới đáy, không đào sâu hơn được", "Đất đắp cao nữa thì lở mất"]

var zones: Callable ## () -> Array[Dictionary] {at, radius, reason}: BuildRules.zones
var pieces: Callable ## (AABB) -> Array[Piece]: Stability.near

var _world: World
var _vfx: Vfx
var _rng := RandomNumberGenerator.new()
var _clod := ParticleStyle.make(ParticleStyle.Tile.DIRT, Color(0.40, 0.21, 0.10), Vector2(0.20, 0.10), Vector2(0.55, 1.05), {"glow": 0.0, "gravity": -13.0, "drag": 0.5})
var _crumb := ParticleStyle.make(ParticleStyle.Tile.DIRT, Color(0.26, 0.13, 0.07), Vector2(0.09, 0.05), Vector2(0.4, 0.9), {"glow": 0.0, "gravity": -12.0, "drag": 0.8})
var _dust := ParticleStyle.make(ParticleStyle.Tile.SMOKE, Color(0.56, 0.30, 0.14), Vector2(0.30, 0.95), Vector2(0.5, 1.1), {"last": Color(0.34, 0.20, 0.16), "frames": 4, "glow": 0.0, "gravity": 0.3, "drag": 3.0, "wind": 0.5})
var _blade := ParticleStyle.make(ParticleStyle.Tile.LEAF, Color(0.34, 0.62, 0.20), Vector2(0.12, 0.08), Vector2(0.6, 1.3), {"glow": 0.0, "gravity": -4.0, "drag": 1.8, "wind": 0.6})
var _drop := ParticleStyle.make(ParticleStyle.Tile.STREAK, Color(0.60, 0.86, 0.95), Vector2(0.05, 0.02), Vector2(0.3, 0.6), {"glow": 0.35, "stretch": 0.03, "gravity": -12.0, "drag": 0.6})


func _init(world: World, vfx: Vfx) -> void:
	_world = world
	_vfx = vfx
	_rng.randomize()


## "" nếu đào (depth > 0) hoặc đắp được ở đây.
func refusal(at: Vector3, radius: float, depth: float) -> String:
	var flat := Vector2(at.x, at.z)
	if zones.is_valid():
		for zone: Dictionary in zones.call():
			if flat.distance_to(zone.at) < float(zone.radius) + radius:
				return "Chốn này có lời nguyền giữ đất, lưỡi xẻng bật ra"
	if _world.height_at(at.x, at.z) < DEEP_WATER and depth > 0.0:
		return "Nước ở đây quá sâu"
	if 1.0 - _world.generator.normal(at.x, at.z).y > ROCK_SLOPE:
		return "Đá gốc cứng quá, xẻng không ăn"
	for piece in _pieces_near(at, radius):
		if piece.box.bounds.grow(0.35).intersects(AABB(at - Vector3(0.2, 6.0, 0.2), Vector3(0.4, 12.0, 0.4))):
			return "Nhà đang tựa vào chỗ đất này"
	for hold: Vector3 in _roots(at, 1.0):
		if flat.distance_to(Vector2(hold.x, hold.y)) < hold.z:
			return "Rễ cây và đá giữ chặt đất, dọn chúng trước đã"
	return ""


## (đỉnh) -> true nếu đỉnh lưới này không được xê dịch: chân nhà, rễ cây, chốn linh thiêng.
func lock(at: Vector3, radius: float) -> Callable:
	var span := radius + 5.0 # đất lở lan xa hơn nhát xẻng
	var holds := _roots(at, span)
	var feet: Array[Rect2] = []
	for piece in _pieces_near(at, span):
		var box: AABB = piece.box.bounds
		feet.append(Rect2(box.position.x, box.position.z, box.size.x, box.size.z).grow(FOOTING))
	var sacred: Array = zones.call() if zones.is_valid() else []
	return func(v: Vector2i) -> bool:
		var p := Vector2(v)
		for hold in holds:
			if p.distance_squared_to(Vector2(hold.x, hold.y)) < hold.z * hold.z:
				return true
		for foot in feet:
			if foot.has_point(p):
				return true
		for zone: Dictionary in sacred:
			if p.distance_to(zone.at) < zone.radius:
				return true
		return false


## Một nhát xẻng của người chơi. true nếu có việc xảy ra (để khựng tay và rung máy).
func strike(player: Player, fill := false) -> bool:
	var ahead := -player.global_basis.z
	var at := player.global_position + ahead * REACH
	at.y = _world.height_at(at.x, at.z)
	if fill and player.state.count_of(&"dirt") < DIRT:
		_tell(player, "Cần %d Đất để đắp" % DIRT)
		return false
	if fill and _is_occupied(at):
		_tell(player, "Có kẻ đang đứng chắn chỗ này")
		return false
	var was_grass := _world.soil().offset(Vector2i(roundi(at.x), roundi(at.z))) == 0.0
	var done := _world.dig(at, RADIUS, -HEAP if fill else DEPTH)
	if done.refusal != "":
		_tell(player, done.refusal)
		_vfx.burst(_crumb, 6, at + Vector3.UP * 0.1, Vector3.UP * 1.5, 1.2, 0.2)
		return false
	_burst(at, ahead, fill, was_grass)
	if fill:
		player.state.try_pay({&"dirt": DIRT})
	else:
		_unearth(player, at, ahead)
	return true


## Những gì lẫn trong đất tuỳ vùng và độ sâu: [món, số lượng].
func finds(at: Vector3) -> Array[Array]:
	var out: Array[Array] = [[&"dirt", DIRT]]
	var deep := -_world.soil().surface(at.x, at.z)
	var ground := _world.height_at(at.x, at.z)
	var land: StringName = _world.land_at(at)
	var clay := 0.42 if land == &"swamp" else (0.30 if ground < 2.4 and land == &"island" else 0.07)
	var iron := 0.04 + 0.06 * clampf(deep - 0.8, 0.0, 2.0)
	if land == &"swamp" or land == &"desert": # quặng sắt đầm lầy, và đất đỏ rìa Múspell
		iron += 0.10
	iron += 0.12 * _world.generator.highland(at.x, at.z)
	if _rng.randf() < clay:
		out.append([&"clay", _rng.randi_range(1, 2)])
	if _rng.randf() < iron:
		out.append([&"iron_ore", 1])
	if _rng.randf() < 0.10 + 0.08 * deep:
		out.append([&"stone", 1])
	if _rng.randf() < 0.03:
		out.append([&"bone", 1])
	if land == &"desert" and _rng.randf() < 0.05 + 0.08 * _world.generator.highland(at.x, at.z):
		out.append([&"ember_shard", 1])
	return out


func _unearth(player: Player, at: Vector3, ahead: Vector3) -> void:
	for found in finds(at):
		if not ItemCatalog.knows(found[0]):
			continue
		var pickup := Pickup.drop(_world.get_parent(), found[0], at + Vector3.UP * 0.35, found[1])
		var side := ahead.rotated(Vector3.UP, _rng.randf_range(1.9, 4.4))
		pickup.toss(Vector3.UP * _rng.randf_range(2.8, 3.8) + side * _rng.randf_range(0.5, 1.2), _world.height_at)
	player.shake(0.12)


func _burst(at: Vector3, ahead: Vector3, fill: bool, was_grass: bool) -> void:
	var up := at + Vector3.UP * 0.15
	if fill: # đất đổ ụp xuống
		_vfx.burst(_clod, 16, up + Vector3.UP * 0.9, Vector3.DOWN * 1.5, 1.6, 0.6)
		_vfx.burst(_crumb, 14, up + Vector3.UP * 0.4, Vector3.UP * 0.6, 2.2, 0.7)
		_vfx.burst(_dust, 6, up, Vector3.UP * 0.4, 2.2, 0.7)
		return
	# Hất chếch qua vai về phía sau.
	var side := ahead.rotated(Vector3.UP, 2.2)
	_vfx.burst(_clod, 18, up, Vector3.UP * 4.4 + side * 1.6, 1.5, 0.45)
	_vfx.burst(_crumb, 20, up, Vector3.UP * 3.0 + side * 1.0, 2.0, 0.55)
	_vfx.burst(_dust, 4, up, Vector3.UP * 0.7 + side * 0.6, 1.0, 0.5)
	if was_grass:
		_vfx.burst(_blade, 14, up, Vector3.UP * 2.6 + side * 0.8, 1.6, 0.8)
	if at.y < 0.1:
		_vfx.burst(_drop, 16, up, Vector3.UP * 3.0, 2.0, 0.4)


func _tell(player: Player, text: String) -> void:
	if player.is_local:
		Events.notice.emit(text)


func _is_occupied(at: Vector3) -> bool:
	for node: Node3D in _world.get_tree().get_nodes_in_group(Combat.GROUP):
		if node.is_alive() and Vector2(node.global_position.x - at.x, node.global_position.z - at.z).length() < 1.0 and absf(node.global_position.y - at.y) < 2.0:
			return true
	return false


func _pieces_near(at: Vector3, radius: float) -> Array:
	if not pieces.is_valid():
		return []
	var span := radius + FOOTING
	return (pieces.call(AABB(at - Vector3(span, 8.0, span), Vector3(span * 2.0, 16.0, span * 2.0))) as Array).filter(
			func(piece: Piece) -> bool: return piece.grounded)


## (x, z, bán kính) quanh cây và đá còn đứng: đất ở đó không xê dịch, kẻo gốc cây lơ lửng.
func _roots(at: Vector3, reach: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for spot in _world.plants_near(at, reach + 3.5):
		var def := spot.slot.def
		if def.collision_radius <= 0.0 and def.collision_height < 2.5:
			continue
		var girth := maxf(spot.radius(), 0.1) + ROOTS
		var half := def.collision_length * spot.size * 0.5
		if half <= 0.0:
			out.append(Vector3(spot.position.x, spot.position.z, girth))
			continue
		var along := (spot.record.basis as Basis).z
		for i in range(-ceili(half), ceili(half) + 1):
			var p := spot.position + along * clampf(i, -half, half)
			out.append(Vector3(p.x, p.z, girth))
	return out
