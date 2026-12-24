class_name ArrowPool
extends Node3D
## Pool mũi tên và phép tính đường ngắm. Creatures gọi tick().

const LIMIT := 24

var _arrows: Array[Arrow] = []


func shoot(shooter: Creature, from: Vector3, target: Node3D) -> Arrow:
	var def := shooter.def
	var hit := HitInfo.create(shooter, shooter.faction, def.damage.duplicate(), def.shot_stagger)
	hit.origin = from
	hit.knockback = def.knockback
	hit.is_projectile = true
	var arrow := _acquire()
	arrow.launch(from, aim(from, target, def.projectile_speed, def.lead), hit)
	return arrow


## Vận tốc ban đầu để rơi trúng ngực mục tiêu, bù trọng lực và một phần chuyển động.
static func aim(from: Vector3, target: Node3D, speed: float, lead: float) -> Vector3:
	var point: Vector3 = target.aim_point()
	var body := target as CharacterBody3D
	var motion := Vector3(body.velocity.x, 0.0, body.velocity.z) if body else Vector3.ZERO
	var time := from.distance_to(point) / speed
	time = from.distance_to(point + motion * time * lead) / speed
	var to := point + motion * time * lead + Vector3.UP * 0.5 * Arrow.GRAVITY * time * time - from
	return to.normalized() * speed


func tick(delta: float, state: WorldState, ground: GroundMap) -> void:
	var wind := state.wind_vector() * state.wind_strength
	for arrow in _arrows:
		if arrow.phase != Arrow.Phase.IDLE:
			arrow.tick(delta, Vector3(wind.x, 0.0, wind.y), ground)


func flying() -> int:
	return _arrows.reduce(func(sum: int, a: Arrow) -> int: return sum + int(a.phase == Arrow.Phase.FLYING), 0)


## Hết chỗ thì dùng lại mũi tên cũ nhất, thường là cái đang cắm dưới đất.
func _acquire() -> Arrow:
	for arrow in _arrows:
		if arrow.phase == Arrow.Phase.IDLE:
			return arrow
	if _arrows.size() < LIMIT:
		var made := Arrow.new()
		add_child(made)
		_arrows.append(made)
		return made
	var oldest: Arrow = _arrows.pop_front()
	_arrows.append(oldest)
	return oldest
