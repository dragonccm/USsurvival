class_name WolfMind
extends AnimalMind
## Sói rừng: ban ngày né người, ban đêm đi săn. Vây quanh con mồi rồi lần lượt lao vào cắn, cắn xong lại lùi ra.

const RING := 6.0 ## bán kính vòng vây
const POUNCE := 3.6 ## m: từ đây thì thu mình rồi lao
const PREY_BITE := 1.9 ## đang rượt thú thì cắn luôn, không lấy đà
const FEAR := 0.3 ## phần máu còn lại thì bỏ chạy
const REST := Vector2(1.6, 3.0) ## giây giữa hai con cắn
const FEAST := 14.0

var _side := 1.0


func reset() -> void:
	super()
	_side = 1.0 if randf() < 0.5 else -1.0


func rest_clip() -> StringName:
	return ([&"idle", &"idle_2", &"low"] as Array[StringName]).pick_random()


func on_hurt(attacker: Node3D, flinched: bool) -> void:
	if attacker:
		if a.vitals.health_ratio() < FEAR or (a.pack.started > 1 and a.pack.members.size() == 1):
			a.pack.bolt(attacker)
		elif a.pack.mood != AnimalPack.Mood.FLEE:
			a.manager.set_quarry(a.pack, attacker, true)
	if a.is_staggered():
		go(&"stagger")
	elif flinched and state != &"attack":
		go(&"hurt")


func go(next: StringName) -> void:
	if state == &"attack" and next != &"attack":
		_release()
	super(next)


func after_hurt() -> void:
	_release()
	go(&"hunt" if a.pack.mood == AnimalPack.Mood.HUNT else &"flee" if a.pack.mood == AnimalPack.Mood.FLEE else &"graze")


func after_attack() -> void:
	go(&"hunt")


func think_calm(step: float) -> void:
	if a.pack.mood == AnimalPack.Mood.HUNT:
		_hunt()
	elif state == &"feast":
		_feast()
	elif state == &"hunt":
		go(&"stroll")
	elif a.pack.wary <= 0.0 and a.manager.hunt.is_hunting_hour(a.pack):
		if state == &"watch":
			go(&"graze")
		think_idle() # đêm là của sói: không né ai, PackHunt sẽ chọn mồi
	else:
		super(step)


## Con mồi vừa gục: cả bầy tới ăn.
func feast_at(at: Vector3) -> void:
	_goal = at
	go(&"feast")


func _feast() -> void:
	var stranger := a.manager.nearest_threat(a)
	if time > FEAST or (stranger and a.flat_gap(stranger) < 7.0):
		go(&"stroll")
	elif a.motor.go_to(_goal, a.def.walk_speed * 2.0, 1.5):
		a.motor.face(_goal - a.global_position)
		a.view.locomotion(&"eat")


func _hunt() -> void:
	var prey := a.pack.quarry
	if not _alive(prey):
		return
	if state != &"hunt":
		go(&"hunt")
		a.view.locomotion(&"low")
	var gap := a.flat_gap(prey)
	if prey is Animal and (prey as Animal).def.temper == "herd":
		_run_down(prey, gap)
		return
	if a.pack.biter == a:
		if gap <= POUNCE and a.motor.facing_error(prey.global_position) < 0.7:
			strike_at(prey)
		else:
			a.motor.go_to(prey.global_position, a.def.run_speed * 0.85, POUNCE * 0.7)
			if time > 6.0: # không tới được thì nhường con khác
				_release()
				time = 0.0
		return
	if gap < RING + 2.5 and cooldown <= 0.0 and a.pack.biter == null and a.pack.bite_wait <= 0.0:
		a.pack.biter = a
		time = 0.0
		return
	_circle(prey, gap)


func _run_down(prey: Node3D, gap: float) -> void:
	if gap < PREY_BITE and cooldown <= 0.0:
		_foe = prey
		go(&"attack")
		_begin_attack(a.def.attacks[0].hit_time - 0.12)
	else:
		a.motor.go_to(prey.global_position + (prey as Animal).velocity * 0.4, a.def.run_speed * _stride)


## Mỗi con giữ một góc trên vòng vây và đi vòng quanh, mặt hướng theo đường đi như sói thật.
func _circle(prey: Node3D, gap: float) -> void:
	var out := a.global_position - prey.global_position
	out.y = 0.0
	if out.length() < 0.1:
		out = Vector3.RIGHT
	if a.motor.stuck > 0:
		_side = -_side
	var spread := _side * 0.55
	for mate in a.pack.members:
		if mate != a:
			var other := mate.global_position - prey.global_position
			var angle := Vector2(out.x, out.z).angle_to(Vector2(other.x, other.z))
			if absf(angle) < 0.9: # dồn cục thì đi ra xa nhau
				spread = 0.7 * signf(angle) if angle != 0.0 else spread
	var goal := prey.global_position + out.normalized().rotated(Vector3.UP, spread) * RING
	a.motor.go_to(goal, a.def.run_speed if gap > RING + 5.0 else a.def.walk_speed * 2.3, 0.5)


## Sói đang săn người hay hươu thì không cắn nhầm bò đứng cạnh.
func may_hit(target: Node3D) -> bool:
	return target == a.pack.quarry or target == _foe or not Wild.is_animal(target)


func _release() -> void:
	if a.pack and a.pack.biter == a:
		a.pack.biter = null
		a.pack.bite_wait = randf_range(REST.x, REST.y)
