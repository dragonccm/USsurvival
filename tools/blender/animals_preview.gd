extends SceneTree
## Ảnh kiểm tra thú rừng trong Godot: GD_TIMEOUT=40 tools/dev/gd_gpu.sh -s res://tools/blender/animals_preview.gd -> captures/w_model_*.png

const KINDS: Array[String] = ["fox", "wolf", "deer", "stag", "bull"]
const CLIPS: Array[Array] = [["idle", 0.5], ["eat", 1.0], ["walk", 0.4], ["run", 0.12], ["attack", 0.5], ["attack", 0.62], ["jump", 0.6], ["death", 5.0]]

var _camera := Camera3D.new()


func _init() -> void:
	await process_frame
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.40, 0.45, 0.50)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.63, 0.75)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.15
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 150, 0)
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	root.add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(200, 200)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.20, 0.24, 0.13)
	plane.material = mat
	ground.mesh = plane
	root.add_child(ground)
	root.add_child(_camera)
	_camera.fov = 40.0
	var x := 0.0
	for kind in KINDS:
		_spawn(kind, Vector3(x, 0, 0), 0.9, "idle", 0.5)
		x += {"fox": 1.4, "wolf": 2.0, "deer": 2.4, "stag": 3.0, "bull": 0.0}[kind]
	await _shot("row", Vector3(4.6, 1.6, -9.5), Vector3(4.6, 1.1, 0))
	for k in KINDS.size():
		var z := 20.0 + k * 20.0
		for c in CLIPS.size():
			_spawn(KINDS[k], Vector3((c % 4) * 3.4, 0, z + (c / 4) * 4.0), PI * 0.5, CLIPS[c][0], CLIPS[c][1])
		var far := 9.0 if k > 1 else 7.0
		await _shot(KINDS[k], Vector3(5.1, 4.2, z - far), Vector3(5.1, 0.7, z + 1.5))
	quit()


func _spawn(kind: String, at: Vector3, yaw: float, clip: String, when: float) -> void:
	var n := (load("res://assets/models/animal_%s.glb" % kind) as PackedScene).instantiate() as Node3D
	n.position = at
	n.rotation.y = yaw
	root.add_child(n)
	var player := n.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	if player.has_animation(clip):
		player.play(clip)
		player.seek(minf(when, player.get_animation(clip).length - 0.01), true)
		player.pause()


func _shot(id: String, from: Vector3, to: Vector3) -> void:
	_camera.look_at_from_position(from, to)
	for i in 6:
		await process_frame
	root.get_texture().get_image().save_png("res://captures/w_model_%s.png" % id)
