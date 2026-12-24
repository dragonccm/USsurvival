class_name GroundBirds
extends MultiMeshInstance3D
## Bầy chim đậu dưới đất mổ thóc, người tới gần thì ào lên bay mất. Một MultiMesh cho mọi bầy cùng loại.

enum Phase { AWAY, PECKING, FLYING }

const FLIGHT := 5.5
const WAIT := Vector2(5.0, 14.0)
const FORGET := 62.0
const SPREAD := 2.3

class Flock:
	var phase := Phase.AWAY
	var center := Vector3.ZERO
	var left := 3.0

class Bird:
	var at := Vector3.ZERO
	var yaw := 0.0
	var velocity := Vector3.ZERO
	var delay := 0.0
	var pulse := 0.0

var _ground: GroundMap
var _per_flock := 6
var _flocks: Array[Flock] = []
var _birds: Array[Bird] = []
var _near := 24.0
var _size := 1.0


func build(mesh: ArrayMesh, flocks: int, per_flock: int, tints: Array[Color], near: float, ground: GroundMap) -> void:
	_ground = ground
	_per_flock = per_flock
	_near = near
	var material := ShaderMaterial.new()
	material.shader = preload("res://src/wildlife/ambient/perched_bird.gdshader")
	material_override = material
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = flocks * per_flock
	for i in flocks:
		var flock := Flock.new()
		flock.left = 0.5 + i * 2.0
		_flocks.append(flock)
	for i in multimesh.instance_count:
		_birds.append(Bird.new())
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3.ZERO))
		multimesh.set_instance_color(i, tints[i % tints.size()])
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Chim ở khắp nơi quanh người chơi nên khỏi tính lại hộp bao.
	custom_aabb = AABB(Vector3(-1000, -50, -1000), Vector3(2000, 300, 2000))


func advance(delta: float, focus: Node3D, daylight: bool) -> void:
	var eye := focus.global_position
	for i in _flocks.size():
		var flock := _flocks[i]
		flock.left -= delta
		match flock.phase:
			Phase.AWAY:
				if flock.left <= 0.0:
					flock.left = 1.0
					if daylight:
						_land(i, focus)
			Phase.PECKING:
				var gap := flock.center.distance_to(eye)
				var body := focus as CharacterBody3D
				var speed := body.velocity.length() if body else 0.0
				if gap < 5.5 + speed * 0.65:
					startle(i, eye)
				elif gap > FORGET:
					_leave(i)
				else:
					_peck(i, delta)
			Phase.FLYING:
				_fly(i, delta)


## Tiếng nổ, tiếng đánh nhau gần đó.
func startle_near(at: Vector3, radius: float) -> void:
	for i in _flocks.size():
		if _flocks[i].phase == Phase.PECKING and _flocks[i].center.distance_to(at) < radius:
			startle(i, at)


func startle(index: int, from: Vector3) -> void:
	var flock := _flocks[index]
	flock.phase = Phase.FLYING
	flock.left = FLIGHT
	var away := flock.center - from
	away.y = 0.0
	away = away.normalized() if away.length() > 0.1 else Vector3.FORWARD
	for b in _range(index):
		var bird := _birds[b]
		bird.delay = randf() * 0.35
		bird.velocity = away.rotated(Vector3.UP, randf_range(-0.7, 0.7)) * randf_range(5.0, 7.5) + Vector3.UP * randf_range(3.5, 5.5)


## Đặt sẵn một bầy tại chỗ (dàn cảnh, kiểm thử).
func settle(index: int, at: Vector3) -> void:
	var flock := _flocks[index]
	flock.phase = Phase.PECKING
	flock.center = _ground.at(at)
	for b in _range(index):
		var out := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * SPREAD * sqrt(randf())
		var bird := _birds[b]
		bird.at = _ground.at(at + out)
		bird.yaw = randf() * TAU
		bird.pulse = randf()
		_draw(b, bird, 0.0, 0.0, 1.0)


func phase_of(index: int) -> Phase:
	return _flocks[index].phase


func _land(index: int, focus: Node3D) -> void:
	var camera := get_viewport().get_camera_3d()
	for i in 6:
		var p := focus.global_position + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(_near, _near + 16.0)
		if not _ground.is_standable(p, 2.0, 0.9):
			continue
		p = _ground.at(p)
		if camera and camera.is_position_in_frustum(p) and p.distance_to(camera.global_position) < 34.0:
			continue
		settle(index, p)
		return


func _leave(index: int) -> void:
	_flocks[index].phase = Phase.AWAY
	_flocks[index].left = randf_range(WAIT.x, WAIT.y)
	for b in _range(index):
		multimesh.set_instance_transform(b, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3.ZERO))


func _peck(index: int, delta: float) -> void:
	for b in _range(index):
		var bird := _birds[b]
		bird.pulse += delta * 0.7
		var beat := fmod(bird.pulse, 1.0)
		var hop := 0.0
		if fmod(bird.pulse, 4.0) > 3.0: # nhảy lò cò một bước
			hop = sin(beat * PI) * 0.09
			bird.at += Vector3(-sin(bird.yaw), 0, -cos(bird.yaw)) * delta * 0.35
			bird.at.y = _ground.height(bird.at.x, bird.at.z)
			bird.yaw += delta * (1.4 if b % 2 else -1.4)
		var bow := 0.75 * maxf(sin(bird.pulse * 9.0), 0.0) if fmod(bird.pulse, 4.0) < 2.0 else 0.0
		_draw(b, bird, bow, 0.0, 1.0, hop)


func _fly(index: int, delta: float) -> void:
	var flock := _flocks[index]
	if flock.left <= 0.0:
		_leave(index)
		return
	for b in _range(index):
		var bird := _birds[b]
		bird.delay -= delta
		if bird.delay > 0.0:
			continue
		bird.velocity.y = move_toward(bird.velocity.y, 1.6, delta * 1.5)
		bird.velocity += Vector3(sin(bird.pulse * 9.0 + flock.left * 3.0), 0, cos(bird.pulse * 7.0 + flock.left * 2.6)) * delta * 5.0
		bird.at += bird.velocity * delta
		bird.at.y = maxf(bird.at.y, _ground.height(bird.at.x, bird.at.z) + 0.3)
		bird.yaw = atan2(-bird.velocity.x, -bird.velocity.z)
		_draw(b, bird, -0.25, 1.0, clampf(flock.left / 1.2, 0.001, 1.0))


func _draw(b: int, bird: Bird, bow: float, open: float, shown: float, lift := 0.0) -> void:
	var basis := Basis.from_euler(Vector3(-bow, bird.yaw, 0.0)) * Basis.from_scale(Vector3.ONE * shown)
	multimesh.set_instance_transform(b, Transform3D(basis, bird.at + Vector3.UP * (0.06 + lift)))
	multimesh.set_instance_custom_data(b, Color(open, bird.pulse, 0.0, 0.0))


func _range(index: int) -> Array:
	return range(index * _per_flock, (index + 1) * _per_flock)
