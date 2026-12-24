class_name Pickup
extends Node3D
## Đồ nằm trên đất. Món ăn: bấm E để bỏ vào túi. Vật liệu: lại gần là tự bay tới người.

const MODEL := "res://assets/models/food_%s.glb" ## món ăn
const ITEM_MODEL := "res://assets/models/item_%s.glb"
const COMMON: Array[StringName] = [&"wood", &"stone", &"resin", &"bone"]
const LOOSE := &"loose_item" ## những gì Main ghi vào file lưu
const VIEW := 60.0 ## m
const SPIN := 0.7
const BOB := 0.05
const HOVER := 0.12
const GROUND_PROBE := 4.0

const GRAVITY := 13.0
const ARM_TIME := 0.45 ## giây nằm yên cho mắt kịp thấy trước khi bay đi
const MAGNET := 3.6 ## m
const SCAN := 0.12
const PULL := 34.0 ## m/s²
const PULL_SPEED := 15.0
const GRAB := 0.55
const CHEST := 1.0
const GLOW := Color(0.62, 0.46, 0.28)
const GLINT := Vector2(0.35, 0.8) ## giây giữa hai đốm sáng bay lên, để thấy đồ nằm lẫn trong cỏ cao
const GLINT_VIEW := 28.0

signal taken

enum Phase { LYING, TOSSED, FLYING }

static var _mote := ParticleStyle.make(ParticleStyle.Tile.EMBER, Color(1.0, 0.82, 0.38), Vector2(0.10, 0.02), Vector2(0.8, 1.5), {"gravity": 0.9, "drag": 1.4, "wind": 0.3})
static var _sheen := ParticleStyle.make(ParticleStyle.Tile.GLOW, Color(1.0, 0.50, 0.12), Vector2(1.0, 1.7), Vector2(1.3, 1.6), {"gravity": 0.12, "drag": 1.0, "glow": 0.2})
static var _twinkle := ParticleStyle.make(ParticleStyle.Tile.STAR, Color(1.0, 0.78, 0.36), Vector2(0.34, 0.05), Vector2(0.45, 0.65), {"gravity": 0.1, "drag": 1.0, "glow": 1.3})
static var _parts: Dictionary[String, Array] = {} ## đường dẫn glb -> [{mesh, pose}]

var id: StringName
var count := 1
var food: FoodDef ## null nếu là vật liệu
var item: ItemDef ## null nếu là món ăn

var _model: Node3D
var _age := 0.0
var _phase := Phase.LYING
var _velocity := Vector3.ZERO
var _floor := 0.0
var _wait := ARM_TIME
var _taker: Node3D
var _glint := 0.0


## at có thể hơi cao hơn mặt đất (vd ngực con quái vừa gục): vật tự đặt mình xuống.
static func drop(parent: Node, what: StringName, at: Vector3, how_many := 1) -> Pickup:
	var pickup := Pickup.new()
	pickup.id = what
	pickup.count = how_many
	pickup.food = FoodCatalog.find(what)
	pickup.item = ItemCatalog.find(what)
	assert(pickup.food != null or pickup.item != null, "Không có món nào tên: %s" % what)
	pickup.position = parent.global_transform.affine_inverse() * at if parent is Node3D else at
	pickup.add_to_group(LOOSE)
	parent.add_child(pickup)
	return pickup


## Model hay rơi, để người gọi giữ và vẽ thử một lần trước khi chơi.
static func warm_models() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for what in COMMON:
		out.append(_build_model(ITEM_MODEL % what))
	return out


## Đường dẫn model của một món; món chưa có hình riêng thì mượn tạm hòn đá.
static func model_path(what: StringName) -> String:
	var path := (MODEL if FoodCatalog.ORDER.has(what) else ITEM_MODEL) % what
	return path if ResourceLoader.exists(path) else ITEM_MODEL % &"stone"


## Nối thẳng vào mesh đã nạp: dựng cả cảnh glb cho từng khúc gỗ tốn gấp mấy lần.
static func _build_model(path: String) -> Node3D:
	if not _parts.has(path):
		var scene := (load(path) as PackedScene).instantiate()
		_parts[path] = []
		for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			var pose := part.transform
			var above := part.get_parent()
			while above != scene and above is Node3D:
				pose = (above as Node3D).transform * pose
				above = above.get_parent()
			_parts[path].append({"mesh": _lit(part.mesh), "pose": pose if part != scene else Transform3D.IDENTITY})
		scene.free()
	var model := Node3D.new()
	for part: Dictionary in _parts[path]:
		var view := MeshInstance3D.new()
		view.mesh = part.mesh
		view.transform = part.pose
		view.visibility_range_end = VIEW
		model.add_child(view)
	return model


## Vật liệu tự sáng nhẹ theo màu của nó: rơi vào bóng cây vẫn nhận ra.
static func _lit(source: Mesh) -> Mesh:
	var mesh := source.duplicate() as Mesh
	for s in mesh.get_surface_count():
		var mat := mesh.surface_get_material(s) as BaseMaterial3D
		if mat == null or mat.emission_enabled:
			continue
		mat = mat.duplicate()
		mat.emission_enabled = true
		mat.emission = GLOW
		mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		mat.emission_texture = mat.albedo_texture
		mesh.surface_set_material(s, mat)
	return mesh


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF # tự di chuyển theo khung hình
	_model = _build_model(model_path(id))
	add_child(_model)
	_age = randf() * TAU # các món rơi cùng lúc không nhấp nhô đều tăm tắp
	if food:
		add_to_group(Interactor.GROUP)
	else:
		rotation.y = randf() * TAU
		_model.scale = Vector3.ONE * lerpf(1.15, 1.45, clampf((count - 1) / 4.0, 0.0, 1.0)) # đống nhiều trông to hơn
	_settle.call_deferred()


## Hất lên rồi rơi xuống đất. ground(x, z) -> độ cao: xa người chơi địa hình không có va chạm nên không dò tia được.
func toss(velocity: Vector3, ground: Callable) -> void:
	_phase = Phase.TOSSED
	_velocity = velocity
	var flight := (velocity.y + sqrt(velocity.y * velocity.y + 2.0 * GRAVITY * 0.6)) / GRAVITY
	var end := global_position + Vector3(velocity.x, 0.0, velocity.z) * flight
	_floor = ground.call(end.x, end.z)


func _process(delta: float) -> void:
	_age += delta
	if food and _phase == Phase.LYING:
		_model.position.y = HOVER + sin(_age * 2.0) * BOB
		_model.rotation.y = _age * SPIN
		return
	match _phase:
		Phase.TOSSED: _tumble(delta)
		Phase.LYING: _look_for_taker(delta)
		Phase.FLYING: _fly(delta)


func interact_prompt() -> String:
	return "Nhặt %s" % food.display_name


func interact(player: Node3D) -> void:
	_give(player)


func _give(player: Node3D) -> void:
	player.state.add_to_satchel(id, count)
	Events.item_gained.emit(id, count)
	taken.emit()
	queue_free()


func _tumble(delta: float) -> void:
	_velocity.y -= GRAVITY * delta
	global_position += _velocity * delta
	_model.rotation.x += delta * 7.0
	if global_position.y > _floor or _velocity.y > 0.0:
		return
	global_position.y = _floor
	_model.rotation.x = 0.0
	_phase = Phase.LYING
	var size := _model.scale
	_model.scale = size * Vector3(1.2, 0.65, 1.2)
	create_tween().tween_property(_model, "scale", size, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _look_for_taker(delta: float) -> void:
	_glint -= delta
	if _glint <= 0.0:
		_glint = randf_range(GLINT.x, GLINT.y)
		var eye := get_viewport().get_camera_3d()
		if eye and eye.global_position.distance_to(global_position) < GLINT_VIEW:
			Vfx.of(self).burst(_mote, 1, global_position + Vector3.UP * 0.55, Vector3.UP * 1.0, 0.25, 0.3)
			# Quầng ấm ngang ngọn cỏ trên đống, nhấp nhô liền nhau; thỉnh thoảng một tia lấp lánh trên mặt gỗ.
			Vfx.of(self).burst(_sheen, 1, global_position + Vector3.UP * 0.62)
			if randf() < 0.45:
				Vfx.of(self).burst(_twinkle, 1, global_position + Vector3.UP * 0.75, Vector3.ZERO, 0.0, 0.28)
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = SCAN
	for node: Node3D in get_tree().get_nodes_in_group(Combat.GROUP):
		if node.get(&"is_local") == true and node.is_alive() and node.global_position.distance_to(global_position) < MAGNET:
			_taker = node
			_phase = Phase.FLYING
			_velocity = Vector3.UP * 3.2 # nảy lên rồi mới bị hút: thấy được từng khúc
			return


func _fly(delta: float) -> void:
	if not is_instance_valid(_taker) or not _taker.is_alive():
		_phase = Phase.LYING
		_settle()
		return
	var to := _taker.global_position + Vector3.UP * CHEST - global_position
	if to.length() < GRAB + _velocity.length() * delta:
		_give(_taker)
		return
	_velocity = _velocity.move_toward(to.normalized() * PULL_SPEED, PULL * delta)
	global_position += _velocity * delta
	_model.scale = _model.scale.move_toward(Vector3.ONE * 0.45, delta * 1.6)
	_model.rotation += Vector3(5.0, 7.0, 0.0) * delta


func _settle() -> void:
	if _phase != Phase.LYING:
		return
	var query := PhysicsRayQueryParameters3D.create(
		global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * GROUND_PROBE, Combat.WORLD_MASK)
	var ground := get_world_3d().direct_space_state.intersect_ray(query)
	if ground:
		global_position = ground.position
