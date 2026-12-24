class_name Creatures
extends Node3D
## Quản lý mọi sinh vật: pool, trại theo seed, quái đêm, lượt đánh. Mọi con được tick từ đây.

const DEFS := "res://data/creatures/%s.tres"
const PICKUP := "res://src/survival/pickup.gd"
const ACTIVE_LIMIT := 12 ## không tính linh hồn đồng minh
const TICK_RANGE := 110.0 ## xa hơn thì ngủ tại chỗ; phải xa hơn tầm nhìn thấy quái
const SURVEY_STEP := 0.5
const EAR_RANGE := 20.0
const NEIGHBOUR_RANGE := 2.6
const PART_STEP := 0.05 ## m mỗi tick
const WARM: Dictionary[StringName, int] = {&"draugr": 4, &"skeleton_archer": 2, &"ice_wolf": 1}

var ground: GroundMap
var slots := AttackSlots.new()
var arrows := ArrowPool.new()
var camps: CampKeeper
var night: NightWatch
var tick_usec := 0 ## thời gian CPU của tick gần nhất

var _state: WorldState
var _focus: Node3D
var _active: Array[Creature] = []
var _pool: Dictionary[StringName, Array] = {}
var _defs: Dictionary[StringName, FoeDef] = {}
var _to_warm: Array[StringName] = []
var _survey_wait := 0.0


func _ready() -> void:
	add_child(arrows)
	Events.combat_hit.connect(_on_combat_hit)


## world chỉ cần height_at (và generator, spawn_point nếu muốn có trại).
func setup(world: Node, state: WorldState) -> void:
	_state = state
	ground = GroundMap.new(world)
	night = NightWatch.new(self)
	var plan: Array[Dictionary] = []
	if world.has_method(&"spawn_point"):
		plan = CampPlanner.plan(state.world_seed, world.spawn_point(), ground, world.get(&"generator"))
		var graves := GraveStones.new()
		add_child(graves)
		graves.build(plan, ground, state.world_seed)
	camps = CampKeeper.new(self, plan)
	for id in WARM:
		for i in WARM[id]:
			_to_warm.append(id)


func set_focus(target: Node3D) -> void:
	_focus = target


## Gọi ra có diễn clip xuất hiện. summoner khác null thì thành đồng minh, sống lifetime giây.
func spawn(id: StringName, at: Vector3, summoner: Node3D = null, lifetime := 0.0) -> Creature:
	return _spawn(id, at, summoner, lifetime, true)


## Đứng sẵn ở đó, không diễn: dùng cho quái ở trại.
func spawn_quiet(id: StringName, at: Vector3) -> Creature:
	return _spawn(id, at, null, 0.0, false)


func recycle(creature: Creature) -> void:
	if not creature.is_active():
		return
	_active.erase(creature)
	creature.deactivate()
	_pool.get_or_add(creature.def.id, []).append(creature)


func active() -> Array[Creature]:
	return _active


func is_full() -> bool:
	return _active.reduce(func(n: int, c: Creature) -> int: return n + int(not c.is_ally()), 0) >= ACTIVE_LIMIT


## Ngày hiện tại tính cả phần lẻ.
func today() -> float:
	return _state.day + _state.time_of_day / WorldState.HOURS


func alert_allies(who: Creature, target: Node3D) -> void:
	for other in _active:
		if other != who and other.is_alive() and other.faction == who.faction \
				and other.global_position.distance_to(who.global_position) < who.def.alert_range:
			other.senses.alert(target)


func neighbours(who: Creature) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var at := who.global_position
	for other in _active:
		if other != who and not other.killed and other.global_position.distance_squared_to(at) < NEIGHBOUR_RANGE * NEIGHBOUR_RANGE:
			out.append(other.global_position)
	if is_instance_valid(_focus) and _focus.global_position.distance_squared_to(at) < NEIGHBOUR_RANGE * NEIGHBOUR_RANGE:
		out.append(_focus.global_position)
	return out


## Không có vật cản nào ở chỗ này (để draugr không trồi lên giữa thân cây).
func is_free(at: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.5
	query.shape = shape
	query.transform.origin = at + Vector3.UP * 1.3
	query.collision_mask = Combat.WORLD_MASK
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func is_unseen(at: Vector3) -> bool:
	var camera := get_viewport().get_camera_3d()
	return camera == null or not camera.is_position_in_frustum(at + Vector3.UP)


func drop_loot(creature: Creature) -> void:
	if creature.def.drops.is_empty() or not ResourceLoader.exists(PICKUP):
		return
	var pickup: GDScript = load(PICKUP)
	for food in creature.def.drops:
		if randf() < creature.def.drops[food]:
			var side := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * 0.6
			pickup.call(&"drop", get_parent(), food, ground.at(creature.global_position + side))


func stats() -> Dictionary:
	return {"active": _active.size(), "arrows": arrows.flying(), "camps": camps.camps.size(), "tick_ms": tick_usec / 1000.0}


func _physics_process(delta: float) -> void:
	if ground == null:
		return
	var start := Time.get_ticks_usec()
	var center := _focus.global_position if is_instance_valid(_focus) else Vector3.ZERO
	for creature: Creature in _active.duplicate(): # recycle() sửa danh sách giữa chừng
		var distance := creature.global_position.distance_to(center)
		if distance < TICK_RANGE or creature.is_ally():
			creature.tick(delta, distance)
		elif creature.killed or creature in night.risen:
			# Không ai tick nữa nên không tự tan được; để lại thì ăn hết chỗ của con khác.
			night.risen.erase(creature)
			recycle(creature)
	_keep_apart()
	arrows.tick(delta, _state, ground)
	_survey_wait -= delta
	if _survey_wait <= 0.0 and is_instance_valid(_focus):
		_survey_wait += SURVEY_STEP
		_survey(center)
	tick_usec = Time.get_ticks_usec() - start


## Lực tách trong motor đủ khi đi lại; cú lao và đẩy lùi thì cần tách cứng để thân không lồng vào nhau.
func _keep_apart() -> void:
	for i in _active.size():
		var a := _active[i]
		if a.killed:
			continue
		for j in i:
			var b := _active[j]
			var gap := a.global_position - b.global_position
			gap.y = 0.0
			var room := (a.def.body_radius + b.def.body_radius) * 0.95
			var distance := gap.length()
			if b.killed or distance >= room or distance < 0.001:
				continue
			var push := gap / distance * minf((room - distance) * 0.5, PART_STEP)
			a.move_and_collide(push)
			b.move_and_collide(-push)


## Dựng sẵn vài con, mỗi khung một con, để lần gặp đầu tiên không khựng.
func _process(_delta: float) -> void:
	if _to_warm.is_empty():
		return
	var id: StringName = _to_warm.pop_back()
	_pool.get_or_add(id, []).append(_build(id))


func _survey(center: Vector3) -> void:
	camps.update(center, today())
	night.update(_focus, _state, SURVEY_STEP)
	_mark_aimed()


## Con đang nằm gần tâm ngắm thì hiện thanh máu.
func _mark_aimed() -> void:
	if not _focus.has_method(&"aim"):
		return
	var aim: Dictionary = _focus.aim()
	var best: Creature
	var best_angle := 0.09
	for creature in _active:
		var to: Vector3 = creature.aim_point() - aim.origin
		if creature.is_ally() or creature.killed or to.length() > 24.0:
			continue
		var angle: float = to.angle_to(aim.direction)
		if angle < best_angle:
			best = creature
			best_angle = angle
	if best:
		best.view.bar.wake(SURVEY_STEP * 2.0)


func _spawn(id: StringName, at: Vector3, summoner: Node3D, lifetime: float, announced: bool) -> Creature:
	var free: Array = _pool.get_or_add(id, [])
	var creature: Creature = free.pop_back() if not free.is_empty() else _build(id)
	if creature == null:
		return null
	_active.append(creature)
	var facing := _focus.global_position - at if is_instance_valid(_focus) and announced else Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	creature.announced = announced
	creature.activate(self, at, atan2(-facing.x, -facing.z), summoner, lifetime)
	return creature


func _build(id: StringName) -> Creature:
	if not _defs.has(id):
		var path := DEFS % id
		if not ResourceLoader.exists(path):
			push_error("Creatures: không có sinh vật '%s'" % id)
			return null
		_defs[id] = load(path) as FoeDef
	var creature := Creature.new()
	add_child(creature)
	creature.build(_defs[id])
	creature.view.stop()
	creature.hide()
	return creature


## Tiếng giao chiến vang xa hơn tiếng chân.
func _on_combat_hit(at: Vector3, outcome: int, _amount: float, _target: Node3D) -> void:
	if outcome == HitInfo.Outcome.IGNORED:
		return
	for creature in _active:
		if not creature.killed and not creature.is_ally() and not creature.senses.has_target() \
				and creature.global_position.distance_to(at) < EAR_RANGE:
			creature.senses.hear(at)
