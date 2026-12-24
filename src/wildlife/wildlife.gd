class_name Wildlife
extends Node3D
## Quản lý thú rừng: chỗ ở theo seed, nạp dần quanh người chơi, pool, trần số lượng. Mọi con được tick từ đây.

const DEFS := "res://data/animals/%s.tres"
const PACKS: Array[String] = ["deer_herd", "fox", "wolf_pack", "aurochs", "boar_sounder", "otter", "bear", "moose",
	"wild_horse", "desert_herd", "sand_fox", "hare", "squirrel", "goat", "reindeer"]
const PACK_PATH := "res://data/animals/packs/%s.tres"
const ACTIVE_LIMIT := 14
const WAKE := 110.0
const UNSEEN := 98.0 ## xa hơn tầm vẽ của AnimalView nên không con nào hiện ra trước mắt
const SLEEP := 128.0
const SWAP_GAIN := 10.0
const FRESH_GAP := 26.0 ## lúc vừa vào game hoặc vừa hồi sinh: được đặt sẵn, nhưng không sát người
const TICK_RANGE := 102.0
const SURVEY_STEP := 0.5
const PACK_STEP := 0.25
const JUMP := 25.0 ## người chơi dời xa hơn mức này trong một tick là vừa dịch chuyển
const NEIGHBOUR_RANGE := 3.2
const WARM: Dictionary[StringName, int] = {&"deer": 6, &"stag": 2, &"wolf": 3, &"fox": 2, &"bull": 3,
	&"boar": 2, &"boarlet": 2, &"bear": 1, &"moose": 1, &"horse": 2, &"camel": 2, &"gazelle": 3,
	&"sand_fox": 2, &"hare": 2, &"squirrel": 2, &"goat": 2, &"reindeer": 2, &"otter": 2}

var ground: GroundMap
var sites: Array[WildSite] = []
var hunt := PackHunt.new(self)
var ambient: AmbientLife
var tick_usec := 0 ## thời gian CPU của tick gần nhất

var _state: WorldState
var _focus: Node3D
var _active: Array[Animal] = []
var _packs: Array[AnimalPack] = []
var _pool: Dictionary[StringName, Array] = {}
var _defs: Dictionary[StringName, AnimalDef] = {}
var _to_warm: Array[StringName] = []
var _fighters: Array[Node3D] = [] ## người, quái, linh hồn đồng minh: mọi thứ không phải thú
var _survey_wait := 0.0
var _pack_wait := 0.0
var _last_center := Vector3.INF
var _glows: Dictionary[StringName, Array] = {} ## id -> vật liệu có phát sáng


## world cần height_at; có thêm generator và spawn_point thì rải bầy theo seed.
## keep_out: (x, z, bán kính) nơi thú không ở.
func setup(world: Node, state: WorldState, keep_out: Array[Vector3] = []) -> void:
	_state = state
	ground = GroundMap.new(world)
	if world.has_method(&"spawn_point"):
		var packs: Array[PackDef] = []
		for id in PACKS:
			packs.append(load(PACK_PATH % id) as PackDef)
		sites = WildlifePlanner.plan(state.world_seed, world.spawn_point(), ground, world.get(&"generator"), packs, keep_out)
	ambient = AmbientLife.new()
	add_child(ambient)
	ambient.setup(world, state, ground)
	for id in WARM:
		for i in WARM[id]:
			_to_warm.append(id)


func set_focus(target: Node3D) -> void:
	_focus = target
	ambient.focus = target


## Gọi một bầy ra ngay tại chỗ (dàn cảnh, kiểm thử). ids[0] dẫn đàn.
func spawn_pack(ids: Array[StringName], at: Vector3, night_hunter := false) -> AnimalPack:
	var pack := AnimalPack.new()
	pack.ground = ground
	pack.home = ground.at(at)
	pack.spot = pack.home
	pack.night_hunter = night_hunter
	for i in ids.size():
		_place(ids[i], pack, i, i)
	pack.started = pack.members.size()
	_packs.append(pack)
	return pack


func recycle(animal: Animal) -> void:
	if not animal.is_active():
		return
	_active.erase(animal)
	animal.deactivate()
	_pool.get_or_add(animal.def.id, []).append(animal)


func set_quarry(pack: AnimalPack, prey: Node3D, provoked := false) -> void:
	hunt.set_quarry(pack, prey, provoked)


func active() -> Array[Animal]:
	return _active


func packs() -> Array[AnimalPack]:
	return _packs


func fighters() -> Array[Node3D]:
	return _fighters


func night() -> float:
	return _state.night_amount()


func today() -> float:
	return _state.day + _state.time_of_day / WorldState.HOURS


## Kẻ đáng sợ gần nhất: với con mồi là người, quái và sói; với sói là người và quái. null nếu quanh đây yên ổn.
func nearest_threat(who: Animal) -> Node3D:
	var best: Node3D
	var best_gap := who.def.alert_run * 1.3
	best_gap *= best_gap
	var at := who.global_position
	for node in _fighters:
		if is_instance_valid(node) and node.is_alive():
			var gap := node.global_position.distance_squared_to(at)
			if gap < best_gap:
				best = node
				best_gap = gap
	if who.faction == Wild.PREY:
		for other in _active:
			if other.faction == Wild.WOLVES and not other.killed:
				var gap := other.global_position.distance_squared_to(at)
				if gap < best_gap:
					best = other
					best_gap = gap
	return best


func neighbours(who: Animal) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var at := who.global_position
	for other in _active:
		if other != who and not other.killed and other.global_position.distance_squared_to(at) < NEIGHBOUR_RANGE * NEIGHBOUR_RANGE:
			out.append(other.global_position)
	for node in _fighters:
		if is_instance_valid(node) and node.global_position.distance_squared_to(at) < NEIGHBOUR_RANGE * NEIGHBOUR_RANGE:
			out.append(node.global_position)
	return out


func stats() -> Dictionary:
	return {"active": _active.size(), "packs": _packs.size(), "sites": sites.size(), "tick_ms": tick_usec / 1000.0}


func _physics_process(delta: float) -> void:
	if ground == null or not is_instance_valid(_focus):
		return
	var start := Time.get_ticks_usec()
	var center := _focus.global_position
	var fresh := _last_center == Vector3.INF or center.distance_to(_last_center) > JUMP
	_last_center = center
	_survey_wait -= delta
	if _survey_wait <= 0.0 or fresh:
		_survey_wait = SURVEY_STEP
		_survey(center, fresh)
	_pack_wait -= delta
	if _pack_wait <= 0.0:
		_pack_wait += PACK_STEP
		_list_fighters()
		var dark := night()
		for pack in _packs:
			pack.update(PACK_STEP)
			if not pack.members.is_empty() and pack.leader().def.temper == "wolf":
				hunt.update(pack, dark, PACK_STEP)
	for animal: Animal in _active.duplicate(): # recycle() sửa danh sách giữa chừng
		var distance := animal.global_position.distance_to(center)
		if distance < TICK_RANGE:
			animal.tick(delta, distance)
		elif animal.killed:
			recycle(animal) # không ai nhìn thấy xác nữa
	tick_usec = Time.get_ticks_usec() - start


## Dựng sẵn sau màn hình chờ, mỗi khung một con, để lần gặp đầu tiên không khựng.
func _process(_delta: float) -> void:
	if not _to_warm.is_empty():
		var id: StringName = _to_warm.pop_back()
		_pool.get_or_add(id, []).append(_build(id))


func _survey(center: Vector3, fresh: bool) -> void:
	_shine()
	var near: Array[WildSite] = []
	for site in sites:
		var distance := WildlifePlanner._flat(site.home, center)
		if site.pack:
			if _nearest_member(site.pack, center) > SLEEP:
				_put_away(site)
		elif distance < WAKE and distance > (FRESH_GAP if fresh else UNSEEN):
			near.append(site)
	near.sort_custom(func(a: WildSite, b: WildSite) -> bool:
		return WildlifePlanner._flat(a.home, center) < WildlifePlanner._flat(b.home, center))
	for site in near:
		if not _has_room(site):
			_make_room(center, WildlifePlanner._flat(site.home, center) + SWAP_GAIN)
		_wake(site)
		if not fresh:
			break # mỗi lần khảo sát một bầy là đủ
	_packs = _packs.filter(func(pack: AnimalPack) -> bool:
		if not pack.members.is_empty():
			return true
		hunt.forget(pack)
		return false)


func _has_room(site: WildSite) -> bool:
	return _active.size() + site.present(today()).size() <= ACTIVE_LIMIT


## Hết chỗ thì cất bầy xa nhất đang ở ngoài tầm nhìn, kẻo nó giữ chỗ của bầy sắp gặp.
## beyond: phải xa hơn hẳn bầy sắp gặp, nếu không hai bầy cùng cỡ xa sẽ giành chỗ nhau mãi.
func _make_room(center: Vector3, beyond: float) -> void:
	var far: WildSite
	var far_gap := maxf(UNSEEN, beyond)
	for site in sites:
		if site.pack:
			var gap := _nearest_member(site.pack, center)
			if gap > far_gap:
				far = site
				far_gap = gap
	if far:
		_put_away(far)


func _wake(site: WildSite) -> void:
	var here := site.present(today())
	if here.is_empty() or not _has_room(site):
		return
	var pack := AnimalPack.new()
	pack.ground = ground
	pack.home = site.home
	pack.spot = site.home
	pack.reach = site.def.home_range
	pack.night_hunter = site.def.night_hunter
	# Con dẫn đàn đứng đầu danh sách.
	here.sort_custom(func(a: int, _b: int) -> bool: return site.members[a] == site.def.leader)
	for i in here.size():
		site.back_at[here[i]] = -1.0
		var animal := _place(site.members[here[i]], pack, i, here[i])
		animal.died.connect(func(who: Animal) -> void: site.back_at[who.slot] = today() + site.def.return_days)
	pack.started = pack.members.size()
	site.pack = pack
	_packs.append(pack)


func _nearest_member(pack: AnimalPack, center: Vector3) -> float:
	var gap := INF
	for animal in pack.members:
		gap = minf(gap, animal.global_position.distance_to(center))
	return gap


func _put_away(site: WildSite) -> void:
	for animal: Animal in site.pack.members.duplicate():
		recycle(animal)
	site.pack = null


func _place(id: StringName, pack: AnimalPack, order: int, slot: int) -> Animal:
	var free: Array = _pool.get_or_add(id, [])
	var animal: Animal = free.pop_back() if not free.is_empty() else _build(id)
	var at := pack.home
	for i in 6:
		var out := Vector3.FORWARD.rotated(Vector3.UP, order * 2.4 + i * 0.9) * (1.5 + 1.7 * sqrt(order) + i * 0.5)
		at = pack.home + out
		if ground.is_standable(at, 0.8, 1.0) and _is_free(ground.at(at), animal.def.body_radius):
			break
	_active.append(animal)
	pack.members.append(animal)
	animal.slot = slot
	animal.activate(self, pack, at, randf() * TAU)
	animal.died.connect(_drop_loot)
	return animal


func _is_free(at: Vector3, radius: float) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := SphereShape3D.new()
	shape.radius = radius
	query.shape = shape
	query.transform.origin = at + Vector3.UP * (radius + 0.6)
	query.collision_mask = Combat.WORLD_MASK
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _drop_loot(animal: Animal) -> void:
	for food in animal.def.drops:
		var amount: float = animal.def.drops[food]
		for i in int(amount) + int(randf() < fmod(amount, 1.0)):
			var side := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * (0.7 + animal.def.body_radius)
			Pickup.drop(get_parent(), food, ground.at(animal.global_position + side))


func _list_fighters() -> void:
	_fighters.clear()
	for node: Node3D in get_tree().get_nodes_in_group(Combat.GROUP):
		if not Wild.is_animal(node) and node.is_alive():
			_fighters.append(node)


## Gạc hươu và mắt sói sáng dần khi đêm xuống.
func _shine() -> void:
	var dark := night()
	for id in _glows:
		var def := _defs[id]
		for material: BaseMaterial3D in _glows[id]:
			material.emission_energy_multiplier = lerpf(def.day_glow, def.night_glow, dark)


func _build(id: StringName) -> Animal:
	if not _defs.has(id):
		_defs[id] = load(DEFS % id) as AnimalDef
	var animal := Animal.new()
	add_child(animal)
	animal.build(_defs[id])
	animal.view.stop()
	animal.hide()
	if not _glows.has(id):
		_glows[id] = animal.view.glowing_materials()
	return animal
