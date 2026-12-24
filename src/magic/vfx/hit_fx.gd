class_name HitFx
extends Node
## Tia lửa, mảnh vụn và chớp cho mọi cú trúng, nghe từ Events.combat_hit. Không có máu.

const BIG_HIT := 30.0 ## sát thương từ mức này thì bụi bay nhiều gấp đôi

const STEEL := Color(1.0, 0.72, 0.32)
const PARRY := Color(1.0, 0.78, 0.30)
const DUST := Color(0.50, 0.36, 0.22)
const WARD := Color(0.36, 0.76, 1.0)
const SOUL := Color(0.10, 0.82, 0.66)
const T := ParticleStyle.Tile

var _vfx: Vfx
var _spark := ParticleStyle.make(T.STREAK, STEEL, Vector2(0.045, 0.01), Vector2(0.18, 0.42),
		{"last": Color(0.9, 0.16, 0.04), "stretch": 0.04, "gravity": -13.0, "drag": 2.2, "glow": 1.4})
var _parry_spark := ParticleStyle.make(T.STREAK, PARRY, Vector2(0.07, 0.015), Vector2(0.3, 0.75),
		{"last": Color(1.0, 0.25, 0.04), "stretch": 0.05, "gravity": -12.0, "drag": 1.8, "glow": 1.6})
var _star := ParticleStyle.make(T.STAR, PARRY, Vector2(1.9, 0.4), Vector2(0.16, 0.20), {"gravity": 0.0, "glow": 1.6})
var _ring := ParticleStyle.make(T.RING, PARRY, Vector2(0.35, 2.3), Vector2(0.26, 0.30), {"last": Color(1.0, 0.35, 0.05), "gravity": 0.0, "glow": 1.4})
var _halo := ParticleStyle.make(T.GLOW, Color(1.0, 0.50, 0.10), Vector2(0.9, 2.2), Vector2(0.14, 0.20), {"gravity": 0.0, "glow": 0.9})
var _rune := ParticleStyle.make(T.RUNE, PARRY, Vector2(0.30, 0.16), Vector2(0.5, 1.0), {"last": Color(1.0, 0.3, 0.05), "frames": 8, "gravity": 1.0, "drag": 2.6, "glow": 1.4})
var _small_star := ParticleStyle.make(T.STAR, Color(1.0, 0.86, 0.58), Vector2(0.70, 0.12), Vector2(0.09, 0.13), {"gravity": 0.0, "glow": 1.4})
var _small_ring := ParticleStyle.make(T.RING, STEEL, Vector2(0.18, 0.95), Vector2(0.16, 0.20), {"gravity": 0.0, "glow": 1.1})
var _cut := ParticleStyle.make(T.STREAK, STEEL, Vector2(0.16, 0.03), Vector2(0.10, 0.15), {"stretch": 0.13, "gravity": 0.0, "drag": 9.0, "glow": 1.7})
var _splinter := ParticleStyle.make(T.SPLINTER, Color(0.62, 0.40, 0.18), Vector2(0.12, 0.07), Vector2(0.4, 0.7), {"glow": 0.0, "drag": 1.4})
var _rune_chip := ParticleStyle.make(T.CHIP, WARD, Vector2(0.13, 0.03), Vector2(0.25, 0.55), {"last": SpellFx.VIOLET, "drag": 2.0, "glow": 1.2})
var _dust := ParticleStyle.make(T.SMOKE, DUST, Vector2(0.14, 0.36), Vector2(0.3, 0.55),
		{"last": Color(0.30, 0.18, 0.20), "frames": 4, "glow": 0.0, "gravity": -0.6, "drag": 4.0, "wind": 0.5})
var _chunk := ParticleStyle.make(T.DIRT, Color(0.56, 0.42, 0.28), Vector2(0.08, 0.04), Vector2(0.35, 0.6), {"glow": 0.0, "drag": 1.0})
var _soul := ParticleStyle.make(T.EMBER, SOUL, Vector2(0.08, 0.01), Vector2(0.9, 1.8),
		{"last": SpellFx.VIOLET, "gravity": 1.6, "drag": 1.8, "wind": 0.6, "glow": 1.4})
var _soul_wisp := ParticleStyle.make(T.WISP, SOUL, Vector2(0.6, 1.25), Vector2(0.6, 1.1),
		{"last": SpellFx.VIOLET, "frames": 4, "gravity": 1.8, "drag": 1.6, "glow": 1.0, "wind": 0.4})


func _init(vfx: Vfx) -> void:
	_vfx = vfx


func _ready() -> void:
	Events.combat_hit.connect(_on_hit)


func _on_hit(at: Vector3, outcome: int, amount: float, target: Node3D) -> void:
	match outcome:
		HitInfo.Outcome.PARRIED:
			_vfx.burst(_halo, 1, at)
			_vfx.burst(_star, 1, at)
			_vfx.burst(_ring, 1, at)
			_vfx.burst(_parry_spark, 34, at, Vector3.UP * 1.5, 8.0)
			_vfx.burst(_rune, 6, at, Vector3.UP * 0.8, 3.4)
			_vfx.lights.flash(at, PARRY, 6.0, 7.5, 0.28, VfxLights.Priority.BLAST)
		HitInfo.Outcome.BLOCKED when _is_warded(target):
			_vfx.burst(_rune_chip, 14, at, Vector3.UP, 3.6)
			_vfx.burst(_small_ring_of(WARD), 1, at)
			_vfx.lights.flash(at, WARD, 2.5, 5.0, 0.2, VfxLights.Priority.SPARK)
		HitInfo.Outcome.BLOCKED:
			_vfx.burst(_small_star, 1, at)
			_vfx.burst(_spark, 12, at, Vector3.UP, 4.2)
			_vfx.burst(_splinter, 7, at, Vector3.UP * 1.5, 2.4)
			_vfx.burst(_dust, 2, at, Vector3.ZERO, 0.8)
		HitInfo.Outcome.HURT:
			_impact(at, 2 if amount >= BIG_HIT else 1)
		HitInfo.Outcome.KILLED:
			_impact(at, 2)
			_vfx.burst(_star, 1, at)
			_vfx.burst(_soul, 24, at, Vector3.UP * 0.9, 1.6, 0.4)
			_vfx.burst(_soul_wisp, 4, at + Vector3.UP * 0.2, Vector3.UP * 0.9, 0.5, 0.35)
			_vfx.lights.flash(at, SOUL, 2.6, 6.0, 0.7, VfxLights.Priority.TRAIL)


func _impact(at: Vector3, many: int) -> void:
	_vfx.burst(_small_star, 1, at)
	_vfx.burst(_dust, 2 * many, at, Vector3.UP * 0.4, 1.4, 0.1)
	_vfx.burst(_chunk, 6 * many, at, Vector3.UP * 1.8, 2.6)
	if _vfx.clock > _vfx.blade_until:
		_vfx.burst(_spark, 6 * many, at, Vector3.UP, 4.2)
		return
	# Rìu bổ vào: vệt cắt và tia lửa văng theo chiều lưỡi quét.
	var heavy := _vfx.blade_heavy
	_cut.color = _vfx.blade_color
	_vfx.burst(_cut, 2 if heavy else 1, at - _vfx.blade * 0.35, _vfx.blade * 11.0, 0.8)
	_vfx.burst(_spark, 18 if heavy else 11, at, _vfx.blade * 5.0 + Vector3.UP, 3.4)
	_vfx.burst(_small_ring_of(_vfx.blade_color), 1, at)
	if heavy:
		_vfx.burst(_halo, 1, at)
		_vfx.lights.flash(at, _vfx.blade_color, 3.0, 5.0, 0.18, VfxLights.Priority.SPARK)


func _small_ring_of(color: Color) -> ParticleStyle:
	_small_ring.color = color
	return _small_ring


func _is_warded(target: Node3D) -> bool:
	var state := target.get(&"state") as PlayerState
	return state != null and state.ward > 0.0
