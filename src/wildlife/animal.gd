class_name Animal
extends CharacterBody3D
## Một con thú theo quy ước Combat. Số liệu ở AnimalDef, tính nết ở minds/, hình ở AnimalView; Wildlife gọi tick().

signal died(animal: Animal)

const THINK_NEAR := 0.15
const THINK_FAR := 0.4
const FAR := 50.0
const LAYER := 4
const LIGHT_BODY := 22.0 ## xa hơn mức này thì khỏi move_and_slide: bám độ cao, tránh cây bằng tia

var def: AnimalDef
var faction: StringName
var manager: Wildlife
var pack: AnimalPack
var slot := -1 ## chỉ số trong WildSite
var killed := false
var tempo := 1.0

var vitals := CreatureVitals.new()
var motor := CreatureMotor.new(self)
var mind: AnimalMind
var view: AnimalView

var _active := false
var _think_wait := 0.0
var _parried_at := -1000


func build(p_def: AnimalDef) -> void:
	def = p_def
	name = String(def.id)
	collision_layer = 0
	collision_mask = TerrainChunk.COLLISION_LAYERS
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.4
	var capsule := CapsuleShape3D.new()
	capsule.radius = def.body_radius
	capsule.height = maxf(def.body_height, def.body_radius * 2.0)
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = capsule.height * 0.5
	add_child(shape)
	view = AnimalView.new()
	add_child(view)
	view.build(def)
	match def.temper:
		"fox": mind = FoxMind.new(self)
		"wolf": mind = WolfMind.new(self)
		"bull": mind = BullMind.new(self)
		_: mind = GrazerMind.new(self)


## Kẻ con thú này đang săn hoặc đang húc; null nếu nó hiền.
func quarry() -> Node3D:
	if is_instance_valid(pack) and is_instance_valid(pack.quarry):
		return pack.quarry
	return mind.fighting()


func activate(p_manager: Wildlife, p_pack: AnimalPack, at: Vector3, yaw: float) -> void:
	manager = p_manager
	pack = p_pack
	faction = def.faction
	killed = false
	tempo = 1.0
	_active = true
	_parried_at = -1000
	_think_wait = randf() * THINK_NEAR
	global_position = manager.ground.at(at)
	rotation = Vector3(0.0, yaw, 0.0)
	collision_layer = LAYER
	vitals.reset(def)
	motor.reset(def, manager.ground)
	view.reset()
	add_to_group(Combat.GROUP)
	show()
	reset_physics_interpolation()
	mind.reset()


## Trả về pool: không còn dấu vết nào của lần sống trước.
func deactivate() -> void:
	_active = false
	_leave_fight()
	view.stop()
	hide()
	for link in died.get_connections():
		died.disconnect(link.callable)


func is_active() -> bool:
	return _active


# --- Quy ước Combat ---

func is_alive() -> bool:
	return _active and not killed and vitals.is_alive()


func aim_point() -> Vector3:
	return global_position + Vector3.UP * def.body_height * 0.6


func is_staggered() -> bool:
	return is_alive() and vitals.staggered > 0.0


func take_hit(hit: HitInfo) -> HitInfo.Outcome:
	if not is_alive() or not Combat.hostile(hit.faction, faction):
		return HitInfo.Outcome.IGNORED
	vitals.receive(hit)
	view.flash()
	var away := global_position - hit.origin
	away.y = 0.0
	motor.shove(away.normalized() * hit.knockback)
	var outcome := HitInfo.Outcome.HURT if vitals.is_alive() else HitInfo.Outcome.KILLED
	if outcome == HitInfo.Outcome.KILLED:
		_die()
	else:
		var flinched := vitals.try_flinch(hit.stagger)
		mind.on_hurt(hit.source if is_instance_valid(hit.source) else null, flinched)
	Events.combat_hit.emit(aim_point(), outcome, vitals.last_amount, self)
	return outcome


## Có thể bị gọi hai lần cho một cú đỡ: chỉ tính lần đầu.
func on_parried(_by: Node3D) -> void:
	var now := Engine.get_physics_frames()
	if not is_alive() or now - _parried_at < 10:
		return
	_parried_at = now
	vitals.begin_stagger()
	mind.go(&"stagger")


# --- Nhịp sống ---

func tick(delta: float, focus_distance: float) -> void:
	if not killed:
		vitals.tick(delta)
		if not vitals.is_alive():
			_die() # cháy hoặc độc
	var pace := 1.0 if killed else vitals.status.multiplier(&"move_speed")
	tempo = 0.0 if pace < Creature.FROZEN_PACE else lerpf(1.0, minf(pace, 1.0), 0.6)
	motor.speed_scale = 0.0 if tempo == 0.0 else pace
	_think_wait -= delta
	if _think_wait <= 0.0 and not killed:
		var step := THINK_FAR if focus_distance > FAR else THINK_NEAR
		_think_wait += step
		mind.think(step)
		motor.steer(manager.neighbours(self), step)
	mind.tick(delta * tempo)
	# CreatureMotor chuyển sang bám độ cao từ SOLID_DISTANCE; thú chuyển sớm hơn cho nhẹ.
	motor.tick(delta, focus_distance + CreatureMotor.SOLID_DISTANCE - LIGHT_BODY)
	view.tick(delta, focus_distance)


func flat_gap(node: Node3D) -> float:
	return Vector2(node.global_position.x - global_position.x, node.global_position.z - global_position.z).length()


func _die() -> void:
	killed = true
	_leave_fight()
	mind.go(&"dead")
	died.emit(self)


func _leave_fight() -> void:
	collision_layer = 0
	remove_from_group(Combat.GROUP)
	if pack:
		pack.remove(self)
