class_name Fireball
extends Node3D
## Quả cầu lửa đang bay. Quét tia mỗi tick vật lý nên không lọt qua tường dù bay nhanh.

const SOLID_MASK := 0b1001 ## world + props
const BODY_HALF := 0.5 ## nửa chiều cao thân tính từ aim_point

var _vfx: Vfx
var _def: ProjectileSpellDef
var _source: Node3D
var _faction: StringName
var _direction := Vector3.FORWARD
var _left := 0.0 ## quãng còn bay được
var _view: FireballView


func _init(vfx: Vfx) -> void:
	_vfx = vfx
	_view = FireballView.new(vfx)
	add_child(_view)


## Godot bật lại _process khi node vào cây nên phải tắt ở đây chứ không phải trong _init.
func _ready() -> void:
	set_physics_process(false)


func is_flying() -> bool:
	return _left > 0.0


func launch(source: Node3D, def: ProjectileSpellDef) -> void:
	_source = source
	_faction = source.faction
	_def = def
	_left = def.reach
	var aim: Dictionary = source.aim()
	_direction = (aim.direction as Vector3).normalized()
	var body: Vector3 = source.aim_point()
	var hand: Vector3 = source.hand_point()
	var up := Vector3.UP if absf(_direction.y) < 0.98 else Vector3.RIGHT
	global_transform = Transform3D(Basis.looking_at(_direction, up), hand)
	reset_physics_interpolation()
	_view.ignite(def.color)
	SpellFx.muzzle_fire(_vfx, hand, _direction)
	set_physics_process(true)
	# Đoạn từ thân tới bàn tay cũng phải quét: tay có thể đang thò qua tường.
	_sweep(body, hand)


func _physics_process(delta: float) -> void:
	var from := global_position
	var to := from + _direction * minf(_def.speed * delta, _left)
	if _sweep(from, to):
		return
	global_position = to
	_left -= from.distance_to(to)
	if _left <= 0.001:
		_explode(to, Vector3.ZERO, null)


## Trả về true nếu đã nổ trên đoạn này.
func _sweep(from: Vector3, to: Vector3) -> bool:
	var end := to
	var normal := Vector3.ZERO
	var blocked := false
	var query := PhysicsRayQueryParameters3D.create(from, to, SOLID_MASK)
	var wall := get_world_3d().direct_space_state.intersect_ray(query)
	if wall:
		end = wall.position
		normal = wall.normal
		blocked = true
	elif _source_sees_ground() and _source.ground_between(from, to) != Vector3.INF:
		end = _source.ground_between(from, to)
		normal = Vector3.UP
		blocked = true
	var victim := _first_body(from, end)
	if victim:
		var near := GiantBody.nearest(victim, from, end) if GiantBody.is_giant(victim) else Geometry3D.get_closest_points_between_segments(from, end,
				victim.aim_point() + Vector3.DOWN * BODY_HALF, victim.aim_point() + Vector3.UP * BODY_HALF)
		_explode(near[0], Vector3.ZERO, victim)
		return true
	if not blocked and _is_under_water(end):
		SpellFx.steam(_vfx, end)
		blocked = true
	if blocked:
		_explode(end, normal, null)
	return blocked


func _first_body(from: Vector3, to: Vector3) -> Node3D:
	var best: Node3D
	var best_distance := INF
	for enemy in Combat.enemies_near(get_tree(), (from + to) * 0.5, from.distance_to(to) * 0.5 + 1.5, _faction):
		var middle: Vector3 = enemy.aim_point()
		var near := Geometry3D.get_closest_points_between_segments(from, to,
				middle + Vector3.DOWN * BODY_HALF, middle + Vector3.UP * BODY_HALF)
		if near[0].distance_to(near[1]) <= _def.hit_radius and from.distance_to(near[0]) < best_distance:
			best = enemy
			best_distance = from.distance_to(near[0])
	for giant in GiantBody.all(get_tree(), _faction):
		var near := GiantBody.nearest(giant, from, to)
		if near[0].distance_to(near[1]) <= _def.hit_radius + giant.body_radius() and from.distance_to(near[0]) < best_distance:
			best = giant
			best_distance = from.distance_to(near[0])
	return best


func _source_sees_ground() -> bool:
	return is_instance_valid(_source) and _source.has_method(&"ground_between")


func _is_under_water(at: Vector3) -> bool:
	return is_instance_valid(_source) and _source.has_method(&"water_level_at") and _source.water_level_at(at) > at.y


func _explode(at: Vector3, normal: Vector3, direct: Node3D) -> void:
	_left = 0.0
	set_physics_process(false)
	_view.quench()
	# Lùi khỏi mặt tường để tia kiểm tra che chắn không bắt đầu từ trong tường.
	var heart := at + normal * 0.15 - _direction * 0.05
	SpellFx.explosion(_vfx, get_world_3d(), heart, normal, _def.power)
	for giant in GiantBody.all(get_tree(), _faction):
		if giant == direct or GiantBody.gap(giant, heart) < _def.power * 0.5:
			_burn(giant, heart, 1.0 if giant == direct else _def.edge_damage)
	for enemy in Combat.enemies_near(get_tree(), heart, _def.power, _faction):
		if GiantBody.is_giant(enemy):
			continue
		if enemy != direct and (not Combat.clear_line(self, heart, enemy.aim_point())
				or (_source_sees_ground() and _source.ground_between(heart, enemy.aim_point()) != Vector3.INF)):
			continue
		var share := 1.0
		if enemy != direct:
			share = lerpf(1.0, _def.edge_damage, heart.distance_to(enemy.aim_point()) / _def.power)
		_burn(enemy, heart, share)


func _burn(enemy: Node3D, heart: Vector3, share: float) -> void:
	var hit := HitInfo.create(_source if is_instance_valid(_source) else null, _faction, _def.damage.duplicate(), _def.stagger * share)
	hit.origin = heart
	hit.knockback = _def.knockback * share
	hit.can_parry = false
	hit.is_projectile = true
	hit.status = _def.status
	var outcome: HitInfo.Outcome = enemy.take_hit(hit.scaled(share))
	if outcome == HitInfo.Outcome.HURT and _def.status:
		_vfx.burning.attach(enemy, _def.status.duration)
