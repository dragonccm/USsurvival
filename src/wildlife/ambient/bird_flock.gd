class_name BirdFlock
extends MultiMeshInstance3D
## Đàn chim lượn trên cao: quạ quanh người chơi, mòng biển trên bờ. CPU chỉ dời tâm đàn và hai con số.

const SCATTER_TIME := 9.0

var scatter := 0.0
var presence := 1.0
var wanted := 1.0 ## 0 thì đàn tan dần

var _turn := 0.0
var _speed := 0.35
var _material := ShaderMaterial.new()


func build(mesh: ArrayMesh, count: int, radius: Vector2, height: float, beat: float, glide: float, speed: float, world_seed: int) -> void:
	_speed = speed
	_material.shader = preload("res://src/wildlife/ambient/flock.gdshader")
	_material.set_shader_parameter("radius", radius)
	_material.set_shader_parameter("height", height)
	_material.set_shader_parameter("beat", beat)
	_material.set_shader_parameter("glide", glide)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, count])
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = mesh
	multimesh.instance_count = count
	for i in count:
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		multimesh.set_instance_custom_data(i, Color(rng.randf(), sqrt(rng.randf()), rng.randf(), rng.randf()))
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var far := radius.y * 3.6
	custom_aabb = AABB(Vector3(-far, -4.0, -far), Vector3(far * 2.0, height + 24.0, far * 2.0))


func startle() -> void:
	scatter = 1.0


func advance(delta: float) -> void:
	scatter = maxf(scatter - delta / SCATTER_TIME, 0.0)
	presence = move_toward(presence, wanted, delta * 0.5)
	visible = presence > 0.01
	if not visible:
		return
	_turn += delta * _speed * (1.0 + scatter * 1.4)
	_material.set_shader_parameter("turn", _turn)
	_material.set_shader_parameter("scatter", smoothstep(0.0, 0.8, scatter))
	_material.set_shader_parameter("presence", presence)
