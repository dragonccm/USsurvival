class_name Arrow
extends Node3D
## Một mũi tên. Quét tia theo quãng bay mỗi tick nên không xuyên tường dù bay nhanh.

enum Phase { IDLE, FLYING, SPENT, STUCK }

const MODEL := "res://assets/models/arrow.glb"
const GRAVITY := 6.5
const WIND := 1.3 ## m/s² khi gió mạnh nhất
const HIT_RADIUS := 0.12
const FLIGHT_TIME := 4.0
const STUCK_TIME := 7.0
const SPENT_TIME := 1.2
const DEPTH := 0.12
const TAIL := 0.5 ## m từ mũi tên tới chỗ vệt gió bắt đầu
const TRAIL_LENGTH := 2.4

static var _trail_mesh: QuadMesh

var phase := Phase.IDLE
var velocity := Vector3.ZERO

var _hit: HitInfo
var _left := 0.0
var _ignored: Array[Node3D] = []
var _flown := 0.0
var _spin := Vector3.ZERO
var _trail := MeshInstance3D.new()
var _ray := PhysicsRayQueryParameters3D.new()


func _init() -> void:
	add_child(model())
	if _trail_mesh == null:
		_trail_mesh = _build_trail()
	_trail.mesh = _trail_mesh
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_trail)
	_ray.collision_mask = Combat.WORLD_MASK
	hide()


static func model() -> Node3D:
	return (load(MODEL) as PackedScene).instantiate()


func launch(from: Vector3, p_velocity: Vector3, hit: HitInfo) -> void:
	phase = Phase.FLYING
	velocity = p_velocity
	_hit = hit
	_left = FLIGHT_TIME
	_ignored.clear()
	global_position = from
	_point_along(velocity)
	_flown = 0.0
	_stretch_trail()
	_trail.show()
	show()
	reset_physics_interpolation()


func retire() -> void:
	phase = Phase.IDLE
	_hit = null
	_ignored.clear()
	hide()


func tick(delta: float, wind: Vector3, ground: GroundMap) -> void:
	_left -= delta
	if _left <= 0.0:
		retire()
		return
	match phase:
		Phase.FLYING: _fly(delta, wind, ground)
		Phase.SPENT: _tumble(delta, ground)


func _fly(delta: float, wind: Vector3, ground: GroundMap) -> void:
	velocity += (Vector3.DOWN * GRAVITY + wind * WIND) * delta
	var from := global_position
	var to := from + velocity * delta
	_ray.from = from
	_ray.to = to
	var wall := get_world_3d().direct_space_state.intersect_ray(_ray)
	var stop: Vector3 = wall.position if not wall.is_empty() else to
	var floor_y := ground.height(stop.x, stop.z)
	# Xa tâm thì đất không có va chạm: tự so với hàm độ cao.
	var lands := not wall.is_empty() or stop.y <= floor_y

	var victim := _first_victim(from, stop)
	if victim:
		_strike(victim)
		return
	_point_along(velocity)
	if lands:
		global_position = Vector3(stop.x, maxf(stop.y, floor_y), stop.z) + velocity.normalized() * DEPTH
		phase = Phase.STUCK
		_left = STUCK_TIME
		_trail.hide()
	else:
		global_position = to
		_flown += from.distance_to(to)
		_stretch_trail()


func _first_victim(from: Vector3, to: Vector3) -> Node3D:
	var best: Node3D
	var best_distance := INF
	for node: Node3D in get_tree().get_nodes_in_group(Combat.GROUP):
		if not Combat.hostile(node.faction, _hit.faction) or node in _ignored or not node.is_alive():
			continue
		var distance := from.distance_squared_to(node.global_position)
		if distance >= best_distance or distance > 9.0:
			continue
		var body := node as Creature
		var tall := body.def.body_height if body else 1.75
		var radius := (body.def.body_radius if body else 0.36) + HIT_RADIUS
		var foot := node.global_position
		var pair := Geometry3D.get_closest_points_between_segments(from, to, foot + Vector3.UP * 0.2, foot + Vector3.UP * (tall - 0.1))
		if pair[0].distance_to(pair[1]) <= radius:
			best = node
			best_distance = distance
	return best


func _strike(victim: Node3D) -> void:
	match victim.take_hit(_hit) as HitInfo.Outcome:
		HitInfo.Outcome.IGNORED: # đang né: bay xuyên qua, không thử lại
			_ignored.append(victim)
			global_position += velocity * get_physics_process_delta_time()
		HitInfo.Outcome.BLOCKED:
			_deflect(0.16)
		HitInfo.Outcome.PARRIED:
			_deflect(0.4)
		_:
			retire()


func _deflect(keep: float) -> void:
	phase = Phase.SPENT
	_left = SPENT_TIME
	_trail.hide()
	velocity = -velocity * keep + Vector3(randf_range(-2, 2), randf_range(2, 4), randf_range(-2, 2))
	_spin = Vector3(randf_range(-14, 14), randf_range(-14, 14), 0.0)


func _tumble(delta: float, ground: GroundMap) -> void:
	velocity.y -= 14.0 * delta
	var next := global_position + velocity * delta
	var h := ground.height(next.x, next.z)
	if next.y <= h + 0.03:
		next.y = h + 0.03
		velocity = Vector3.ZERO
		_spin = Vector3.ZERO
	global_position = next
	rotate_object_local(Vector3.RIGHT, _spin.x * delta)
	rotate_object_local(Vector3.UP, _spin.y * delta)


func _point_along(direction: Vector3) -> void:
	var up := Vector3.UP if absf(direction.normalized().y) < 0.99 else Vector3.RIGHT
	global_basis = Basis.looking_at(direction, up)


## Vệt dài dần theo quãng đã bay, nếu không lúc vừa buông nó xuyên ngược qua người bắn.
func _stretch_trail() -> void:
	var length := clampf(_flown, 0.05, TRAIL_LENGTH)
	var turned := Basis(Vector3.UP, PI * 0.5).scaled_local(Vector3(length / TRAIL_LENGTH, 1.0, 1.0))
	_trail.transform = Transform3D(turned, Vector3(0.0, 0.0, TAIL + length * 0.5))


## Vệt gió mảnh phía sau để mắt kịp bắt được đường bay.
static func _build_trail() -> QuadMesh:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.85, 0.9, 1.0, 0.0))
	gradient.set_color(1, Color(0.85, 0.9, 1.0, 0.3))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 32
	texture.height = 1
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_texture = texture
	var quad := QuadMesh.new()
	quad.size = Vector2(TRAIL_LENGTH, 0.035)
	quad.orientation = PlaneMesh.FACE_Y
	quad.material = material
	return quad
