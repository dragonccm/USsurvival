class_name BurnFx
extends RefCounted
## Lửa bám trên mục tiêu đang cháy. Chỉ là phần nhìn: sát thương do trạng thái "burning" lo.

const MAX_TARGETS := 8
const INTERVAL := 0.07

var _targets: Dictionary[int, float] = {} ## instance id -> giây còn lại; giữ id vì mục tiêu có thể bị giải phóng
var _wait := 0.0
var _flame := ParticleStyle.make(ParticleStyle.Tile.FLAME, Color(1.0, 0.38, 0.06), Vector2(0.62, 0.30), Vector2(0.35, 0.62),
		{"last": Color(0.62, 0.03, 0.04), "frames": 4, "gravity": 2.4, "drag": 1.5, "glow": 1.1, "wind": 0.5})
var _ember := ParticleStyle.make(ParticleStyle.Tile.EMBER, Color(1.0, 0.50, 0.12), Vector2(0.05, 0.01), Vector2(0.6, 1.2),
		{"last": Color(0.8, 0.05, 0.05), "gravity": 1.4, "drag": 1.4, "glow": 1.4, "wind": 0.8})
var _smoke := ParticleStyle.make(ParticleStyle.Tile.SMOKE, Color(0.36, 0.14, 0.14), Vector2(0.18, 0.45), Vector2(0.6, 1.0),
		{"last": Color(0.15, 0.07, 0.20), "frames": 4, "gravity": 1.2, "drag": 1.0, "glow": 0.08, "wind": 1.0})


func attach(target: Node3D, duration: float) -> void:
	var id := target.get_instance_id()
	if _targets.has(id) or _targets.size() < MAX_TARGETS:
		_targets[id] = duration


func count() -> int:
	return _targets.size()


func update(vfx: Vfx, delta: float) -> void:
	if _targets.is_empty():
		return
	_wait -= delta
	var emit := _wait <= 0.0
	if emit:
		_wait = INTERVAL
	for id: int in _targets.keys():
		var target := instance_from_id(id) as Node3D
		if target == null or not target.is_inside_tree() or not target.is_alive() or _targets[id] <= delta:
			_targets.erase(id)
			continue
		_targets[id] -= delta
		if emit:
			var at: Vector3 = target.aim_point()
			vfx.burst(_flame, 1, at + Vector3.DOWN * 0.15, Vector3.UP * 0.5, 0.35, 0.42)
			if randf() < 0.5:
				vfx.burst(_ember, 1, at, Vector3.UP * 0.9, 0.5, 0.35)
			if randf() < 0.16:
				vfx.burst(_smoke, 1, at + Vector3.UP * 0.35, Vector3.UP * 0.7, 0.2, 0.25)
