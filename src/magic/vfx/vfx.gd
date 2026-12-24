class_name Vfx
extends Node3D
## Kho hiệu ứng dùng chung. Mọi thứ tạo sẵn lúc nạp; khi chơi chỉ ghi lại vào chỗ trống.
## Lấy bằng Vfx.of(node). Đứng ở gốc toạ độ nên toạ độ cục bộ cũng là toạ độ thế giới.

const EVERYWHERE := AABB(Vector3.ONE * -4000.0, Vector3.ONE * 8000.0) ## shader tự đặt đỉnh nên không cắt theo khung hình
const WARM_FRAMES := 6
const BLASTS := 4
const FROSTS := 2
const CIRCLES := 4
const SURGES := 10
const MARKS: Dictionary[StringName, int] = {&"fire": 4, &"gold": 2, &"frost": 3, &"storm": 4}
const SHADERS := {
	&"particle": preload("res://shaders/vfx_particle.gdshader"),
	&"bolt": preload("res://shaders/vfx_bolt.gdshader"),
	&"shell": preload("res://shaders/vfx_shell.gdshader"),
	&"runes": preload("res://shaders/vfx_runes.gdshader"),
	&"circle": preload("res://shaders/vfx_circle.gdshader"),
	&"fire": preload("res://shaders/vfx_fire.gdshader"),
	&"frost": preload("res://shaders/vfx_frost.gdshader"),
	&"flame": preload("res://shaders/vfx_flame.gdshader"),
	&"surge": preload("res://shaders/vfx_surge.gdshader"),
	&"slash": preload("res://shaders/vfx_slash.gdshader"),
}
const TEXTURES := {
	"atlas": preload("res://assets/textures/vfx/particles.png"),
	"field": preload("res://assets/textures/vfx/noise.png"),
	"masks": preload("res://assets/textures/vfx/masks.png"),
	"runes": preload("res://shaders/vfx_runes.png"),
	"circle": preload("res://shaders/vfx_circle.png"),
	"noise_tex": preload("res://shaders/textures/noise.png"),
	"broad_tex": preload("res://shaders/textures/noise.png"),
}

static var _shared: Vfx

var clock := 0.0
var lights := VfxLights.new()
var particles: VfxParticles
var bolts: VfxBolts
var burning := BurnFx.new()
var blade := Vector3.RIGHT ## hướng quét của lưỡi rìu vừa rồi: AxeTrail ghi, HitFx đọc
var blade_until := -1.0
var blade_color := Color.WHITE
var blade_heavy := false

var _materials: Dictionary[StringName, ShaderMaterial] = {}
var _looping: ShaderMaterial
var _blasts: Array[TimedEffect] = []
var _frosts: Array[TimedEffect] = []
var _circles: Array[TimedEffect] = []
var _surges: Array[TimedEffect] = []
var _marks: Dictionary[StringName, Array] = {}
var _lingering: Array[Dictionary] = [] ## {left, gap, wait, act}
var _crown := VfxMeshes.crown()
var _hoop := VfxMeshes.ring()
var _to_warm: Array[Node3D] = []
var _warm_left := WARM_FRAMES


## Dùng chung cho cả cây cảnh; tạo ở lần gọi đầu (lúc nạp, trước khi chơi).
static func of(node: Node) -> Vfx:
	if not is_instance_valid(_shared) or _shared.is_queued_for_deletion():
		_shared = Vfx.new()
		_shared.name = "Vfx"
		# Gốc cây đang bận nếu gọi từ _ready của cảnh chính.
		node.get_tree().root.add_child.call_deferred(_shared)
	return _shared


## Nạp lại cả cảnh thì dựng kho mới, kẻo đèn và hạt của ván cũ còn treo ở đây.
static func renew() -> void:
	if is_instance_valid(_shared):
		_shared.queue_free()
	_shared = null


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for id: StringName in SHADERS:
		_materials[id] = _new_material(SHADERS[id])
	_looping = _new_material(SHADERS[&"particle"])
	_looping.set_shader_parameter("looping", true)
	particles = VfxParticles.new(_materials[&"particle"])
	bolts = VfxBolts.new(_materials[&"bolt"])
	add_child(lights)
	add_child(particles)
	add_child(bolts)

	var ball := fire_ball_mesh()
	for i in BLASTS:
		_blasts.append(_pooled(ball, &"fire", &"blast"))
	for i in FROSTS:
		_frosts.append(_pooled(VfxMeshes.frost_cluster(i + 1), &"frost", &"progress"))
	for i in CIRCLES:
		_circles.append(_pooled(TimedEffect.ground_plane(), &"circle", &"fade"))
	for i in SURGES:
		_surges.append(_pooled(_crown, &"surge", &"progress"))
	for kind in MARKS:
		_marks[kind] = []
		for i in MARKS[kind]:
			var mark := ScorchMark.new(kind)
			add_child(mark)
			_marks[kind].append(mark)
			_to_warm.append(mark)


func _ready() -> void:
	add_child(HitFx.new(self))


func material(id: StringName) -> ShaderMaterial:
	return _materials[id]


func looping_particles() -> ShaderMaterial:
	return _looping


static func fire_ball_mesh() -> SphereMesh:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 12
	ball.rings = 7
	return ball


## Node của người khác (khiên, vòng niệm) cũng cần được vẽ thử một lần để biên dịch sẵn shader.
func warm(node: Node3D) -> void:
	_to_warm.append(node)
	_warm_left = WARM_FRAMES


func is_warm() -> bool:
	return _warm_left <= 0


func burst(style: ParticleStyle, count: int, at: Vector3, velocity := Vector3.ZERO, spread := 1.0, jitter := 0.0) -> void:
	particles.burst(style, count, at, velocity, spread, clock, jitter)


func bolt(from: Vector3, to: Vector3, color: Color, width := 0.13, wobble := 0.5, delay := 0.0, life := 0.28) -> void:
	bolts.strike(from, to, color, width, wobble, clock + delay, life)


func blast(at: Vector3, radius: float, life: float) -> void:
	var ball := _oldest(_blasts)
	ball.basis = Basis.from_euler(Vector3(0, clock * 7.0, 0))
	ball.grow = Vector2(radius * 0.4, radius)
	ball.start(at, life)


func frost(at: Vector3, life: float) -> void:
	_oldest(_frosts).start(at, life)


func ground_circle(at: Vector3, radius: float, color: Color, life: float) -> void:
	var ring := _oldest(_circles)
	ring.grow = Vector2(radius, radius)
	ring.set_instance_shader_parameter(&"tint", color)
	ring.start(at + Vector3.UP * 0.12, life)


func scorch(at: Vector3, normal: Vector3, radius: float) -> void:
	brand(&"fire", at, normal, radius)


## In một dấu lên đất; kind là khoá của ScorchMark.LOOKS.
func brand(kind: StringName, at: Vector3, normal: Vector3, radius: float) -> void:
	var pick: ScorchMark = _marks[kind][0]
	for mark: ScorchMark in _marks[kind]:
		if mark.left < pick.left:
			pick = mark
	pick.start(at, normal, radius)


## Vòng xung kích chạy sát đất.
func shock(at: Vector3, radius: float, color: Color, life: float, lift := 1.0) -> void:
	var wave := _surge(_hoop, color, 1.0)
	wave.shape = Vector3(1.0, lift, 1.0)
	wave.grow = Vector2(radius * 0.18, radius)
	wave.start(at + Vector3.UP * 0.10, life)


## Vành lửa (hoặc băng, ánh sáng) toé lên quanh chỗ trúng.
func crown(at: Vector3, radius: float, tall: float, color: Color, life: float) -> void:
	var splash := _surge(_crown, color, 0.0)
	splash.shape = Vector3(1.0, tall / radius, 1.0)
	splash.grow = Vector2(radius * 0.35, radius)
	splash.start(at, life)


func _surge(mesh: Mesh, color: Color, flat: float) -> TimedEffect:
	var pick := _oldest(_surges)
	pick.mesh = mesh
	pick.basis = Basis.IDENTITY
	pick.set_instance_shader_parameter(&"tint", color)
	pick.set_instance_shader_parameter(&"flat_out", flat)
	pick.set_instance_shader_parameter(&"seed", randf())
	return pick


## Dư âm: gọi act mỗi gap giây trong seconds giây. act nhận phần thời gian còn lại 1 -> 0.
func linger(seconds: float, gap: float, act: Callable) -> void:
	_lingering.append({"left": seconds, "whole": seconds, "gap": gap, "wait": 0.0, "act": act})


func _tick_lingering(delta: float) -> void:
	for i in range(_lingering.size() - 1, -1, -1):
		var each := _lingering[i]
		each.left -= delta
		each.wait -= delta
		if each.left <= 0.0 or not (each.act as Callable).is_valid():
			_lingering.remove_at(i)
		elif each.wait <= 0.0:
			each.wait = maxf(each.wait + each.gap, 0.0) # khung chậm thì bỏ nhịp chứ không dồn
			(each.act as Callable).call(each.left / each.whole)


## Số hiệu ứng còn đang sống, để test biết kho có trả về hết không.
func active_count() -> int:
	var total := particles.active_count(clock) + bolts.active_count(clock) + lights.active_count() + burning.count()
	for pool: Array in [_blasts, _frosts, _circles, _surges]:
		for effect: TimedEffect in pool:
			total += int(effect.is_running())
	return total


func _process(delta: float) -> void:
	clock += delta
	for mat: ShaderMaterial in _materials.values():
		mat.set_shader_parameter("clock", clock)
	_looping.set_shader_parameter("clock", clock)
	burning.update(self, delta)
	lights.update(delta)
	for kind in _marks:
		for mark: ScorchMark in _marks[kind]:
			mark.update(delta)
	_tick_lingering(delta)
	particles.visible = not particles.is_idle(clock) or _warm_left > 0
	bolts.visible = bolts.active_count(clock) > 0 or _warm_left > 0
	if _warm_left > 0:
		_warm_up()


## Vẽ mọi hiệu ứng nhỏ xíu trước mặt camera vài khung hình để lần tung phép đầu tiên không khựng.
func _warm_up() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null and DisplayServer.get_name() != "headless":
		return
	_warm_left -= 1
	for node in _to_warm:
		if not is_instance_valid(node):
			continue
		if _warm_left <= 0:
			node.visible = false
			node.scale = Vector3.ONE
		elif camera and not (node is TimedEffect and node.is_running()):
			node.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * 0.002), camera.global_transform * Vector3(0, 0, -2.0))
			node.visible = true
	if _warm_left <= 0:
		_to_warm.clear()


func _pooled(mesh: Mesh, material_id: StringName, progress: StringName) -> TimedEffect:
	var effect := TimedEffect.new(mesh, _materials[material_id], progress)
	add_child(effect)
	_to_warm.append(effect)
	return effect


static func _oldest(pool: Array[TimedEffect]) -> TimedEffect:
	var pick := pool[0]
	for effect in pool:
		if effect.time_left() < pick.time_left():
			pick = effect
	return pick


func _new_material(shader: Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	for uniform: Dictionary in shader.get_shader_uniform_list():
		if TEXTURES.has(uniform.name):
			mat.set_shader_parameter(uniform.name, TEXTURES[uniform.name])
	return mat
