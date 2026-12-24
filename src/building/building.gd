class_name Building
extends Node3D
## Xây dựng: chế độ xây, đặt, gỡ, sập đổ, nạp lại từ state.structures.
## Luật ở BuildRules, chỗ đặt ở BuildAim, độ vững ở Stability, phần nhìn ở PieceBatches và PieceMotion.

signal mode_changed(on: bool)
signal selection_changed

const HOME_HEARTH := 8.0 ## m từ bếp mà vẫn coi là trong nhà
const ROOF_HEIGHT := 14.0
const HEAD := 1.2
const HARD_HIT := 12.0 ## máu mất một đòn từ mức này thì rời tay khỏi việc xây
const PLACE_GAP := 0.16 ## giây giữa hai lần đặt
const RECHECK_TICKS := 12
const LIFT_STEP := 0.25
const LIFT_MAX := 1.5
const CLEAR_RADIUS := 1.45 ## m, cây cỏ dọn dưới mỗi mảnh chạm đất
const COVER_PROBE := 0.8 ## m, xa hơn diềm mái để biết mặt nào của vách ở ngoài trời
const GARDEN := 4.5 ## m quanh mỗi mảnh: cây đã chặt không mọc lại
const COLLAPSE_WAVE := 0.05 ## giây đổ trễ thêm cho mỗi mét

var active := false ## đang ở chế độ xây
var category := 0
var plan: BuildPlan ## bóng mờ hiện tại; null nếu không ngắm vào đâu
var aim: BuildAim
var library: PieceLibrary
var stability: Stability
var rules: BuildRules

var _state: WorldState
var _world: Node
var _player: Player
var _chosen: Array[int] = [] ## mảnh đang chọn trong từng nhóm
var _batches: PieceBatches
var _motion: PieceMotion
var _torches: TorchFires
var _windows: WindowGlow
var _ghost := BuildGhost.new()
var _place_wait := 0.0
var _marked: Piece ## mảnh đang sáng lên vì có thể gỡ
var _had_mouse := false
var _sight: Array = [] ## những gì quyết định bóng mờ ở lần tính trước
var _stale := 0


func setup(world: Node, state: WorldState) -> void:
	_world = world
	_state = state
	var vfx := Vfx.of(self)
	library = PieceLibrary.new()
	stability = Stability.new(world.height_at)
	rules = BuildRules.new(world, stability, library, func() -> PhysicsDirectSpaceState3D: return get_world_3d().direct_space_state)
	aim = BuildAim.new(world, stability, rules)
	_batches = PieceBatches.new(library)
	_motion = PieceMotion.new(_batches, vfx, world.height_at)
	_torches = TorchFires.new(vfx, state)
	_windows = WindowGlow.new(world.height_at)
	for part: Node in [_batches, _motion, _torches, _windows, _ghost]:
		add_child(part)
	_chosen.resize(PieceCatalog.CATEGORIES.size())
	_chosen.fill(0)
	_forbid_landmarks()
	_restore()
	if world.has_method(&"guard_regrowth"):
		world.guard_regrowth(is_settled)
	_warm(vfx)
	set_physics_process(false)


## Các mảnh trỏ vòng vào nhau nên phải gỡ mối nối, nếu không bộ nhớ không được trả lại.
func _exit_tree() -> void:
	for piece in stability.pieces if stability else []:
		piece.links = []
		piece.batch = null


func set_player(player: Player) -> void:
	_player = player
	if player.is_local:
		player.local_input.build_pressed.connect(_on_build_pressed)
	Events.combat_hit.connect(_on_combat_hit)
	Events.player_died.connect(func(who: Node3D) -> void:
		if who == _player:
			set_active(false))


## Chỗ thức dậy ở giường đã dựng, Vector3.INF nếu chưa có.
func respawn_point() -> Vector3:
	for piece in stability.pieces if stability else []:
		if piece.prop is PieceBed and piece.prop.is_claimed():
			return piece.prop.standing_spot()
	return Vector3.INF


## Bếp đầu tiên đã dựng, Vector3.INF nếu chưa có: chỗ gọi là nhà khi chưa có giường.
func hearth_point() -> Vector3:
	for piece in stability.pieces if stability else []:
		if piece.prop is Hearth:
			return piece.at.origin
	return Vector3.INF


## Có nhà của người chơi che quanh điểm này không: mái, và bếp cháy trong tầm.
func is_home(at: Vector3) -> bool:
	return _has_fire(at) and is_roofed(at)


## Mái do người chơi dựng che trên đầu điểm này.
func is_roofed(at: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var from := at + Vector3.UP * HEAD
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * ROOF_HEIGHT, Combat.WORLD_MASK))
	return not hit.is_empty() and PieceBody.piece_of(hit.collider) != null


## Có mảnh nào đứng quanh, hay che trên điểm này không.
func is_settled(at: Vector2) -> bool:
	return not stability.near(AABB(Vector3(at.x - GARDEN, -500.0, at.y - GARDEN), Vector3(GARDEN * 2.0, 1000.0, GARDEN * 2.0))).is_empty()


# --- Chế độ xây ---

func set_active(on: bool) -> void:
	if on == active or (on and not _can_start()):
		return
	active = on
	set_physics_process(on)
	library.material.set_shader_parameter("show_support", 1.0 if on else 0.0)
	_player.local_input.building = on
	_had_mouse = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if on:
		aim.yaw = _player.camera_rig.yaw
		aim.lift = 0.0
		_place_wait = PLACE_GAP
	else:
		plan = null
		_ghost.show_plan(null, null)
		_mark(null)
	mode_changed.emit(on)


func selected() -> PieceDef:
	return PieceCatalog.find(PieceCatalog.in_category(category)[_chosen[category]])


func select(id: StringName) -> void:
	category = PieceCatalog.find(id).category
	_chosen[category] = PieceCatalog.in_category(category).find(id)
	aim.lift = 0.0
	selection_changed.emit()


## Bấm lại nhóm đang mở thì sang mảnh kế tiếp trong nhóm.
func pick_category(index: int) -> void:
	if index == category:
		step_piece(1)
		return
	select(PieceCatalog.in_category(index)[_chosen[index]])


func step_piece(step: int) -> void:
	var ids := PieceCatalog.in_category(category)
	select(ids[posmod(_chosen[category] + step, ids.size())])


## Tên mảnh đang ngắm có thể gỡ, "" nếu không có.
func removable_name() -> String:
	return _marked.def.display_name if _marked else ""


func _can_start() -> bool:
	return _player != null and _player.is_local and _player.is_alive() and _player.mode != Player.Mode.SWIM and not _player.is_staggered()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"build") and _player:
		set_active(not active)


func _physics_process(delta: float) -> void:
	_place_wait -= delta
	var lost_mouse := _had_mouse and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED # vừa mở túi hay bảng nào đó
	_had_mouse = _had_mouse or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if lost_mouse or not _can_start():
		set_active(false)
		return
	var view := _player.camera_rig.camera.global_transform
	var def := selected()
	# Camera đứng yên thì chỗ đặt không đổi; vẫn hỏi lại thưa thớt vì có kẻ có thể bước vào.
	var sight := [def, view.origin.snappedf(0.02), view.basis.z.snappedf(0.004), aim.yaw, aim.lift, aim.snapping, _state.structures.size()]
	_stale -= 1
	if plan and sight == _sight and _stale > 0:
		return
	_sight = sight
	_stale = RECHECK_TICKS
	plan = aim.plan(def, view.origin, -view.basis.z, _player)
	if plan and plan.is_ok():
		plan.refusal = _too_poor(def, _player.state)
	_ghost.show_plan(plan, library.mesh(def))
	_mark(aim.target)


func _on_build_pressed(action: StringName) -> void:
	if not active:
		return
	var piece_key := InputBindings.CAST_ACTIONS.find(action)
	match action:
		&"attack": place_planned()
		&"block": _dismantle_aimed()
		&"interact": _player.interactor.use(_player)
		&"zoom_in": _rotate(1.0)
		&"zoom_out": _rotate(-1.0)
		&"cast_1", &"cast_2", &"cast_3", &"cast_4": pick_category(piece_key)
		&"eat_1": pick_category(4)
		&"cast_5": step_piece(-1)
		&"cast_6": step_piece(1)
		&"eat_2": aim.snapping = not aim.snapping
		&"eat_3": aim.lift = maxf(aim.lift - LIFT_STEP, 0.0)
		&"eat_4": aim.lift = minf(aim.lift + LIFT_STEP, LIFT_MAX)
	selection_changed.emit()


## Đang bám vào mảnh khác thì xoay từng góc vuông, đặt tự do thì từng 15 độ.
func _rotate(way: float) -> void:
	aim.yaw = wrapf(aim.yaw + way * (PI * 0.5 if plan and plan.snapped else deg_to_rad(15.0)), -PI, PI)


func _on_combat_hit(_at: Vector3, outcome: int, amount: float, target: Node3D) -> void:
	if active and target == _player and outcome == HitInfo.Outcome.HURT and amount >= HARD_HIT:
		set_active(false)
		Events.notice.emit("Bị đánh trúng! Buông búa, cầm lấy rìu")


func _mark(piece: Piece) -> void:
	if piece == _marked:
		return
	for each: Piece in [_marked, piece]:
		if each and each.batch:
			each.glow = 0.16 if each == piece else 0.0
			_batches.refresh(each)
	_marked = piece


# --- Đặt ---

## Đặt đúng chỗ bóng mờ đang đứng.
func place_planned() -> bool:
	if _place_wait > 0.0 or plan == null:
		return false
	_place_wait = PLACE_GAP
	# Bóng mờ tính từ tick trước: hỏi lại luật ngay lúc đặt.
	var refusal := _build(BuildPlan.make(plan.def, plan.origin, plan.yaw, plan.snapped), _player.state)
	if refusal != "":
		_player.shake(0.08)
		return false
	_player.shake(0.22)
	plan = null
	return true


## Đặt một mảnh ở chỗ cho trước, qua đủ mọi luật. Trả về lý do từ chối, "" là đã dựng xong.
func try_build(id: StringName, origin: Vector3, yaw: float, payer: PlayerState) -> String:
	var def := PieceCatalog.find(id)
	return "Không có mảnh này" if def == null else _build(BuildPlan.make(def, origin, yaw), payer)


func _build(wanted: BuildPlan, payer: PlayerState) -> String:
	rules.judge(wanted)
	if not wanted.is_ok():
		return wanted.refusal
	if not payer.try_pay(wanted.def.cost):
		return _too_poor(wanted.def, payer)
	var data := Piece.to_data(wanted.def, wanted.origin, wanted.yaw)
	_state.structures.append(data)
	var piece := Piece.from_data(data)
	_add(piece)
	stability.solve_added(piece)
	_update_cover(piece)
	for other in stability.pieces:
		_batches.refresh(other)
	_clear_plants(piece)
	if not piece.prop is PieceDoor: # cánh cửa tự lo dáng của nó
		_motion.raise(piece)
	Events.structure_placed.emit(piece.def.id, piece.at.origin)
	return ""


static func _too_poor(def: PieceDef, payer: PlayerState) -> String:
	var missing: Array[String] = []
	for id in def.cost:
		var short := def.cost[id] - payer.count_of(id)
		if short > 0:
			missing.append("%d %s" % [short, ItemCatalog.name_of(id).to_lower()])
	return "" if missing.is_empty() else "Còn thiếu " + ", ".join(missing)


# --- Gỡ và sập ---

func _dismantle_aimed() -> void:
	if aim.target:
		dismantle(aim.target, _player.state)
		_player.shake(0.12)


## Gỡ một mảnh, hoàn đủ vật liệu; những gì mất chỗ dựa thì đổ theo và cũng được hoàn.
func dismantle(piece: Piece, owner_state: PlayerState) -> void:
	if not stability.pieces.has(piece): # bấm hai lần liền: mảnh đã gỡ rồi, không hoàn thêm
		return
	var refund: Dictionary[StringName, int] = {}
	_motion.dismantle(piece)
	_take_out(piece, refund)
	_batches.remove(piece)
	stability.solve()
	var lost := stability.fallen()
	for falling in lost:
		_take_out(falling, refund)
		_motion.collapse(falling, falling.at.origin.distance_to(piece.at.origin) * COLLAPSE_WAVE)
	lost.append(piece)
	_uncover(lost)
	lost.pop_back()
	for other in stability.pieces:
		_batches.refresh(other)
	for id in refund:
		owner_state.add_to_satchel(id, refund[id])
		Events.item_gained.emit(id, refund[id])
	if not lost.is_empty():
		if _player:
			_player.shake(minf(0.25 + lost.size() * 0.04, 0.8))
		Events.notice.emit("Mất chỗ dựa, %d mảnh đổ sập" % lost.size())


func _take_out(piece: Piece, refund: Dictionary[StringName, int]) -> void:
	for id in piece.def.cost:
		refund[id] = refund.get(id, 0) + piece.def.cost[id]
	stability.remove(piece)
	_state.structures.erase(piece.data)
	if piece.def.id == &"torch":
		_torches.remove(piece)
	_windows.remove(piece)
	for node: Node in [piece.body, piece.prop]:
		if node:
			node.queue_free()
	if piece.body:
		piece.body.collision_layer = 0 # còn sống tới cuối khung hình: tia ngắm không được chạm nữa
	piece.body = null
	piece.prop = null
	if aim.target == piece:
		aim.target = null
	_stale = 0
	if _marked == piece:
		_marked = null
	piece.glow = 0.0
	Events.structure_removed.emit(piece.def.id, piece.at.origin)


# --- Dựng node ---

func _restore() -> void:
	var broken: Array[Dictionary] = []
	for entry in _state.structures:
		var piece := Piece.from_data(entry)
		if piece == null:
			broken.append(entry)
			continue
		_add(piece)
		_clear_plants(piece)
	for entry in broken:
		_state.structures.erase(entry)
	stability.solve()
	for piece in stability.pieces:
		_update_own_cover(piece)
		_batches.refresh(piece)


func _add(piece: Piece) -> void:
	stability.add(piece)
	if piece.def.model != &"":
		_batches.add(piece)
		piece.body = PieceBody.new(piece, library)
		add_child(piece.body)
	piece.prop = _make_prop(piece)
	if piece.prop:
		piece.prop.set_meta(&"piece", piece)
		add_child(piece.prop)
	if piece.def.id == &"torch":
		_torches.add(piece)
	_windows.add(piece)


func _make_prop(piece: Piece) -> Node3D:
	match piece.def.id:
		&"door":
			return PieceDoor.new(piece, _motion, _batches)
		&"hearth":
			var hearth := Hearth.new(_world, bool(piece.data.get("lit", true)))
			hearth.transform = piece.at
			hearth.changed.connect(func(lit: bool) -> void: piece.data["lit"] = lit)
			return hearth
		&"bed":
			var bed := PieceBed.new(piece)
			bed.transform = piece.at
			bed.claimed.connect(_on_bed_claimed)
			return bed
		&"workbench", &"forge", &"tannery", &"cauldron":
			var station := CraftStation.new(piece.def.id)
			station.transform = piece.at
			return station
	if piece.def.comfort_points <= 0:
		return null
	var comfort := ComfortProp.new(piece.def.comfort_kind, piece.def.comfort_points)
	comfort.transform = piece.at
	return comfort


func _on_bed_claimed(bed: Piece) -> void:
	for entry in _state.structures:
		entry.erase("home")
	bed.data["home"] = true


# --- Mái che: chỉ để đồ trong nhà không ướt và không bám tuyết ---

func _update_cover(added: Piece) -> void:
	_update_own_cover(added)
	for piece in _under(added):
		_update_own_cover(piece)


## Mái hay sàn vừa mất: chỉ những gì từng nằm dưới chúng mới phải xét lại.
func _uncover(gone: Array[Piece]) -> void:
	var seen: Dictionary[Piece, bool] = {}
	for piece in gone:
		for below in _under(piece):
			if not seen.has(below):
				seen[below] = true
				_update_own_cover(below)


func _under(cover: Piece) -> Array[Piece]:
	if not cover.def.is_roof and cover.def.category != 0:
		return []
	var below := cover.box.bounds
	below.position.y -= ROOF_HEIGHT
	below.size.y += ROOF_HEIGHT
	return stability.near(below.grow(COVER_PROBE))


func _update_own_cover(piece: Piece) -> void:
	var side := piece.at.basis.z * (COVER_PROBE if piece.def.place in [PieceDef.Place.FRAME, PieceDef.Place.HOST] else 0.0)
	piece.open_front = piece.def.is_roof or not _is_covered(piece, piece.box.center - side)
	piece.open_back = piece.def.is_roof or not _is_covered(piece, piece.box.center + side)


func _is_covered(piece: Piece, spot: Vector3) -> bool:
	var above := AABB(spot + Vector3(-0.05, 0.4, -0.05), Vector3(0.1, ROOF_HEIGHT, 0.1))
	return stability.near(above).any(func(other: Piece) -> bool:
		return other != piece and (other.def.is_roof or other.def.id == &"floor") and other.box.center.y > spot.y + 0.5)


func _clear_plants(piece: Piece) -> void:
	if piece.grounded and _world.has_method(&"clear_plants"):
		_world.clear_plants(piece.at.origin, CLEAR_RADIUS)


func _forbid_landmarks() -> void:
	if "generator" in _world:
		var ruin: Vector2 = _world.generator.ruin_center
		rules.forbid(Vector3(ruin.x, 0, ruin.y), BuildRules.RUIN_RADIUS, "Không ai dựng nhà giữa đền cổ")
	var main := get_parent()
	if main and main.get(&"arena") is Node3D:
		rules.forbid(main.arena.position, BossArena.RADIUS + BuildRules.ARENA_MARGIN, "Đất đấu của Jötunn không giữ nổi cột nhà")
	if main and main.get(&"camp") is Node3D:
		rules.forbid(main.camp.position, BuildRules.CAMP_RADIUS, "Lều trại khởi đầu đã chiếm chỗ này")


func _has_fire(at: Vector3) -> bool:
	return stability.pieces.any(func(piece: Piece) -> bool:
		return piece.prop is Hearth and piece.prop.is_lit() and piece.at.origin.distance_to(at) <= HOME_HEARTH)


## Vẽ thử một mảnh thật và bóng mờ lúc màn hình chờ còn che, để lần xây đầu không khựng.
func _warm(vfx: Vfx) -> void:
	_windows.warm(vfx)
	_ghost.mesh = library.mesh(PieceCatalog.find(&"wall"))
	vfx.warm(_ghost)
	var sample := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = library.mesh(PieceCatalog.find(&"wall"))
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D())
	sample.multimesh = mm
	add_child(sample)
	vfx.warm(sample)
