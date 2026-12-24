class_name CreatureBrain
extends RefCounted
## Máy trạng thái tường minh: mỗi trạng thái một file trong states/. Đổi trạng thái chỉ qua go().

var current: StringName = &""
var _c: Creature
var _states: Dictionary[StringName, CreatureState] = {}
var _state: CreatureState


func _init(creature: Creature) -> void:
	_c = creature


func start(id: StringName) -> void:
	if _states.is_empty():
		_build()
	_state = null
	go(id)


func stop() -> void:
	if _state:
		_state.exit()
	_state = null
	current = &""


func go(id: StringName) -> void:
	if _state:
		_state.exit()
	current = id
	_state = _states[id]
	_state.time = 0.0
	_c.motor.turn_scale = 1.0
	_state.enter()


func think(step: float) -> void:
	_state.think(step)


func tick(delta: float) -> void:
	_state.time += delta
	_state.tick(delta)


func can_flinch() -> bool:
	return _state.can_flinch


func _build() -> void:
	_states = {
		&"arrive": StateArrive.new(_c), &"patrol": StatePatrol.new(_c), &"investigate": StateInvestigate.new(_c),
		&"chase": StateChase.new(_c), &"reposition": StateReposition.new(_c), &"hurt": StateHurt.new(_c),
		&"stagger": StateStagger.new(_c), &"home": StateHome.new(_c), &"dead": StateDead.new(_c),
		&"vanish": StateVanish.new(_c), &"follow": StateFollow.new(_c),
		&"attack": StateShoot.new(_c) if _c.def.style == "ranged" else StateAttack.new(_c),
	}
