class_name AmbientLife
extends Node3D
## Sự sống nền không có xương: quạ lượn, mòng biển, chim đậu dưới đất, bướm. Không va chạm, không đánh được.

const RAVEN_DRIFT := 6.0 ## m/s, tâm đàn quạ trôi theo người chơi
const RAVEN_OFFSET := 26.0
const NOISE_RANGE := 34.0
const SEA_LOOK := 55.0
const RAVEN_TINTS: Array[Color] = [Color(1, 1, 1)]
const SONG_TINTS: Array[Color] = [Color(1.0, 0.42, 0.30), Color(0.42, 0.70, 1.0), Color(1.0, 0.86, 0.35), Color(0.80, 0.66, 0.52)]

var focus: Node3D
var ravens := BirdFlock.new()
var gulls := BirdFlock.new()
var songbirds := GroundBirds.new()
var crows := GroundBirds.new()
var butterflies := Butterflies.new()
var frame_usec := 0

var _world: Node
var _state: WorldState
var _ground: GroundMap
var _raven_angle := 0.6
var _raven_at := Vector3.INF
var _look_wait := 0.0


func setup(world: Node, state: WorldState, ground: GroundMap) -> void:
	_world = world
	_state = state
	_ground = ground
	for part: Node3D in [ravens, gulls, songbirds, crows, butterflies]:
		add_child(part)
	var ink := Color(0.035, 0.037, 0.055)
	var sheen := Color(0.075, 0.085, 0.14)
	ravens.build(BirdMesh.bird(0.34, 0.68, ink, sheen, ink, Color(0.09, 0.09, 0.10)), 16, Vector2(5.0, 17.0), 9.0, 8.5, 0.62, 0.42, state.world_seed)
	gulls.build(BirdMesh.bird(0.32, 0.78, Color(0.86, 0.88, 0.90), Color(0.62, 0.67, 0.73), Color(0.09, 0.09, 0.11), Color(0.95, 0.62, 0.12)), 11, Vector2(6.0, 22.0), 8.0, 6.5, 0.7, 0.30, state.world_seed + 1)
	gulls.wanted = 0.0
	gulls.presence = 0.0
	songbirds.build(BirdMesh.bird(0.12, 0.17, Color(0.88, 0.86, 0.84), Color(0.42, 0.38, 0.38), Color(0.16, 0.15, 0.18), Color(0.15, 0.12, 0.10)), 3, 7, SONG_TINTS, 22.0, ground)
	crows.build(BirdMesh.bird(0.27, 0.44, ink * 1.4, sheen * 1.2, ink, Color(0.10, 0.10, 0.11)), 1, 5, RAVEN_TINTS, 26.0, ground)
	butterflies.build(ground)
	Events.spell_cast.connect(func(caster: Node3D, _spell: SpellDef) -> void: _alarm(caster.global_position))
	Events.combat_hit.connect(func(at: Vector3, _o: int, _a: float, _t: Node3D) -> void: _alarm(at))


func _process(delta: float) -> void:
	if not is_instance_valid(focus) or _state == null or focus.process_mode == Node.PROCESS_MODE_DISABLED:
		return
	var start := Time.get_ticks_usec()
	var eye := focus.global_position
	var night := _state.night_amount()
	var rain: float = _world.rain() if _world.has_method(&"rain") else 0.0
	_lead_ravens(delta, eye)
	_look_wait -= delta
	if _look_wait <= 0.0:
		_look_wait = 1.5
		_seek_shore(eye, night)
	ravens.advance(delta)
	gulls.advance(delta)
	songbirds.advance(delta, focus, night < 0.5 and rain < 0.5)
	crows.advance(delta, focus, true)
	butterflies.advance(delta, eye, (1.0 - smoothstep(0.1, 0.6, night)) * (1.0 - smoothstep(0.1, 0.5, rain)))
	frame_usec = Time.get_ticks_usec() - start


func _alarm(at: Vector3) -> void:
	songbirds.startle_near(at, NOISE_RANGE * 0.6)
	crows.startle_near(at, NOISE_RANGE * 0.6)
	if Vector2(at.x - ravens.global_position.x, at.z - ravens.global_position.z).length() < NOISE_RANGE:
		ravens.startle()


## Tâm đàn quạ trôi lững lờ quanh người chơi, luôn cao hơn ngọn cây.
func _lead_ravens(delta: float, eye: Vector3) -> void:
	_raven_angle += delta * 0.02
	var goal := eye + Vector3.FORWARD.rotated(Vector3.UP, _raven_angle) * RAVEN_OFFSET
	goal.y = maxf(_ground.height(goal.x, goal.z), 0.0) + 13.0
	if _raven_at == Vector3.INF or _raven_at.distance_to(goal) > 120.0:
		_raven_at = goal
	_raven_at = _raven_at.move_toward(goal, RAVEN_DRIFT * delta)
	ravens.global_position = _raven_at


func _seek_shore(eye: Vector3, night: float) -> void:
	if gulls.presence > 0.0 and gulls.global_position.distance_to(eye) < SEA_LOOK * 2.2 and night < 0.7:
		gulls.wanted = 1.0
		return
	gulls.wanted = 0.0
	if gulls.presence > 0.0 or night > 0.6:
		return
	for i in 10:
		var p := eye + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 10.0) * SEA_LOOK
		if _ground.height(p.x, p.z) < -0.4:
			gulls.global_position = Vector3(p.x, 6.0, p.z)
			gulls.wanted = 1.0
			return
