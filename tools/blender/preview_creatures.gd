extends SceneTree
## Ảnh kiểm tra nhân vật, quái và đồ trại trong Godot, camera đặt như trong game.
## GD_TIMEOUT=40 tools/dev/gd_gpu.sh -s res://tools/blender/preview_creatures.gd   -> captures/a_cr_*.png

const MODELS := "res://assets/models/"

var _camera := Camera3D.new()


func _init() -> void:
	await process_frame
	_stage()
	var hero := _spawn("viking", Vector3.ZERO)
	_attach(hero, "hand_r", "axe")
	_attach(hero, "hand_l", "shield")
	_play(hero, "idle", 0.5)
	await _shot("hero_back", Vector3(0.55, 2.1, 3.6), Vector3(0.35, 1.35, -2.0))
	await _shot("hero_front", Vector3(-0.9, 1.5, -3.0), Vector3(0, 1.0, 0))
	_play(hero, "run", 0.18)
	await _shot("hero_run", Vector3(0.55, 2.1, 3.6), Vector3(0.35, 1.35, -2.0))
	_play(hero, "sprint", 0.12)
	await _shot("hero_sprint_front", Vector3(-1.4, 1.2, -2.8), Vector3(0, 0.95, 0))
	hero.position = Vector3(0, 0, 30)
	_play(_spawn("draugr", Vector3(-1.6, 0, 0)), "idle", 0.4)
	var archer := _spawn("skeleton_archer", Vector3(0, 0, 0.3))
	_attach(archer, "arrow", "arrow")
	_play(archer, "aim", 0.4)
	_play(_spawn("ice_wolf", Vector3(1.7, 0, 0)), "idle", 0.6)
	await _shot("foes", Vector3(-1.6, 1.5, -4.2), Vector3(0.1, 0.85, 0))
	await _shot("foes_side", Vector3(4.6, 1.4, -2.2), Vector3(0.4, 0.85, 0))
	for n in 5:
		var at: Vector3 = [Vector3(40, 0, 0), Vector3(40, 0, -4.6), Vector3(38.8, 0.02, 0.8), Vector3(41.3, 0, 0.8), Vector3(43.4, 0, -3.4)][n]
		_spawn(["shelter", "hearth", "furs", "table", "trophy"][n], at, 0.0)
	hero.position = Vector3(41.4, 0, -5.4)
	hero.rotation.y = 2.2
	_play(hero, "sit", 0.5)
	await _shot("camp", Vector3(37.0, 2.4, -10.0), Vector3(40.3, 1.6, -1.5))
	await _shot("camp_in", Vector3(40.0, 1.7, -3.0), Vector3(40.0, 1.0, 1.5))
	for i in 5:
		_spawn(["food_meat", "food_honey", "food_soup", "food_mead", "food_mushroom"][i], Vector3(80 + (i - 2) * 0.42, 0, 0), 2.8)
	await _shot("foods", Vector3(80, 0.7, -1.7), Vector3(80, 0.08, 0))
	quit()


func _stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.40, 0.45, 0.50)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.63, 0.75)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.15
	env.glow_enabled = true
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 150, 0)
	sun.light_color = Color(1.0, 0.86, 0.70)
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	root.add_child(sun)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(400, 400)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.20, 0.24, 0.13)
	ground.material_override = mat
	root.add_child(ground)
	root.add_child(_camera)
	_camera.fov = 55.0


func _spawn(model: String, at: Vector3, yaw := 0.0) -> Node3D:
	var n := (load(MODELS + model + ".glb") as PackedScene).instantiate() as Node3D
	n.position = at
	n.rotation.y = yaw
	root.add_child(n)
	return n


func _play(who: Node3D, clip: String, at: float) -> void:
	var player := who.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	player.play(clip)
	player.seek(at, true)
	player.pause()


func _attach(who: Node3D, bone: String, model: String) -> void:
	var hold := BoneAttachment3D.new()
	(who.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D).add_child(hold)
	hold.bone_name = bone
	hold.add_child((load(MODELS + model + ".glb") as PackedScene).instantiate())


func _shot(id: String, from: Vector3, to: Vector3) -> void:
	_camera.look_at_from_position(from, to)
	for i in 6:
		await process_frame
	root.get_texture().get_image().save_png("res://captures/a_cr_%s.png" % id)
