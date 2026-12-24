class_name AnimalMind
extends RefCounted
## Phần chung của mọi loài: ăn, dạo, ngẩng nhìn, chạy trốn, đau, choáng, chết. Loài riêng ghi đè think_calm() và on_hurt().

const LUNGE_ROOM := 1.1 ## m giữa hai tâm
const REACT := Vector2(0.0, 0.4) ## giây giật mình lệch nhau khi cả đàn bỏ chạy

var a: Animal
var state: StringName = &"graze"
var time := 0.0
var cooldown := 0.0 ## giây tới khi được ra đòn tiếp

var _length := 0.0 ## thời lượng của việc đang làm
var _watched: Node3D
var _goal := Vector3.INF
var _delay := 0.0
var _lane := Vector3.ZERO
var _stride := 1.0
var _leap := 0.0
var _attack: AttackDef
var _struck := false
var _foe: Node3D


func _init(animal: Animal) -> void:
	a = animal


func reset() -> void:
	cooldown = randf_range(0.5, 1.5)
	_watched = null
	_foe = null
	_stride = randf_range(0.93, 1.05) # tốc độ mỗi con hơi khác
	go(&"graze")


func go(next: StringName) -> void:
	if state == &"dead" and a.killed and time > 0.0:
		return
	a.motor.turn_scale = 1.0
	state = next
	time = 0.0
	match next:
		&"graze":
			a.motor.halt()
			_length = randf_range(a.def.graze_time.x, a.def.graze_time.y)
			a.view.locomotion(rest_clip())
		&"stroll":
			a.view.locomotion()
		&"watch":
			a.motor.halt()
			_length = randf_range(a.def.patience.x, a.def.patience.y)
			a.view.locomotion()
		&"flee":
			_delay = randf_range(REACT.x, REACT.y)
			_lane = Vector3(randf_range(-3.0, 3.0), 0.0, randf_range(-3.0, 3.0))
			_leap = randf_range(0.8, 4.0)
			a.view.locomotion()
		&"hurt":
			a.motor.halt()
			_length = a.view.play(&"hurt", 0.06)
		&"stagger":
			a.motor.halt()
			a.view.play(&"hurt", 0.08)
			_length = a.def.stagger_time
		&"dead":
			a.motor.halt()
			a.view.play(&"death", 0.1)
		&"attack":
			_begin_attack()


## Loài hay ăn cỏ thì phần lớn thời gian cúi đầu.
func rest_clip() -> StringName:
	return &"eat" if randf() < 0.65 else ([&"idle", &"idle_2"] as Array[StringName]).pick_random()


func think(step: float) -> void:
	if state in [&"dead", &"hurt", &"stagger", &"attack"]:
		return
	if a.pack.mood == AnimalPack.Mood.FLEE:
		_think_flee()
		return
	if state == &"flee":
		go(&"stroll")
		_goal = _spot_near(a.pack.spot)
	think_calm(step)


func think_calm(_step: float) -> void:
	if not look_out():
		think_idle()


## Trả về true nếu có kẻ đáng để ý. Kẻ lạ còn xa thì nhìn; gần quá hoặc nhìn mãi mà vẫn tới thì cả đàn chạy.
func look_out() -> bool:
	var stranger := a.manager.nearest_threat(a)
	if stranger == null:
		if state == &"watch" and time > 1.2:
			go(&"graze")
		return state == &"watch"
	var gap := a.flat_gap(stranger)
	var notice := notice_range(stranger)
	if gap > notice * (1.25 if state == &"watch" else 1.0):
		if state == &"watch" and time > 1.2:
			go(&"graze")
		return state == &"watch"
	if gap < notice * a.def.bolt_part or (state == &"watch" and time > _length and gap < notice):
		a.pack.bolt(stranger)
		_think_flee()
		return true
	if state != &"watch":
		_watched = stranger
		go(&"watch")
	a.motor.face(stranger.global_position - a.global_position)
	return true


## Đi rón rén thì tới gần được, chạy thì bị phát hiện từ xa.
func notice_range(who: Node3D) -> float:
	var body := who as CharacterBody3D
	var speed := Vector2(body.velocity.x, body.velocity.z).length() if body else 3.0
	return lerpf(a.def.alert_walk, a.def.alert_run, clampf((speed - 2.0) / 5.5, 0.0, 1.0))


func think_idle() -> void:
	match state:
		&"graze":
			var far := a.global_position.distance_to(a.pack.spot) > a.def.stray + 3.0
			if time > _length or (far and time > 2.0):
				_goal = _spot_near(a.pack.spot)
				go(&"stroll")
		&"stroll":
			if _goal == Vector3.INF:
				_goal = _spot_near(a.pack.spot)
			if a.motor.go_to(_goal, stroll_speed(), 0.8) or a.motor.stuck >= 2 or time > 20.0:
				_goal = Vector3.INF
				go(&"graze")
		_:
			go(&"graze")


## Tụt lại xa đàn thì đi nhanh hơn.
func stroll_speed() -> float:
	return a.def.walk_speed * (2.2 if a.global_position.distance_to(_goal) > 14.0 else 1.0)


func tick(delta: float) -> void:
	time += delta
	cooldown -= delta
	match state:
		&"flee":
			_leap -= delta
			if a.def.leaps and _leap <= 0.0 and a.motor.ground_speed() > a.def.run_speed * 0.75:
				_leap = randf_range(2.6, 6.0)
				_length = time + a.view.play(&"jump", 0.12) - 0.15
			elif _length > 0.0 and time >= _length:
				_length = 0.0
				a.view.locomotion()
		&"hurt":
			if time >= _length:
				after_hurt()
		&"stagger":
			if a.vitals.staggered <= 0.0:
				after_hurt()
		&"attack":
			_tick_attack()
		&"dead":
			if time > a.def.corpse_time:
				a.view.set_sink((time - a.def.corpse_time) * 0.5)
			if time > a.def.corpse_time + 3.0:
				a.manager.recycle(a)


## attacker có thể null (cháy, bẫy).
func on_hurt(attacker: Node3D, flinched: bool) -> void:
	if attacker:
		a.pack.bolt(attacker)
	if a.is_staggered():
		go(&"stagger")
	elif flinched:
		go(&"hurt")


## Bị rượt lâu thì đuối: bầy sói mới có cơ hội.
func tire() -> void:
	_stride = minf(_stride, 0.84)


func after_hurt() -> void:
	go(&"graze" if a.pack.mood == AnimalPack.Mood.CALM else &"flee")


func _think_flee() -> void:
	if state != &"flee":
		go(&"flee")
		_length = 0.0
	if time < _delay:
		return
	var lead := a.pack.center() + a.pack.heading * 16.0 + _lane
	# Con chạy trước không vòng lại vì tâm đàn còn ở phía sau.
	var goal := a.global_position + (a.pack.heading * 12.0 + (lead - a.global_position).limit_length(8.0))
	a.motor.go_to(goal, a.def.run_speed * _stride)


func _spot_near(center: Vector3) -> Vector3:
	for i in 5:
		var out := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * a.def.stray * sqrt(randf_range(0.08, 1.0))
		var p := center + out
		if a.manager.ground.height(p.x, p.z) > 0.6:
			return a.manager.ground.at(p)
	return a.global_position


# --- Đòn đánh, dùng chung cho sói, bò và hươu ---

## Đang giao đấu với ai; null nếu không.
func fighting() -> Node3D:
	return _foe if state == &"attack" and _alive(_foe) else null


func strike_at(foe: Node3D) -> void:
	_foe = foe
	go(&"attack")


func _begin_attack(from := 0.0) -> void:
	_attack = a.def.attacks.pick_random()
	_struck = false
	time = from
	a.motor.halt()
	a.view.play(_attack.clip, 0.1, from)


func _tick_attack() -> void:
	var hit := _attack.hit_time
	if time < hit:
		# Càng gần lúc trúng càng khó đổi hướng: né ngang là thoát.
		a.motor.turn_scale = 0.5 if time < hit * 0.55 else 0.05
		var gap := INF
		if _alive(_foe):
			a.motor.face(_foe.global_position - a.global_position)
			gap = a.flat_gap(_foe)
		if _attack.lunge > 0.0 and time > hit - 0.24:
			# Tới sát thì hãm hẳn: đà còn lại đủ để chui qua người.
			a.motor.shove(a.motor.forward() * (_attack.lunge if gap > LUNGE_ROOM + 0.25 else 0.01))
	elif not _struck:
		_struck = true
		if _attack.lunge > 0.0:
			a.motor.shove(a.motor.forward() * 0.01)
		_land_blow()
	elif time >= hit + _attack.recover:
		cooldown = a.def.attack_cooldown * randf_range(0.8, 1.3)
		after_attack()


func after_attack() -> void:
	go(&"graze")


func _land_blow() -> void:
	for target in Combat.enemies_in_arc(a, a.faction, a.motor.forward(), _attack.reach, _attack.arc_deg):
		if not may_hit(target):
			continue
		var hit := HitInfo.create(a, a.faction, a.def.damage.duplicate(), _attack.stagger)
		hit.scaled(_attack.damage_scale)
		hit.knockback = a.def.knockback * _attack.knockback_scale
		if target.take_hit(hit) == HitInfo.Outcome.PARRIED:
			a.on_parried(target)
			return


func may_hit(_target: Node3D) -> bool:
	return true


static func _alive(node: Variant) -> bool:
	return is_instance_valid(node) and node.is_alive()
