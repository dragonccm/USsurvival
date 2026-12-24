class_name BullMind
extends AnimalMind
## Bò rừng: mặc kệ mọi người cho tới khi bị đánh. Khi đó cúi đầu gằm, húc thẳng một đường, trượt thì quay lại húc tiếp.

const WARN := 6.5 ## m: gần quá thì quay lại lừ mắt
const HEAD_START := 0.28 ## clip húc bắt đầu từ lúc đầu đã cúi
const BRACE := 0.85 ## giây gằm ghè trước mỗi cú lao
const CHARGE_LIMIT := 2.6
const GIVE_UP := 38.0
const MEMORY := 22.0
const BODY_ROOM := 0.5 ## m chừa giữa mõm và người khi húc tới nơi

var _angry := 0.0
var _way := Vector3.FORWARD


func reset() -> void:
	super()
	_angry = 0.0


func go(next: StringName) -> void:
	super(next)
	match next:
		&"brace":
			a.motor.halt()
			a.view.locomotion(&"low")
		&"charge":
			_way = _toward(_foe)
			a.view.locomotion()


func on_hurt(attacker: Node3D, _flinched: bool) -> void:
	if attacker:
		provoke(attacker)
		for mate in a.pack.members:
			if mate != a and mate.mind is BullMind and randf() < 0.5:
				(mate.mind as BullMind).provoke(attacker)
	if a.is_staggered():
		go(&"stagger")


func provoke(foe: Node3D) -> void:
	_foe = foe
	_angry = MEMORY
	if state in [&"graze", &"stroll", &"watch"]:
		go(&"brace")


func after_hurt() -> void:
	go(&"brace" if _enraged() else &"graze")


func after_attack() -> void:
	after_hurt()


func think_calm(step: float) -> void:
	_angry -= step
	if _enraged():
		_think_rage()
		return
	if state in [&"brace", &"charge", &"back_off"]:
		_foe = null
		go(&"graze")
	var near := a.manager.nearest_threat(a)
	if near and a.flat_gap(near) < WARN:
		if state != &"watch":
			go(&"watch")
			a.view.locomotion(&"low")
		a.motor.face(near.global_position - a.global_position)
		return
	if state == &"watch" and time < 1.5:
		return
	think_idle()


func fighting() -> Node3D:
	return _foe if _enraged() else null


func tick(delta: float) -> void:
	super(delta)
	if state == &"attack" and _alive(_foe) and a.flat_gap(_foe) < a.def.body_length * 0.5 + BODY_ROOM and a.motor.facing_error(_foe.global_position) < 1.2:
		a.motor.shove(a.motor.forward() * 0.01) # hãm lại, kẻo đà húc đưa cả thân chui qua người
	if state != &"charge" or not _alive(_foe):
		return
	# Đã lao thì chỉ lái được chút ít; đủ gần là hất sừng.
	_way = _way.slerp(_toward(_foe), minf(1.2 * delta, 1.0)).normalized()
	a.motor.go_to(a.global_position + _way * 8.0, a.def.run_speed)
	var lead: float = a.def.attacks[0].hit_time - HEAD_START
	if a.flat_gap(_foe) < a.motor.ground_speed() * lead + 1.7 and a.motor.facing_error(_foe.global_position) < 0.6:
		go(&"attack")


func _begin_attack(_from := 0.0) -> void:
	var momentum := a.motor.forward() * a.motor.ground_speed()
	super(HEAD_START)
	a.motor.shove(momentum)


func _think_rage() -> void:
	match state:
		&"brace":
			a.motor.face(_foe.global_position - a.global_position)
			if time > BRACE and a.motor.facing_error(_foe.global_position) < 0.35:
				# Sát quá thì không lấy đà được: lùi ra trước.
				go(&"charge" if a.flat_gap(_foe) > 4.0 or randf() < 0.4 else &"back_off")
				_goal = a.global_position - _toward(_foe) * 8.0
		&"charge":
			if time > CHARGE_LIMIT or a.motor.stuck > 0:
				go(&"brace")
		&"back_off":
			a.view.locomotion()
			if a.motor.go_to(_goal, a.def.walk_speed * 2.6, 1.0) or time > 2.0:
				go(&"brace")
		_:
			go(&"brace")


func _enraged() -> bool:
	return _angry > 0.0 and _alive(_foe) and a.flat_gap(_foe) < GIVE_UP


func _toward(foe: Node3D) -> Vector3:
	var to := foe.global_position - a.global_position
	to.y = 0.0
	return to.normalized() if to.length() > 0.05 else a.motor.forward()
