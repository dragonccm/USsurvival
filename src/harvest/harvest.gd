class_name Harvest
extends Node3D
## Chặt cây, đập đá: đếm nhát, rung cây, cho đổ, nhả vật liệu. World giữ cây nào còn đứng.

const REACH := 1.95 ## m từ người tới vỏ cây
const ARC := 65.0 ## độ, mỗi bên
const TOUCHING := 0.6 ## m; sát thế này thì quay hướng nào cũng trúng
const FORGET := 45.0 ## giây: bỏ dở lâu thì vết chém liền lại
const SHIVER_TIME := 0.55
const FALL_DAMAGE := 26.0 ## cộng thêm theo chiều dài thân
const FALL_DAMAGE_PER_METER := 5.0
const FALL_REACH := 1.5
const SLAM_SHAKE := 0.55
const POOL := 3
const PILE := 3 ## số vật liệu trong một đống nhặt
const PILES_MAX := 7

var fx: HarvestFx

var _world: World
var _wounds: Dictionary[Vector2i, Vector2] = {} ## spot_key -> (số nhát đã trúng, lúc trúng nhát cuối)
var _shivers: Array[Dictionary] = [] ## {spot, axis, strength, time}
var _falling: Array[FelledPlant] = []
var _drops: Array[Dictionary] = [] ## {wait, id, count, at, toss}: nhả rải ra cho khỏi dồn vào một khung hình
var _gowns: Dictionary[StringName, Mesh] = {} ## loài -> mesh dùng shader tan rã
var _caps: Dictionary[StringName, Mesh] = {}
var _clock := 0.0
var _scold := 0.0 ## lúc được phép nhắc lại chuyện thiếu cuốc
var _player: Player ## người chém gần nhất, để rung camera và tính công


func setup(world: World, _state: WorldState) -> void:
	_world = world
	fx = HarvestFx.new(Vfx.of(self))
	for slot in world.plant_slots():
		if HarvestRules.RULES.has(slot.id):
			_gowns[slot.id] = _dissolving(slot.lods[0])
	for id: StringName in StumpField.KINDS:
		var bark: StringName = StumpField.KINDS[id].bark
		if not _caps.has(bark):
			_caps[bark] = _dissolving(StumpField.part_of(bark, "cap"))
	var looks: Array[StringName] = [&"pine_b", &"birch", &"rock_a"] # đủ mọi kiểu đỉnh và shader để biên dịch sẵn
	for i in POOL:
		var plant := FelledPlant.new()
		add_child(plant)
		plant.wear(_gowns[looks[i]], _caps[&"stump_pine"])
		plant.landed.connect(_on_landed)
		plant.lying.connect(_on_lying)
		_falling.append(plant)
		Vfx.of(self).warm(plant)
	for model in Pickup.warm_models():
		add_child(model)
		Vfx.of(self).warm(model)


## Nhát rìu không trúng kẻ địch nào thì hỏi tới đây. true nếu trúng cây hoặc đá.
func strike(player: Player) -> bool:
	var spot := aim(player.global_position, -player.global_basis.z)
	if spot == null:
		return false
	_player = player
	var key: Vector2i = spot.record.key
	var wound: Vector2 = _wounds.get(key, Vector2.ZERO)
	var rule: Dictionary = HarvestRules.RULES[spot.id()]
	var kind: HarvestRules.Kind = rule.kind
	var weapon := player.weapon
	var bite := weapon.mine_power if kind == HarvestRules.Kind.ROCK else weapon.fell_power
	if rule.has("needs") and weapon.job != rule.needs: # quặng, đá cứng: lưỡi nảy ra, chỉ có tia lửa
		bite = 0.0
		if _clock > _scold:
			_scold = _clock + 6.0
			Events.notice.emit("Cứng quá! Phải có cuốc chim mới đập nổi")
	var done := bite if _clock - wound.y > FORGET else wound.x + bite
	var hits := roundi(done)
	_wounds[key] = Vector2(done, _clock)
	var back := _flat(player.global_position - spot.position).normalized()
	var near := _nearest_point(spot, player.global_position)
	near.y = player.global_position.y + minf(1.05, spot.height() * 0.7) if kind == HarvestRules.Kind.TREE else spot.position.y + spot.height() * 0.8
	fx.blow(kind, near + back * HarvestRules.girth(spot) * (1.0 if kind == HarvestRules.Kind.TREE else 0.5), back)
	if done >= HarvestRules.blows(spot) - 0.01:
		_wounds.erase(key)
		_fell(spot, kind, -back)
	else:
		_shiver(spot, -back, 0.03 + 0.018 * hits)
		if kind == HarvestRules.Kind.TREE:
			var tall := spot.slot.lods[0].get_aabb().end.y * spot.size
			fx.shed(spot.id(), spot.position + Vector3.UP * minf(tall * 0.55, 6.0), minf(tall * 0.2, 1.8), 5 + 3 * hits)
	return true


## Thứ chặt được mà nhát rìu từ đây sẽ trúng; null nếu không có.
func aim(from: Vector3, forward: Vector3) -> PlantSpot:
	var best: PlantSpot
	var best_score := INF
	for spot in _world.plants_near(from, REACH + 4.5): # 4,5: nửa chiều dài thân cây đổ lớn nhất
		if not HarvestRules.RULES.has(spot.id()):
			continue
		var to := _flat(_nearest_point(spot, from) - from)
		var gap := to.length() - HarvestRules.girth(spot)
		var rise := spot.position.y - from.y
		var under := gap < 0.0 # đang đứng lên nó: bổ thẳng xuống, quay hướng nào cũng trúng
		if gap > REACH or rise > 1.7 or rise + maxf(spot.height(), 0.4) < (-1.2 if under else -0.6):
			continue
		var off := rad_to_deg(_flat(forward).angle_to(to)) if to.length() > 0.01 else 0.0
		if not under and (off > ARC and gap > TOUCHING or off > 110.0):
			continue
		var score := gap + off / 45.0
		if score < best_score:
			best_score = score
			best = spot
	return best


## Vật liệu chưa thành đống trên đất, để ghi vào file lưu: [id, số lượng, x, y, z].
func pending() -> Array:
	var out := []
	for drop in _drops:
		out.append([String(drop.id), drop.count, drop.at.x, drop.at.y, drop.at.z])
	for plant in _falling:
		if plant.phase in [FelledPlant.Phase.FALL, FelledPlant.Phase.REST]:
			var at := plant.spot.position + plant.direction * plant.length * 0.35
			out.append([String(HarvestRules.RULES[plant.spot.id()].item), HarvestRules.amount(plant.spot), at.x, _world.height_at(at.x, at.z), at.z])
	return out


func stats() -> Dictionary:
	return {"falling": _falling.filter(func(p: FelledPlant) -> bool: return not p.is_idle()).size(), "drops": _drops.size()}


func _process(delta: float) -> void:
	_clock += delta
	for i in range(_shivers.size() - 1, -1, -1):
		var s := _shivers[i]
		s.time += delta
		if s.time >= SHIVER_TIME:
			_world.pose_plant(s.spot, Basis())
			_shivers.remove_at(i)
		else:
			_world.pose_plant(s.spot, Basis(s.axis, s.strength * exp(-6.5 * s.time) * sin(s.time * 34.0)))
	for i in range(_drops.size() - 1, -1, -1):
		_drops[i].wait -= delta
		if _drops[i].wait <= 0.0:
			_release(_drops[i])
			_drops.remove_at(i)


func _shiver(spot: PlantSpot, away: Vector3, strength: float) -> void:
	_still(spot)
	# Cây cao thì góc nhỏ hơn cho cùng một độ lắc ở ngọn.
	var tall := spot.slot.lods[0].get_aabb().end.y * spot.size
	_shivers.append({"spot": spot, "axis": Vector3.UP.cross(away).normalized(), "strength": strength * clampf(5.0 / tall, 0.25, 1.6), "time": 0.0})


func _still(spot: PlantSpot) -> void:
	for i in range(_shivers.size() - 1, -1, -1):
		if _shivers[i].spot.record.key == spot.record.key:
			_shivers.remove_at(i)


func _fell(spot: PlantSpot, kind: HarvestRules.Kind, away: Vector3) -> void:
	_still(spot)
	_world.fell_plant(spot)
	var plant := _borrow()
	var bark: StringName = StumpField.KINDS.get(spot.id(), {}).get("bark", &"")
	plant.wear(_gowns[spot.id()], _caps.get(bark), spot.tint())
	if kind == HarvestRules.Kind.TREE:
		plant.topple(spot, away, _world.height_at)
		return
	plant.crumble(spot)
	_player.shake(0.3)
	var middle := spot.position + Vector3.UP * spot.height() * 0.5
	if kind == HarvestRules.Kind.ROCK:
		fx.crumble(middle, spot.radius())
	else:
		fx.splinter(middle, maxf(spot.radius(), spot.slot.def.collision_length * spot.size * 0.3))
	_scatter_drops(spot, func(share: float) -> Vector3:
		var side := (spot.record.basis as Basis).z * (share - 0.5) * spot.slot.def.collision_length * spot.size * 0.8
		return middle + side + Vector3.FORWARD.rotated(Vector3.UP, share * TAU) * spot.radius() * 0.6, 0.02)


func _on_landed(plant: FelledPlant) -> void:
	fx.slam(plant.along(0.4), plant.along(plant.length * 0.92), _world.height_at, plant.spot.id())
	_crush(plant)
	var middle := plant.along(plant.length * 0.5)
	# Cây quanh đó rùng mình theo.
	var shaken := 0
	for other in _world.plants_near(middle, plant.length * 0.5 + 1.5):
		if shaken < 5 and HarvestRules.RULES.get(other.id(), {}).get("kind") == HarvestRules.Kind.TREE:
			_shiver(other, plant.direction, 0.03)
			shaken += 1
	if is_instance_valid(_player):
		var gap := _player.global_position.distance_to(middle)
		_player.shake(SLAM_SHAKE * clampf(plant.length / 9.0, 0.35, 1.6) * clampf(1.4 - gap / 22.0, 0.15, 1.0))


func _on_lying(plant: FelledPlant) -> void:
	for i in 5:
		fx.release(plant.along(plant.length * (0.12 + 0.18 * i)) + Vector3.UP * 0.2, 7, 0.7)
	_scatter_drops(plant.spot, func(share: float) -> Vector3:
		return plant.along(plant.length * lerpf(0.10, 0.62, share)) + Vector3.UP * 0.25, 0.06)


## Kẻ địch và thú đứng dưới thân cây đổ.
func _crush(plant: FelledPlant) -> void:
	if not is_instance_valid(_player):
		return
	var from := plant.along(0.0)
	var to := plant.along(plant.length)
	for target in Combat.enemies_near(get_tree(), from.lerp(to, 0.5), plant.length * 0.5 + 2.5, _player.faction):
		var at: Vector3 = target.aim_point()
		if Geometry3D.get_closest_point_to_segment(at, from, to).distance_to(at) > FALL_REACH:
			continue
		var hit := HitInfo.create(_player, _player.faction, {&"blunt": FALL_DAMAGE + FALL_DAMAGE_PER_METER * plant.length}, 80.0)
		hit.origin = from
		hit.knockback = 4.0
		hit.can_parry = false
		target.take_hit(hit)


## where(0..1) -> chỗ bật ra, trải đều theo thân.
func _scatter_drops(spot: PlantSpot, where: Callable, gap: float) -> void:
	var rule: Dictionary = HarvestRules.RULES[spot.id()]
	var left := HarvestRules.amount(spot)
	var piles := clampi(ceili(float(left) / PILE), 1, PILES_MAX)
	for i in piles:
		var count := ceili(float(left) / (piles - i))
		left -= count
		_queue_drop(rule.item, count, where.call((i + 0.5) / piles), i * gap)
	var extra: Dictionary = rule.get("extra", {}) # {id: xác suất}, lớn hơn 1 thì chắc chắn được từng ấy món
	for id: StringName in extra:
		var many := int(extra[id]) + int(randf() < fposmod(extra[id], 1.0))
		if many > 0:
			_queue_drop(id, many, where.call(randf()), piles * gap)
	if randf() < rule.resin:
		_queue_drop(&"resin", randi_range(1, HarvestRules.RESIN_MAX), where.call(randf()), piles * gap)


func _queue_drop(id: StringName, count: int, at: Vector3, wait: float) -> void:
	var toss := Vector3.UP * randf_range(2.6, 3.6) + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(0.5, 1.3)
	_drops.append({"wait": wait, "id": id, "count": count, "at": at, "toss": toss})


func _release(drop: Dictionary) -> void:
	var pickup := Pickup.drop(get_parent(), drop.id, drop.at, drop.count)
	pickup.toss(drop.toss, _world.height_at)


## Hết chỗ thì lấy cây đã tan gần xong nhất.
func _borrow() -> FelledPlant:
	for plant in _falling:
		if plant.is_idle():
			return plant
	var oldest := _falling[0]
	for plant in _falling:
		if plant.phase > oldest.phase:
			oldest = plant
	if oldest.phase != FelledPlant.Phase.FADE: # chưa nhả gỗ mà bị lấy chỗ thì trả gỗ ngay
		_on_lying(oldest)
	return oldest


## Điểm gần nhất trên trục của vật: khúc gỗ nằm dài theo Z, còn lại là tâm.
func _nearest_point(spot: PlantSpot, from: Vector3) -> Vector3:
	var half := spot.slot.def.collision_length * spot.size * 0.5
	if half <= 0.0:
		return spot.position
	var along := (spot.record.basis as Basis).z * half
	return Geometry3D.get_closest_point_to_segment(from, spot.position - along, spot.position + along)


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## Bản mesh dùng shader tan rã, luôn hiện dù ở khoảng cách nào.
static func _dissolving(source: Mesh) -> Mesh:
	var mesh := source.duplicate() as Mesh
	for s in mesh.get_surface_count():
		var mat := mesh.surface_get_material(s)
		var worn: ShaderMaterial = (ScatterLibrary.convert_material(mat, false, false) if mat is BaseMaterial3D else mat.duplicate())
		worn.shader = preload("res://shaders/foliage_dissolve.gdshader") if worn.shader == ScatterLibrary.FOLIAGE else preload("res://shaders/prop_dissolve.gdshader")
		worn.set_shader_parameter("lod_min", 0.0)
		worn.set_shader_parameter("lod_max", 10000.0)
		worn.set_shader_parameter("shrink_from", 10000.0)
		mesh.surface_set_material(s, worn)
	return mesh
