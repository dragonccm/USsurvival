class_name Volva
extends Node3D
## Linh ảnh nhà tiên tri đứng cạnh bia rune: hiện dần khi người chơi lại gần, quay theo họ, mắt sáng lên lúc nói.

const NEAR := 15.0
const FAR := 24.0
const FADE := 1.3
const TURN := 2.2
const COLOR := Color(0.36, 0.95, 0.88)

var called := false ## đang có điều muốn nói: gọi bằng cột sáng nhỏ và hạt sao

var _player: Node3D
var _vfx: Vfx
var _view := MeshInstance3D.new()
var _presence := 0.0
var _speaking := 0.0
var _mote := ParticleStyle.make(ParticleStyle.Tile.STAR, COLOR, Vector2(0.15, 0.03), Vector2(0.9, 2.0), {"gravity": 0.5, "drag": 1.6, "glow": 1.4})


func build(vfx: Vfx) -> void:
	_vfx = vfx
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_view.mesh = ScatterLibrary.load_parts("res://assets/models/volva.glb")[0]
	for s in _view.mesh.get_surface_count():
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/spirit.gdshader")
		mat.set_shader_parameter("noise_tex", preload("res://shaders/textures/noise.png"))
		var skin := _view.mesh.surface_get_material(s).resource_name
		mat.set_shader_parameter("part", 2.0 if "eyes" in skin else (1.0 if "dark" in skin else 0.0))
		_view.mesh.surface_set_material(s, mat)
	_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_view.visible = false
	add_child(_view)


func watch(player: Node3D) -> void:
	_player = player


func speak(seconds: float) -> void:
	_speaking = seconds
	var heart := global_position + Vector3.UP * 1.4
	_vfx.burst(_mote, 26, heart, Vector3.UP * 0.8, 1.8, 0.4)
	_vfx.lights.flash(heart, COLOR, 5.0, 9.0, 2.2, VfxLights.Priority.CAST)
	_vfx.ground_circle(global_position, 1.9, COLOR, 2.6)


func warm() -> void:
	var sample := _view.duplicate() as MeshInstance3D
	sample.visible = true
	add_child(sample)
	sample.set_instance_shader_parameter(&"presence", 1.0)
	_vfx.warm(sample)


func _process(delta: float) -> void:
	if _player == null:
		return
	var to := _player.global_position - global_position
	var near := to.length() < (NEAR if _presence <= 0.0 else FAR)
	_presence = move_toward(_presence, 1.0 if near else 0.0, delta / FADE)
	_speaking = maxf(_speaking - delta, 0.0)
	_view.visible = _presence > 0.0
	if not _view.visible:
		return
	_view.set_instance_shader_parameter(&"presence", _presence)
	_view.set_instance_shader_parameter(&"speaking", minf(_speaking, 1.0))
	rotation.y = rotate_toward(rotation.y, atan2(-to.x, -to.z), TURN * delta)
	if randf() < delta * (9.0 if called or _speaking > 0.0 else 3.0):
		_vfx.burst(_mote, 1, global_position + Vector3(randf_range(-0.5, 0.5), randf_range(0.1, 1.6), randf_range(-0.5, 0.5)), Vector3.UP * 0.4, 0.2, 0.1)
