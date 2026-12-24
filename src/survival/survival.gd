class_name Survival
extends Node
## Thời tiết và mái ấm tác động lên người chơi: Ướt và Nghỉ Ngơi. Quét thưa vì chẳng có gì đổi trong nửa giây.

const HEARTH_GROUP := &"hearth"
const COMFORT_GROUP := &"comfort"
const WET := preload("res://data/effects/wet.tres")
const RESTED := preload("res://data/effects/rested.tres")

const SCAN_INTERVAL := 0.5
const RAIN_THRESHOLD := 0.15
const HEARTH_RANGE := 5.0
const COMFORT_RANGE := 8.0
const REST_BASE := 240.0
const REST_PER_POINT := 60.0

const ROOF_HEIGHT := 14.0
const HEAD := 1.7
const ROOF_SPREAD := 0.8 ## dò năm tia: lều có lỗ thoát khói, một tia thẳng lên có thể lọt qua đúng lỗ
const ROOF_RAYS_NEEDED := 3

var _player: Player
var _world: Node
var _wait := 0.0
var _was_resting := false


func setup(player: Player, world: Node) -> void:
	_player = player
	_world = world


func tick(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or _world == null or not _player.is_alive():
		return
	_wait = SCAN_INTERVAL
	var sheltered := is_sheltered()
	var resting := sheltered and _near_lit_hearth()
	_update_wet(sheltered, resting)
	_update_rest(resting)


## Đang ngồi ấm dưới mái, cạnh lửa (theo lần quét gần nhất).
func is_resting() -> bool:
	return _was_resting


func is_sheltered() -> bool:
	var space := _player.get_world_3d().direct_space_state
	var head := _player.global_position + Vector3.UP * HEAD
	var covered := 0
	for side: Vector3 in [Vector3.ZERO, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var from := head + side * ROOF_SPREAD
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * ROOF_HEIGHT, Combat.WORLD_MASK)):
			covered += 1
	return covered >= ROOF_RAYS_NEEDED


## Mỗi loại đồ tiện nghi chỉ tính một lần, lấy món tốt nhất.
func comfort() -> int:
	var best: Dictionary[StringName, int] = {}
	for item: Node3D in get_tree().get_nodes_in_group(COMFORT_GROUP):
		if item.global_position.distance_to(_player.global_position) <= COMFORT_RANGE:
			best[item.comfort_kind] = maxi(best.get(item.comfort_kind, 0), item.comfort_points)
	var sum := 0
	for points: int in best.values():
		sum += points
	return sum


func _update_wet(sheltered: bool, resting: bool) -> void:
	var raining: bool = _world.has_method(&"rain") and _world.rain() > RAIN_THRESHOLD
	var status := _player.state.status
	if _player.mode == Player.Mode.SWIM or (raining and not sheltered):
		status.apply(WET)
	elif resting: # lửa hong khô áo
		status.remove(WET.id)


func _update_rest(resting: bool) -> void:
	if resting:
		_player.state.status.apply(RESTED, REST_BASE + REST_PER_POINT * comfort())
		if not _was_resting and _player.is_local:
			Events.notice.emit("Hơi ấm bếp lửa thấm vào từng thớ thịt")
	_was_resting = resting


func _near_lit_hearth() -> bool:
	for hearth: Node3D in get_tree().get_nodes_in_group(HEARTH_GROUP):
		if hearth.global_position.distance_to(_player.global_position) <= HEARTH_RANGE and hearth.is_lit():
			return true
	return false
