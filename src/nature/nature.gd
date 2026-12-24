class_name Nature
extends Node3D
## Dấu vết của người chơi và lửa lên thế giới: đào đắp, cỏ bị đè, gợn nước, đất cháy.
## Luật đào ở Digger, dữ liệu đào ở DugSoil, phần nhìn ở GroundMarks và hai GpuField.

const RIPPLE_SHADER := preload("res://src/nature/ripple.glsl")
const TRAMPLE_SHADER := preload("res://src/nature/trample.glsl")
const RIPPLE_CELL := 0.125 ## m mỗi ô: cửa sổ 32 m quanh người
const TRAMPLE_CELL := 0.0625 ## m mỗi ô: cửa sổ 16 m, đủ mịn cho một bàn chân
const TOUCH_RADIUS := 0.55 ## m quanh chân người
const TOUCH_REACH := 30.0
const HEAT_FADE := 0.42 ## mỗi giây
const SCORCH_LIMIT := 6000 ## ô 1 m; quá thì thôi lan, kẻo thế giới cháy hết
const SPREAD_STEP := 0.22
const HEAL_STEP := 0.8

var world: World
var state: WorldState
var digger: Digger
var marks: GroundMarks
var ripple: GpuField
var trample: GpuField
var building: Building

var _player: Player
var _heat: Dictionary[Vector2i, float] = {}
var _clock := 0.0
var _spread_wait := SPREAD_STEP
var _heal_wait := 0.0
var _rng := RandomNumberGenerator.new()

func setup(p_world: World, p_state: WorldState, p_building: Building) -> void:
	world = p_world
	state = p_state
	building = p_building
	_rng.randomize()
	marks = GroundMarks.new()
	ripple = GpuField.new(&"ripple", RIPPLE_CELL, RIPPLE_SHADER)
	trample = GpuField.new(&"trample", TRAMPLE_CELL, TRAMPLE_SHADER)
	digger = Digger.new(world, Vfx.of(self))
	digger.zones = func() -> Array: return building.rules.zones if building and building.rules else []
	digger.pieces = func(area: AABB) -> Array: return building.stability.near(area) if building and building.stability else []
	world.digger = digger
	world.ground_changed.connect(_on_ground_changed)
	Events.ground_scorched.connect(burn)
	Events.day_started.connect(func(_day: int) -> void: _heal_wait = 0.0)
	var today := _today()
	for v in state.scorched:
		var amount := ScorchMap.amount(state.scorched[v], today)
		if amount <= 0.0:
			continue
		marks.set_scorch(v, amount)
	_sweep_scorch(1.0)

func set_player(player: Player) -> void:
	_player = player
	if player:
		player.tool_worker = func(who: Player, weapon: WeaponDef) -> bool:
			if weapon == null or weapon.job != &"dig":
				return false
			return digger.strike(who, who.block_held())

func _exit_tree() -> void:
	if marks:
		marks.free_all()
	if ripple:
		ripple.free_all()
	if trample:
		trample.free_all()

func _physics_process(delta: float) -> void:
	if world == null or not is_instance_valid(_player):
		return
	_clock += delta
	var center := _player.global_position
	marks.update(center, _clock, delta)
	_sweep_scorch(delta)
	_fade_heat(delta)
	_touch(center)
	trample.step(center, 0.0, exp(-4.2 * delta))
	ripple.step(center, world.rain(), 1.0)
	_spread_wait -= delta
	if _spread_wait <= 0.0:
		_spread_wait = SPREAD_STEP
		_spread()

func _today() -> float:
	return state.day + state.time_of_day / WorldState.HOURS

## Đất vừa đào hay đắp: cập nhật từng ô 1 m trong khung vừa đổi.
func _on_ground_changed(area: Rect2) -> void:
	if world == null:
		return
	var left := floori(area.position.x)
	var right := ceili(area.end.x)
	var top := floori(area.position.y)
	var bottom := ceili(area.end.y)
	if (right - left + 1) * (bottom - top + 1) > 4096:
		return
	for z in range(top, bottom + 1):
		for x in range(left, right + 1):
			var v := Vector2i(x, z)
			var off := world.soil().offset(v)
			marks.set_dug(v, off, world.height_at(x, z))

## Đốt một vùng đất: ghi vào state để lưu, vẽ đen và hồng lửa trên nature_map.
func burn(at: Vector3, radius: float) -> void:
	if world == null:
		return
	var today := _today()
	var r := maxf(radius, 0.5)
	var left := floori(at.x - r)
	var right := ceili(at.x + r)
	var top := floori(at.z - r)
	var bottom := ceili(at.z + r)
	var r2 := r * r
	for z in range(top, bottom + 1):
		for x in range(left, right + 1):
			var dx := x - at.x
			var dz := z - at.z
			if dx * dx + dz * dz > r2:
				continue
			if world.height_at(x, z) < -1.0:
				continue
			_burn_cell(Vector2i(x, z), today, 1.0)

func _burn_cell(v: Vector2i, today: float, heat: float) -> void:
	if not state.scorched.has(v) and state.scorched.size() >= SCORCH_LIMIT:
		return
	state.scorched[v] = today
	marks.set_scorch(v, 1.0)
	_heat[v] = maxf(_heat.get(v, 0.0), heat)
	marks.set_heat(v, _heat[v])

## Lửa lan sang ô khô kế bên. Thảo nguyên và đất than hồng cháy nhanh, đầm lầy gần như không.
func _spread() -> void:
	if _heat.is_empty():
		return
	var today := _today()
	var spreaders: Array[Vector2i] = []
	for v in _heat:
		if _heat[v] > 0.30:
			spreaders.append(v)
			if spreaders.size() >= 18:
				break
	for v in spreaders:
		var dir := Vector2i(_rng.randi_range(-1, 1), _rng.randi_range(-1, 1))
		if dir == Vector2i.ZERO:
			continue
		var next := v + dir
		if _heat.has(next):
			continue
		if state.scorched.has(next) and today - float(state.scorched[next]) < 0.25:
			continue
		var dry := world.generator.dryness(next.x, next.y)
		if _rng.randf() > dry * 0.55:
			continue
		if world.height_at(next.x, next.y) < 0.6:
			continue
		_burn_cell(next, today, 0.85)

func _fade_heat(delta: float) -> void:
	for v in _heat.keys():
		var left: float = _heat[v] - HEAT_FADE * delta
		if left <= 0.03:
			_heat.erase(v)
			marks.set_heat(v, 0.0)
		else:
			_heat[v] = left
			marks.set_heat(v, left)

func _sweep_scorch(delta: float) -> void:
	_heal_wait -= delta
	if _heal_wait > 0.0:
		return
	_heal_wait = HEAL_STEP
	var today := _today()
	var changed := false
	for v in state.scorched.keys():
		var amount := ScorchMap.amount(state.scorched[v], today)
		marks.set_scorch(v, amount)
		if amount <= 0.0:
			state.scorched.erase(v)
			changed = true
	if changed and state.scorched.is_empty():
		_heal_wait = HEAL_STEP

## Chân người, thú và quái để lại vết đè trên cỏ và gợn trên nước.
func _touch(center: Vector3) -> void:
	var reach := minf(trample.reach(), RIPPLE_CELL * GpuField.SIDE * 0.5)
	var wet_reach := ripple.reach()
	for node: Node3D in get_tree().get_nodes_in_group(Combat.GROUP):
		if not is_instance_valid(node) or not node.is_alive():
			continue
		var at := node.global_position
		var gap := at.distance_to(center)
		if gap > maxf(reach, wet_reach):
			continue
		var speed := 0.0
		var body := node as CharacterBody3D
		if body:
			speed = Vector2(body.velocity.x, body.velocity.z).length()
		var strength := 0.30 + clampf(speed * 0.07, 0.0, 0.65)
		var radius := TOUCH_RADIUS
		if node.has_method(&"aim_point"):
			radius = maxf(radius, 0.35)
		if gap <= reach:
			trample.touch(at, radius, strength)
		if gap <= wet_reach and _wading(at):
			ripple.touch(at, radius * 0.9, strength * 0.75)

func _wading(at: Vector3) -> bool:
	var surface := world.water_height_at(at.x, at.z)
	var bed := world.height_at(at.x, at.z)
	return surface > bed + 0.12 and at.y < surface + 0.5
