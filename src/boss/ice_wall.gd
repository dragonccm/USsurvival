class_name IceWall
extends Node3D
## Vách băng giữ trận đấu trong vòng tròn: chỉ có va chạm khi đang đánh.

const RADIUS := 20.4
const PANELS := 32
const HEIGHT := 9.0
const RISE_TIME := 1.6

var _material := ShaderMaterial.new()
var _view := MeshInstance3D.new()
var _shapes: Array[CollisionShape3D] = []
var _rise := 0.0
var _wanted := 0.0


func _init() -> void:
	name = "IceWall"
	var tube := CylinderMesh.new()
	tube.top_radius = RADIUS
	tube.bottom_radius = RADIUS
	tube.height = 1.0
	tube.radial_segments = 96
	tube.rings = 1
	tube.cap_top = false
	tube.cap_bottom = false
	_material.shader = preload("res://shaders/vfx_icewall.gdshader")
	_material.set_shader_parameter("noise_tex", preload("res://shaders/textures/noise.png"))
	_view.mesh = tube
	_view.material_override = _material
	_view.extra_cull_margin = 8.0
	_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_view.visible = false
	add_child(_view)
	var body := StaticBody3D.new()
	body.collision_layer = TerrainChunk.COLLISION_LAYERS
	body.collision_mask = 0
	add_child(body)
	var box := BoxShape3D.new()
	box.size = Vector3(TAU * RADIUS / PANELS + 0.3, HEIGHT, 1.0)
	for i in PANELS:
		var a := i * TAU / PANELS
		var shape := CollisionShape3D.new()
		shape.shape = box
		shape.transform = Transform3D(Basis(Vector3.UP, a), Vector3(sin(a) * (RADIUS + 0.4), HEIGHT * 0.5 - 1.0, cos(a) * (RADIUS + 0.4)))
		shape.disabled = true
		body.add_child(shape)
		_shapes.append(shape)


func _ready() -> void:
	set_process(false)


func view() -> Node3D:
	return _view


func raise(on: bool) -> void:
	_wanted = 1.0 if on else 0.0
	for shape in _shapes:
		shape.set_deferred(&"disabled", not on)
	_view.transform = Transform3D.IDENTITY
	_view.visible = true
	set_process(true)


func is_up() -> bool:
	return _wanted > 0.0


func _process(delta: float) -> void:
	_rise = move_toward(_rise, _wanted, delta / RISE_TIME)
	_material.set_shader_parameter("rise", 1.0 - pow(1.0 - _rise, 3.0))
	if is_equal_approx(_rise, _wanted):
		_view.visible = _wanted > 0.0
		set_process(false)
