class_name HarvestFx
extends RefCounted
## Mảnh vụn, bụi và lá khi chặt cây, đập đá; mượn hạt của Vfx.

var _vfx: Vfx
var _chip := ParticleStyle.make(ParticleStyle.Tile.SPLINTER, Color(0.92, 0.68, 0.38), Vector2(0.13, 0.08), Vector2(0.5, 0.9), {"glow": 0.0, "drag": 0.9})
var _bark := ParticleStyle.make(ParticleStyle.Tile.DIRT, Color(0.30, 0.21, 0.15), Vector2(0.09, 0.05), Vector2(0.4, 0.8), {"glow": 0.0, "drag": 0.9})
var _leaf := ParticleStyle.make(ParticleStyle.Tile.LEAF, Color(0.20, 0.52, 0.16), Vector2(0.17, 0.12), Vector2(1.2, 2.4), {"glow": 0.0, "gravity": -2.2, "drag": 2.2, "wind": 0.8})
var _gold_leaf := ParticleStyle.make(ParticleStyle.Tile.LEAF, Color(0.92, 0.64, 0.10), Vector2(0.17, 0.12), Vector2(1.2, 2.4), {"glow": 0.0, "gravity": -2.0, "drag": 2.2, "wind": 0.8})
var _grit := ParticleStyle.make(ParticleStyle.Tile.DIRT, Color(0.44, 0.52, 0.62), Vector2(0.11, 0.06), Vector2(0.4, 0.8), {"glow": 0.0, "drag": 0.8})
var _spark := ParticleStyle.make(ParticleStyle.Tile.STREAK, HitFx.STEEL, Vector2(0.035, 0.01), Vector2(0.14, 0.32), {"stretch": 0.035, "gravity": -13.0, "drag": 2.2})
var _dust := ParticleStyle.make(ParticleStyle.Tile.SMOKE, Color(0.44, 0.29, 0.16), Vector2(0.35, 1.10), Vector2(0.7, 1.5), {"last": Color(0.26, 0.20, 0.16), "frames": 4, "glow": 0.0, "gravity": 0.25, "drag": 2.6, "wind": 0.4})
var _puff := ParticleStyle.make(ParticleStyle.Tile.SMOKE, Color(0.42, 0.44, 0.58), Vector2(0.16, 0.42), Vector2(0.35, 0.7), {"frames": 4, "glow": 0.0, "gravity": 0.2, "drag": 3.5, "wind": 0.4})
var _mote := ParticleStyle.make(ParticleStyle.Tile.EMBER, Color(1.0, 0.82, 0.38), Vector2(0.09, 0.015), Vector2(0.9, 1.9), {"gravity": 1.3, "drag": 1.6, "wind": 0.5})


func _init(vfx: Vfx) -> void:
	_vfx = vfx


## Một nhát trúng: mảnh bay ngược về phía người chém.
func blow(kind: HarvestRules.Kind, at: Vector3, back: Vector3) -> void:
	var push := back * 2.2 + Vector3.UP * 2.0
	if kind == HarvestRules.Kind.ROCK:
		_vfx.burst(_spark, 10, at, push, 3.4)
		_vfx.burst(_grit, 9, at, push, 2.4, 0.1)
		_vfx.burst(_puff, 2, at, back * 0.4, 0.6, 0.1)
		return
	_vfx.burst(_chip, 10, at, push, 2.2, 0.06)
	_vfx.burst(_bark, 5, at, push * 0.8, 2.0, 0.08)


## Lá rụng từ tán xuống quanh người chém.
func shed(id: StringName, crown: Vector3, spread: float, count: int) -> void:
	_vfx.burst(_gold_leaf if id == &"birch" else _leaf, count, crown, Vector3.DOWN * 0.4, 0.9, spread)


## Cả thân cây đập xuống đất.
func slam(from: Vector3, to: Vector3, ground: Callable, id: StringName) -> void:
	var steps := clampi(ceili(from.distance_to(to) / 1.3), 2, 12)
	for i in steps + 1:
		var at := from.lerp(to, float(i) / steps)
		at.y = ground.call(at.x, at.z) + 0.25
		_vfx.burst(_dust, 3, at, Vector3.UP * 0.8, 3.2, 0.5)
		if i * 3 > steps: # nửa trên mới có tán
			_vfx.burst(_gold_leaf if id == &"birch" else _leaf, 5, at + Vector3.UP * 0.5, Vector3.UP * 1.6, 2.4, 0.8)


func crumble(at: Vector3, size: float) -> void:
	_vfx.burst(_grit, 20, at, Vector3.UP * 2.6, 3.2, size * 0.5)
	_vfx.burst(_dust, 6, at, Vector3.UP * 0.5, 1.4, size * 0.5)


func splinter(at: Vector3, size: float) -> void:
	_vfx.burst(_chip, 14, at, Vector3.UP * 2.4, 2.4, size)
	_vfx.burst(_bark, 8, at, Vector3.UP * 2.0, 2.2, size)
	_vfx.burst(_dust, 4, at, Vector3.UP * 0.4, 1.2, size)


## Đốm sáng bay lên khi thân cây tan ra.
func release(at: Vector3, count: int, spread: float) -> void:
	_vfx.burst(_mote, count, at, Vector3.UP * 0.7, 0.8, spread)
