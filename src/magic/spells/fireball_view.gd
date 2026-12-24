class_name FireballView
extends Node3D
## Phần nhìn của quả cầu lửa: lõi nham thạch, đuôi lửa, tàn và khói rải theo quãng đường.

const RADIUS := 0.27
const TRAIL_STEP := 0.28 ## m giữa hai lần rải hạt, để dày đều dù FPS thấp

var _vfx: Vfx
var _core := MeshInstance3D.new()
var _light: VfxLight
var _last := Vector3.ZERO
var _flame := ParticleStyle.make(ParticleStyle.Tile.FLAME, Color(1.0, 0.42, 0.07), Vector2(0.72, 0.25), Vector2(0.18, 0.40),
		{"last": Color(0.70, 0.04, 0.04), "frames": 4, "gravity": 1.5, "drag": 3.0, "glow": 1.1})
var _tail := ParticleStyle.make(ParticleStyle.Tile.GLOW, Color(1.0, 0.22, 0.03), Vector2(0.85, 0.25), Vector2(0.20, 0.34), {"gravity": 0.0, "glow": 0.8})
var _ember := ParticleStyle.make(ParticleStyle.Tile.EMBER, Color(1.0, 0.52, 0.12), Vector2(0.075, 0.015), Vector2(0.5, 1.1),
		{"last": Color(0.8, 0.05, 0.05), "gravity": -3.0, "drag": 1.8, "wind": 0.8, "glow": 1.4})
var _streak := ParticleStyle.make(ParticleStyle.Tile.STREAK, Color(1.0, 0.62, 0.22), Vector2(0.05, 0.01), Vector2(0.15, 0.35),
		{"last": Color(0.9, 0.12, 0.03), "stretch": 0.05, "gravity": -5.0, "drag": 2.0, "glow": 1.5})
var _smoke := ParticleStyle.make(ParticleStyle.Tile.SMOKE, Color(0.40, 0.14, 0.12), Vector2(0.20, 0.48), Vector2(0.4, 0.8),
		{"last": Color(0.15, 0.07, 0.20), "frames": 4, "gravity": 0.8, "drag": 2.0, "glow": 0.1, "wind": 1.0})


func _init(vfx: Vfx) -> void:
	_vfx = vfx
	_core.mesh = Vfx.fire_ball_mesh()
	_core.material_override = vfx.material(&"fire")
	_core.scale = Vector3.ONE * RADIUS
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_core)
	_core.set_instance_shader_parameter(&"tail", 2.4)
	visible = false


## Godot bật lại _process khi node vào cây nên phải tắt ở đây chứ không phải trong _init.
func _ready() -> void:
	set_process(false)


func ignite(color: Color) -> void:
	visible = true
	_last = global_position
	_light = _vfx.lights.hold(global_position, color, 3.6, 9.0, VfxLights.Priority.BLAST)
	set_process(true)


func quench() -> void:
	visible = false
	set_process(false)
	if _light:
		_light.release()
		_light = null


func _exit_tree() -> void:
	quench()


func _process(_delta: float) -> void:
	var at := get_global_transform_interpolated().origin
	_light.position = at
	_light.energy = 3.6 * randf_range(0.8, 1.15)
	var steps := mini(int(_last.distance_to(at) / TRAIL_STEP), 14)
	for i in steps:
		_last = _last.move_toward(at, TRAIL_STEP)
		_vfx.burst(_flame, 1, _last, Vector3.ZERO, 0.6, 0.12)
		_vfx.burst(_tail, 1, _last)
		_vfx.burst(_ember, 1, _last, Vector3.ZERO, 1.6, 0.12)
		if i % 2 == 0:
			_vfx.burst(_streak, 1, _last, -global_basis.z * 4.0, 2.4, 0.1)
		if i % 4 == 0:
			_vfx.burst(_smoke, 1, _last, Vector3.UP * 0.4, 0.3, 0.1)
