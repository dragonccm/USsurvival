class_name Crosshair
extends Control
## Tâm ngắm: chỉ hiện khi đang niệm phép hoặc giơ khiên, rồi tan đi. Loé vòng sáng khi đỡ chuẩn.

const LINGER := 1.2
const FADE := 6.0
const PARRY_TIME := 0.6
const PARRY_COLOR := Color(1.0, 0.9, 0.62)

var player: Player

var _hold := 0.0
var _alpha := 0.0
var _parry := 0.0


func _ready() -> void:
	Events.combat_hit.connect(_on_combat_hit)


func _process(delta: float) -> void:
	if player == null:
		return
	if player.is_alive() and (player.is_blocking() or player.caster.is_casting()):
		_hold = LINGER
	_hold -= delta
	var alpha := move_toward(_alpha, 1.0 if _hold > 0.0 else 0.0, FADE * delta)
	if alpha != _alpha or _parry > 0.0:
		_alpha = alpha
		_parry = maxf(_parry - delta, 0.0)
		queue_redraw()


func _draw() -> void:
	var tone := Color(NorseStyle.BONE, 0.85 * _alpha)
	var ink := Color(0, 0, 0, 0.5 * _alpha)
	if _alpha > 0.0:
		for i in 4:
			var ray := Vector2.from_angle(PI / 2.0 * i)
			draw_line(ray * 7.0, ray * 15.0, ink, 4.0)
			draw_line(ray * 8.0, ray * 14.0, tone, 2.0)
		draw_circle(Vector2.ZERO, 2.6, ink)
		draw_circle(Vector2.ZERO, 1.6, tone)
	if _parry > 0.0:
		var age := 1.0 - _parry / PARRY_TIME
		var glow := Color(PARRY_COLOR, 1.0 - smoothstep(0.35, 1.0, age))
		var radius := lerpf(18.0, 92.0, 1.0 - (1.0 - age) ** 3)
		draw_arc(Vector2.ZERO, radius, 0, TAU, 64, glow, lerpf(9.0, 1.5, age), true)
		for i in 8:
			var ray := Vector2.from_angle(TAU * i / 8.0 + 0.2)
			draw_line(ray * radius * 1.06, ray * radius * (1.22 if i % 2 else 1.4), glow, 3.5, true)
		NorseStyle.draw_centered(self, Vector2(0, -118), "Đỡ chuẩn", 32, glow, 5, Color(NorseStyle.SHADOW, glow.a))


func _on_combat_hit(_at: Vector3, outcome: int, _amount: float, target: Node3D) -> void:
	if target == player and outcome == HitInfo.Outcome.PARRIED:
		_parry = PARRY_TIME
