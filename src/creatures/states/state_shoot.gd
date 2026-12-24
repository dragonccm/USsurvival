class_name StateShoot
extends CreatureState
## Rút tên, căng cung ngắm, buông. Giơ cung đủ lâu để người chơi đọc được và né.

const LOCK := 0.12 ## giây cuối không đổi hướng ngắm nữa

enum Phase { DRAW, AIM, LOOSE }

var _phase := Phase.DRAW
var _until := 0.0
var _loosed := false


func enter() -> void:
	c.motor.halt()
	_loosed = false
	_phase = Phase.DRAW
	_until = maxf(c.view.play(&"draw", 0.12), 0.3)
	c.view.nock(true)


func exit() -> void:
	c.view.nock(false)
	if _loosed:
		c.cooldown = c.def.attack_cooldown * randf_range(0.85, 1.3)


func think(step: float) -> void:
	if _phase == Phase.LOOSE:
		return
	if not c.senses.track(step):
		c.brain.go(&"chase")
	elif not c.senses.sees_target:
		c.brain.go(&"reposition")
	elif _phase == Phase.DRAW and _gap() < c.def.keep_distance * 0.6 and c.motor.stuck == 0:
		c.brain.go(&"reposition")


func tick(_delta: float) -> void:
	if c.senses.has_target() and not (_phase == Phase.LOOSE and time > _until - LOCK):
		c.motor.face(c.senses.target.global_position - c.global_position)
	if time < _until:
		return
	match _phase:
		Phase.DRAW:
			_phase = Phase.AIM
			c.view.play(&"aim", 0.1)
			_until = time + randf_range(c.def.aim_time.x, c.def.aim_time.y)
		Phase.AIM:
			_phase = Phase.LOOSE
			c.view.play(&"shoot", 0.05)
			_until = time + c.def.hit_time
		Phase.LOOSE:
			if not _loosed:
				_loosed = true
				c.view.nock(false)
				if c.senses.has_target():
					c.manager.arrows.shoot(c, c.view.nock_point(), c.senses.target)
				_until = time + maxf(c.view.clip_length(&"shoot") - c.def.hit_time, 0.2)
			else:
				c.brain.go(&"chase")


func _gap() -> float:
	return c.global_position.distance_to(c.senses.target.global_position)
