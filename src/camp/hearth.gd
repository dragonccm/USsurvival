class_name Hearth
extends Node3D
## Bếp lửa: giữ trạng thái cháy/tắt. Mưa không mái thì tắt, bấm E nhóm lại. Phần nhìn ở HearthFire.

signal changed(lit: bool)

const CHECK_INTERVAL := 0.5
const RAIN_THRESHOLD := 0.15
const SOAK_LIMIT := 4.0 ## giây mưa to dội thẳng vào thì lửa tắt
const ROOF_HEIGHT := 12.0
const ROOF_SPREAD := 0.6 ## dò năm tia vì mái lều có lỗ thoát khói
const ROOF_RAYS_NEEDED := 3
const BODY_RADIUS := 0.74
const BODY_HEIGHT := 0.5 ## cao hơn một bước chân để không ai đi xuyên lửa

var world: Node ## chỉ cần rain(); null thì trời luôn khô

var _lit := true
var _soak := 0.0
var _wait := 0.0
var _fire: HearthFire


func _init(p_world: Node = null, lit := true) -> void:
	world = p_world
	_lit = lit
	add_to_group(&"hearth")
	add_to_group(&"interactable")


func _ready() -> void:
	add_child(CampParts.build("hearth", false))
	var shape := CylinderShape3D.new()
	shape.radius = BODY_RADIUS
	shape.height = BODY_HEIGHT
	add_child(CampParts.body(shape, Vector3.UP * BODY_HEIGHT * 0.5))
	_fire = HearthFire.new(self)
	add_child(_fire)


func is_lit() -> bool:
	return _lit


func interact_prompt() -> String:
	if not _lit:
		return "Nhóm lửa"
	var craft := get_tree().get_first_node_in_group(Crafting.GROUP) as Crafting
	if craft:
		for id: Variant in craft.done_at(self):
			return "Lấy %s" % RecipeCatalog.output_name(StringName(id)).to_lower()
	return "Nấu nướng"


func interact(player: Node3D) -> void:
	var craft := get_tree().get_first_node_in_group(Crafting.GROUP) as Crafting
	if craft and craft.collect(self):
		return
	if _lit:
		_fire.flare()
		if player and player.get(&"is_local"):
			Events.station_opened.emit(&"hearth")
	elif _is_rained_on():
		if player.get(&"is_local"):
			Events.notice.emit("Mưa nặng hạt quá, lửa không bén. Hãy che mái cho bếp")
	else:
		set_lit(true)


func set_lit(on: bool) -> void:
	if on == _lit:
		return
	_lit = on
	_soak = 0.0
	changed.emit(on)


## Có đủ mái che trên bếp không.
func is_roofed() -> bool:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * (BODY_HEIGHT + 0.1)
	var covered := 0
	for side: Vector3 in [Vector3.ZERO, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var start := from + side * ROOF_SPREAD
		var query := PhysicsRayQueryParameters3D.create(start, start + Vector3.UP * ROOF_HEIGHT, Combat.WORLD_MASK)
		covered += int(not space.intersect_ray(query).is_empty())
	return covered >= ROOF_RAYS_NEEDED


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait += CHECK_INTERVAL
	if not _lit:
		return
	_soak = _soak + CHECK_INTERVAL * _rain() if _is_rained_on() else 0.0
	if _soak >= SOAK_LIMIT:
		set_lit(false)


func _rain() -> float:
	return world.rain() if world else 0.0


func _is_rained_on() -> bool:
	return _rain() > RAIN_THRESHOLD and not is_roofed()
