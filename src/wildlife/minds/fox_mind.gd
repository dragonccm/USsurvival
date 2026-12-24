class_name FoxMind
extends AnimalMind
## Cáo: tò mò lại gần ngó người đi chậm, rồi bất chợt phóng mất.

const PEEK := 9.5 ## m, không tới gần hơn
const STARTLE := 5.5 ## m/s

var _bold := 0.0 ## giây còn dám ngó


func reset() -> void:
	super()
	_bold = randf_range(6.0, 11.0)


func think_calm(step: float) -> void:
	var stranger := a.manager.nearest_threat(a)
	if stranger == null or a.pack.wary > 0.0 or not Combat.PLAYERS == stranger.faction:
		super(step)
		return
	var gap := a.flat_gap(stranger)
	if gap > a.def.sight_range:
		if state == &"sneak":
			go(&"graze")
		think_idle()
		return
	_bold -= step
	var body := stranger as CharacterBody3D
	if _bold <= 0.0 or gap < PEEK * 0.7 or (body and body.velocity.length() > STARTLE and gap < a.def.alert_run):
		_bold = randf_range(6.0, 11.0)
		a.pack.bolt(stranger)
		_think_flee()
		return
	if state != &"sneak":
		go(&"sneak")
		a.view.locomotion(&"low" if randf() < 0.4 else &"idle")
	if gap > PEEK:
		a.motor.go_to(stranger.global_position, a.def.walk_speed * 1.2, PEEK)
	else:
		a.motor.halt()
		a.motor.face(stranger.global_position - a.global_position)
