class_name SpellCaster
extends Node
## Niệm phép theo SpellDef: trừ Aether lúc bấm, bật ra sau cast_time, hoàn lại nếu bị ngắt trước đó.
## Không đụng camera hay phím bấm nên chạy được cho người chơi ở máy khác.

signal cast_started(spell: SpellDef)

const DEFAULT_SLOTS: Array[SpellDef] = [
	preload("res://data/spells/chain_lightning.tres"),
	preload("res://data/spells/fireball.tres"),
	preload("res://data/spells/ward.tres"),
	preload("res://data/spells/summon_wolf.tres"),
]
const BEHAVIORS := {
	&"chain_lightning": preload("res://src/magic/spells/chain_lightning_spell.gd"),
	&"projectile": preload("res://src/magic/spells/projectile_spell.gd"),
	&"ward": preload("res://src/magic/spells/ward_spell.gd"),
	&"summon": preload("res://src/magic/spells/summon_spell.gd"),
	&"gungnir": preload("res://src/magic/spells/gungnir_spell.gd"),
	&"fimbulvetr": preload("res://src/magic/spells/fimbulvetr_spell.gd"),
}
## Phép chỉ học được trong saga: vào ô 5 và 6 theo thứ tự học.
const LEARNABLE: Array[SpellDef] = [
	preload("res://data/spells/gungnir.tres"),
	preload("res://data/spells/fimbulvetr.tres"),
]
const NO_AETHER := "Không đủ Aether"

var slots: Array[SpellDef] = DEFAULT_SLOTS.duplicate()
var creatures: Node3D ## Creatures; Main gán. Chưa có thì phép triệu hồi từ chối
var world: Node ## World; Main gán. Chỉ hỏi rain() để biết mục tiêu có bị mưa ướt không
var player: Node3D ## Player, hoặc vật giả có cùng giao diện trong test
var vfx: Vfx

var _behaviors: Array[SpellBehavior] = []
var _unlearned: Dictionary[StringName, SpellBehavior] = {} ## dựng sẵn lúc nạp để lúc học không khựng
var _cooldowns: PackedFloat32Array
var _casting := -1
var _cast_left := 0.0
var _view: CastView


func setup(p_player: Node3D) -> void:
	player = p_player
	vfx = Vfx.of(player)
	for spell in slots:
		_behaviors.append(_make(spell))
	for spell in LEARNABLE:
		_unlearned[spell.id] = _make(spell)
	_cooldowns.resize(slots.size())
	_view = CastView.new(self)
	add_child(_view)
	add_child(WardView.new(self))
	var trail := AxeTrail.new(player, vfx)
	add_child(trail)
	trail.warm()


## Học một phép mới: vào ô kế tiếp, ghi vào state để lưu. Học lại phép đã biết thì không có gì xảy ra.
func learn(id: StringName) -> void:
	_recall()
	if id in player.state.learned or not _unlearned.has(id):
		return
	player.state.learned.append(id)
	_recall()
	Events.spell_learned.emit(slots[-1])


## Đưa các phép state đã học vào ô. state có thể bị thay sau setup() (nạp file lưu) nên hỏi lại mỗi tick; thường chỉ là một phép so số.
func _recall() -> void:
	var learned: Array[StringName] = player.state.learned
	if learned.size() <= slots.size() - DEFAULT_SLOTS.size():
		return
	for id in learned:
		if _unlearned.has(id):
			slots.append(_unlearned[id].spell)
			_behaviors.append(_unlearned[id])
			_unlearned.erase(id)
	_cooldowns.resize(slots.size())


func _make(spell: SpellDef) -> SpellBehavior:
	var behavior: SpellBehavior = BEHAVIORS[spell.behavior].new()
	behavior.setup(self, spell)
	return behavior


func try_cast(slot: int) -> bool:
	if slot < 0 or slot >= slots.size() or is_casting() or _cooldowns[slot] > 0.0 or not player.is_alive():
		return false
	var spell := slots[slot]
	var reason := _behaviors[slot].refusal()
	if reason == "" and not player.state.try_spend_aether(spell.aether_cost):
		reason = NO_AETHER
	if reason != "":
		_notify(reason)
		return false
	_casting = slot
	_cast_left = spell.cast_time
	_view.begin(spell)
	cast_started.emit(spell)
	return true


func tick(delta: float) -> void:
	_recall()
	for i in _cooldowns.size():
		_cooldowns[i] = maxf(_cooldowns[i] - delta, 0.0)
	if not is_casting():
		return
	_cast_left -= delta
	if _cast_left <= 0.0:
		_release()


func is_casting() -> bool:
	return _casting >= 0


## 0 = vừa bấm, 1 = sắp bật ra.
func cast_progress() -> float:
	if not is_casting():
		return 1.0
	return clampf(1.0 - _cast_left / maxf(slots[_casting].cast_time, 0.001), 0.0, 1.0)


func cooldown_left(slot: int) -> float:
	return _cooldowns[slot] if slot >= 0 and slot < _cooldowns.size() else 0.0


func interrupt() -> void:
	if is_casting():
		_give_up()


func _release() -> void:
	var slot := _casting
	if not _behaviors[slot].release():
		_notify("Phép tan vào hư không")
		_give_up()
		return
	_casting = -1
	_cooldowns[slot] = slots[slot].cooldown
	_view.finish(true)
	Events.spell_cast.emit(player, slots[slot])


func _give_up() -> void:
	var state: PlayerState = player.state
	state.aether = minf(state.aether + slots[_casting].aether_cost, state.max_aether())
	_casting = -1
	_view.finish(false)


func _notify(text: String) -> void:
	# Chỉ máy của chính người niệm mới hiện chữ.
	if player.get(&"is_local"):
		Events.notice.emit(text)
