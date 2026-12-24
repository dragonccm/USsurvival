class_name Creature
extends CharacterBody3D
## Một sinh vật theo quy ước Combat. Số liệu ở FoeDef, hành vi ở states/, hình ở CreatureView.
## Creatures gọi tick(); instance quay về pool sau khi chết nên mọi trạng thái phải qua activate().

signal died(creature: Creature) ## bị giết hoặc hết hạn triệu hồi

const THINK_STEP := 0.15 ## khoảng 6-7 lần quyết định mỗi giây
const FROZEN_PACE := 0.1 ## chậm hơn mức này coi như đóng băng
const LAYER := 4

var def: FoeDef
var faction: StringName
var home := Vector3.ZERO
var summoner: Node3D
var life_left := INF
var cooldown := 0.0
var tempo := 1.0 ## nhịp ra đòn: chậm lại khi tê cóng, 0 khi đóng băng
var killed := false
var announced := true ## có diễn clip xuất hiện không; quái ở trại thì đã đứng đó sẵn
var manager: Creatures

var vitals := CreatureVitals.new()
var motor := CreatureMotor.new(self)
var senses := CreatureSenses.new(self)
var brain := CreatureBrain.new(self)
var view: CreatureView

var _active := false
var _think_wait := 0.0
var _parried_at := -1000


func build(p_def: FoeDef) -> void:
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
	view = CreatureView.new()
	add_child(view)
	view.build(def)


func activate(p_manager: Creatures, at: Vector3, yaw: float, p_summoner: Node3D, lifetime: float) -> void:
	manager = p_manager
	summoner = p_summoner
	faction = summoner.faction if summoner else def.faction
	life_left = lifetime if lifetime > 0.0 else INF
	cooldown = randf_range(0.2, 0.8)
	tempo = 1.0
	killed = false
	_active = true
	_parried_at = -1000
	_think_wait = randf() * THINK_STEP
	global_position = Vector3(at.x, maxf(at.y, manager.ground.height(at.x, at.z)), at.z)
	home = global_position
	rotation = Vector3(0.0, yaw, 0.0)
	# Linh hồn đồng minh không có lớp va chạm: không bao giờ chắn người chơi hay camera.
	collision_layer = 0 if is_ally() else LAYER
	vitals.reset(def)
	motor.reset(def, manager.ground)
	senses.reset()
	view.reset()
	add_to_group(Combat.GROUP)
	show()
	reset_physics_interpolation()
	brain.start(&"arrive")


## Trả về pool: không còn dấu vết nào của lần sống trước.
func deactivate() -> void:
	_active = false
	brain.stop()
	collision_layer = 0
	remove_from_group(Combat.GROUP)
	manager.slots.release(self)
	senses.reset()
	summoner = null
	view.stop()
	hide()
	for link in died.get_connections():
		died.disconnect(link.callable)


func is_active() -> bool:
	return _active


func is_ally() -> bool:
	return summoner != null


# --- Quy ước Combat ---

func is_alive() -> bool:
	return _active and not killed and life_left > 0.0 and vitals.is_alive()


func aim_point() -> Vector3:
	return global_position + Vector3.UP * def.body_height * 0.6


func eye_point() -> Vector3:
	return global_position + Vector3.UP * def.body_height * 0.88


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
		_react(hit)
	Events.combat_hit.emit(aim_point(), outcome, vitals.last_amount, self)
	return outcome


## Có thể bị gọi hai lần cho một cú đỡ (bởi mục tiêu lẫn bởi đòn đánh): chỉ tính lần đầu.
func on_parried(_by: Node3D) -> void:
	var now := Engine.get_physics_frames()
	if not is_alive() or def.style == "ranged" or now - _parried_at < 10:
		return
	_parried_at = now
	vitals.begin_stagger()
	brain.go(&"stagger")


# --- Nhịp sống ---

func tick(delta: float, focus_distance: float) -> void:
	life_left -= delta
	cooldown -= delta * tempo
	senses.cool_down(delta)
	if not killed:
		vitals.tick(delta)
		if not vitals.is_alive():
			_die()
		elif life_left <= 0.0 or (is_ally() and not is_instance_valid(summoner)):
			dismiss()
	var pace := 1.0 if killed else vitals.status.multiplier(&"move_speed")
	var frozen := pace < FROZEN_PACE
	motor.speed_scale = 0.0 if frozen else pace
	tempo = 0.0 if frozen else lerpf(1.0, minf(pace, 1.0), 0.6)
	_think_wait -= delta
	if _think_wait <= 0.0:
		_think_wait += THINK_STEP
		if not killed:
			brain.think(THINK_STEP)
			motor.steer(manager.neighbours(self), THINK_STEP)
	brain.tick(delta * tempo)
	motor.tick(delta, focus_distance)
	view.tick(delta, focus_distance)


## Tan biến không tính là bị giết: hết hạn triệu hồi hoặc trời sáng.
func dismiss() -> void:
	if killed or not _active:
		return
	killed = true
	life_left = 0.0
	_leave_fight()
	brain.go(&"vanish")
	died.emit(self)


## Nơi phải ở gần: người triệu hồi, hoặc trại.
func anchor() -> Vector3:
	return summoner.global_position if is_ally() and is_instance_valid(summoner) else home


func leash() -> float:
	return def.guard_range * 1.6 if is_ally() else def.leash_range


func rest_state() -> StringName:
	return &"follow" if is_ally() else &"home"


func _react(hit: HitInfo) -> void:
	var attacker := hit.source if is_instance_valid(hit.source) else null
	if attacker and attacker.has_method(&"is_alive") and attacker.is_alive():
		var current := senses.target if senses.has_target() else null
		if current == null or current == attacker or global_position.distance_to(attacker.global_position) < global_position.distance_to(current.global_position):
			senses.provoke(attacker)
			manager.alert_allies(self, attacker)
	elif not senses.has_target():
		senses.hear(hit.origin)
	if is_staggered():
		brain.go(&"stagger")
	elif not (def.armored_swing and brain.current == &"attack") and brain.can_flinch() and vitals.try_flinch(hit.stagger):
		brain.go(&"hurt")


func _die() -> void:
	killed = true
	_leave_fight()
	brain.go(&"dead")
	died.emit(self)


func _leave_fight() -> void:
	collision_layer = 0
	remove_from_group(Combat.GROUP)
	manager.slots.release(self)
