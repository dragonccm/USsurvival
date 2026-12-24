extends RigidBody3D

const FLOOR_FIRE_SCENE: PackedScene = preload("res://objects/floor_on_fire.tscn")
const ENEMY_BOUNCE_UPWARD_SPEED := 2.0
const ENEMY_BOUNCE_SPEED_FACTOR := 0.45
const ENEMY_BOUNCE_COLLISION_IGNORE_TIME := 0.18

@export_range(1.0, 30.0, 0.5) var floor_fire_lifetime := 8.0

var _detonated := false
var _thrower: CollisionObject3D
var _bounced_enemies: Dictionary = {}


func _ready() -> void:
	contact_monitor = true
	max_contacts_reported = 8
	continuous_cd = true
	body_entered.connect(_on_body_entered)
	_add_enemy_contact_fallback()


func _add_enemy_contact_fallback() -> void:
	# This slightly larger sensor catches enemy contact even if the small visual fireball
	# crosses the enemy collider between physics steps. The rigid body still handles impact.
	var detector := Area3D.new()
	detector.name = "EnemyContactDetector"
	detector.collision_layer = 0
	detector.collision_mask = 3
	detector.body_entered.connect(_on_enemy_detector_body_entered)
	add_child(detector)
	var detector_shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.35
	detector_shape.shape = sphere
	detector.add_child(detector_shape)


func launch(direction: Vector3, speed: float, upward_impulse: float = 5.0, thrower: CollisionObject3D = null) -> void:
	_thrower = thrower
	if is_instance_valid(_thrower):
		add_collision_exception_with(_thrower)
	var forward := direction.normalized()
	linear_velocity = forward * speed + Vector3.UP * upward_impulse
	apply_torque_impulse(Vector3(1, 1, 1))


func _on_body_entered(body: Node) -> void:
	if _detonated or body == _thrower:
		return
	if body.is_in_group("enemy"):
		_bounce_off_enemy(body as Node3D)
		return
	_detonate(body)


func _on_enemy_detector_body_entered(body: Node3D) -> void:
	if _detonated or body == _thrower or not body.is_in_group("enemy"):
		return
	_bounce_off_enemy(body)


func _bounce_off_enemy(enemy: Node3D) -> void:
	if not is_instance_valid(enemy):
		return
	var enemy_id := enemy.get_instance_id()
	if _bounced_enemies.has(enemy_id):
		return
	_bounced_enemies[enemy_id] = true

	var away_from_enemy := global_position - enemy.global_position
	if away_from_enemy.length_squared() < 0.001:
		away_from_enemy = -linear_velocity
	if away_from_enemy.length_squared() < 0.001:
		away_from_enemy = Vector3.BACK
	var bounce_normal := away_from_enemy.normalized()
	var incoming_velocity := linear_velocity
	var bounce_direction := incoming_velocity.bounce(bounce_normal).normalized()
	if bounce_direction.length_squared() < 0.001:
		bounce_direction = bounce_normal
	linear_velocity = bounce_direction * maxf(incoming_velocity.length() * ENEMY_BOUNCE_SPEED_FACTOR, 2.0)
	linear_velocity += Vector3.UP * ENEMY_BOUNCE_UPWARD_SPEED
	sleeping = false

	# Briefly ignore this enemy so the rigid body can leave its collider after the bounce.
	if enemy is PhysicsBody3D:
		var physics_enemy := enemy as PhysicsBody3D
		add_collision_exception_with(physics_enemy)
		var ignore_timer := get_tree().create_timer(ENEMY_BOUNCE_COLLISION_IGNORE_TIME)
		ignore_timer.timeout.connect(func() -> void:
			if is_instance_valid(self) and is_instance_valid(physics_enemy):
				remove_collision_exception_with(physics_enemy)
		)


func _detonate(impact_body: Node = null) -> void:
	if _detonated:
		return
	_detonated = true
	var impact_position := global_position
	var scene_root := get_tree().current_scene
	if scene_root != null:
		var ground_position := _find_ground_position(impact_position, impact_body)
		_spawn_floor_fire(scene_root, ground_position)
	queue_free()


func _find_ground_position(near_position: Vector3, impact_body: Node = null) -> Vector3:
	var world := get_world_3d()
	if world == null:
		return near_position
	var query := PhysicsRayQueryParameters3D.create(near_position + Vector3.UP * 3.0, near_position - Vector3.UP * 10.0)
	var excluded: Array[RID] = [get_rid()]
	if is_instance_valid(_thrower):
		excluded.append(_thrower.get_rid())
	if is_instance_valid(impact_body) and impact_body.is_in_group("enemy") and impact_body is CollisionObject3D:
		excluded.append((impact_body as CollisionObject3D).get_rid())
	query.exclude = excluded
	var result := world.direct_space_state.intersect_ray(query)
	if result.is_empty():
		return near_position
	return Vector3(result["position"]) + Vector3.UP * 0.12


func _spawn_floor_fire(scene_root: Node, fire_position: Vector3) -> void:
	var floor_fire := FLOOR_FIRE_SCENE.instantiate() as Node3D
	if floor_fire == null:
		return
	var audio_players := floor_fire.find_children("*", "AudioStreamPlayer3D", true, false)
	for node in audio_players:
		(node as AudioStreamPlayer3D).autoplay = false
	var desired_transform := Transform3D(Basis.IDENTITY, fire_position)
	if scene_root is Node3D:
		var root_3d := scene_root as Node3D
		floor_fire.transform = root_3d.global_transform.affine_inverse() * desired_transform
	else:
		floor_fire.position = fire_position
	# Set the transform before entering the tree so the scene's world-space particles prewarm at impact.
	scene_root.add_child(floor_fire)
	var cleanup_timer := get_tree().create_timer(floor_fire_lifetime)
	cleanup_timer.timeout.connect(floor_fire.queue_free)
