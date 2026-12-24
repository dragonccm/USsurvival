class_name DamageVignette
extends Control
## Viền đỏ quanh màn hình khi mất máu, và mạch đập rất nhẹ khi sắp gục.

const FADE_RATE := 2.4
const LOW_HEALTH := 0.3
const HURT_COLOR := Color(0.42, 0.03, 0.02)
const WARD_COLOR := Color(0.2, 0.55, 0.7)

var player: Player

var _hurt := 0.0
var _tone := HURT_COLOR
var _time := 0.0
var _shown := 0.0
var _edge := GradientTexture2D.new()


func _ready() -> void:
	_edge.gradient = Gradient.new()
	_edge.gradient.set_color(0, Color(1, 1, 1, 0))
	_edge.gradient.set_color(1, Color.WHITE)
	_edge.gradient.set_offset(0, 0.55)
	_edge.fill = GradientTexture2D.FILL_RADIAL
	_edge.fill_from = Vector2(0.5, 0.5)
	_edge.fill_to = Vector2(1.02, 0.95)
	_edge.width = 256
	_edge.height = 144
	Events.combat_hit.connect(_on_combat_hit)


func _process(delta: float) -> void:
	if player == null:
		return
	_time += delta
	_hurt = maxf(_hurt - _hurt * FADE_RATE * delta - 0.03 * delta, 0.0)
	var low := 0.0
	if player.is_alive():
		low = 1.0 - smoothstep(0.0, LOW_HEALTH, player.state.health / player.state.max_health())
		if low > 0.0 and _hurt < 0.1:
			_tone = HURT_COLOR
	var strength := maxf(_hurt, low * (0.42 + 0.1 * sin(_time * 5.0)))
	if not is_equal_approx(strength, _shown):
		_shown = strength
		queue_redraw()


func _draw() -> void:
	if _shown > 0.0:
		draw_texture_rect(_edge, Rect2(Vector2.ZERO, size), false, Color(_tone, _shown))


func _on_combat_hit(_at: Vector3, outcome: int, amount: float, target: Node3D) -> void:
	if target != player or outcome == HitInfo.Outcome.PARRIED:
		return
	if amount > 0.0:
		_tone = HURT_COLOR
		_hurt = maxf(_hurt, clampf(0.35 + 1.6 * amount / player.state.max_health(), 0.0, 0.85))
	elif not player.is_blocking(): # khiên rune vừa đỡ hộ
		_tone = WARD_COLOR
		_hurt = maxf(_hurt, 0.35)
