class_name DamageNumbers
extends Control
## Con số bay lên chỗ kẻ địch trúng đòn. Số ô cố định, vẽ chung một lượt nên đánh cả bầy cũng rẻ.

const POOL := 20
const LIFE := 0.85
const RISE := 0.75 ## mét
const VIEW_RANGE := 45.0
const SCATTER := 0.28

class Entry:
	var left := 0.0
	var at := Vector3.ZERO
	var text := ""
	var color := Color.WHITE
	var font_size := 24

var player: Player

var _entries: Array[Entry] = []
var _next := 0
var _drawn := false


func _ready() -> void:
	for i in POOL:
		_entries.append(Entry.new())
	Events.combat_hit.connect(_on_combat_hit)


func _process(delta: float) -> void:
	var alive := false
	for entry in _entries:
		entry.left = maxf(entry.left - delta, 0.0)
		alive = alive or entry.left > 0.0
	if alive or _drawn:
		_drawn = alive
		queue_redraw()


func _draw() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	for entry in _entries:
		if entry.left <= 0.0:
			continue
		var age := 1.0 - entry.left / LIFE
		var at := entry.at + Vector3.UP * RISE * (1.0 - (1.0 - age) ** 2)
		if camera.is_position_behind(at):
			continue
		var fade := 1.0 - smoothstep(0.55, 1.0, age)
		var pop := lerpf(1.3, 1.0, smoothstep(0.0, 0.15, age))
		NorseStyle.draw_centered(self, camera.unproject_position(at), entry.text, roundi(entry.font_size * pop),
			Color(entry.color, fade), 6, Color(NorseStyle.SHADOW, 0.8 * fade))


func _on_combat_hit(at: Vector3, outcome: int, amount: float, target: Node3D) -> void:
	# Máu của mình đã có viền đỏ và thanh máu; số chỉ dành cho kẻ khác.
	if target == player or outcome == HitInfo.Outcome.IGNORED or roundi(amount) <= 0:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_to(at) > VIEW_RANGE:
		return
	var entry := _entries[_next]
	_next = (_next + 1) % POOL
	var heavy := outcome == HitInfo.Outcome.KILLED or _is_staggered(target)
	entry.left = LIFE
	entry.at = at + Vector3(randf_range(-SCATTER, SCATTER), 0.35, randf_range(-SCATTER, SCATTER))
	entry.text = str(roundi(amount))
	entry.color = NorseStyle.GOLD_BRIGHT if heavy else NorseStyle.BONE
	if outcome == HitInfo.Outcome.BLOCKED:
		entry.color = NorseStyle.BONE.darkened(0.35)
	entry.font_size = 32 if heavy else 24


static func _is_staggered(target: Node3D) -> bool:
	return is_instance_valid(target) and target.has_method(&"is_staggered") and target.is_staggered()
