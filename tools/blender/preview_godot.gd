extends SceneTree
## Ảnh kiểm tra trong chính Godot với ánh sáng gần giống game.
## GD_TIMEOUT=40 tools/dev/gd_gpu.sh -s res://tools/blender/preview_godot.gd   -> captures/a_gd_*.png

const MODELS := "res://assets/models/"
## Lá: giữ pháp tuyến khối tán ở cả hai mặt, dùng kênh G màu đỉnh làm bóng trong tán.
const LEAF := "shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
uniform sampler2D albedo : source_color, filter_nearest_mipmap;
void fragment() {
	vec4 t = texture(albedo, UV);
	ALBEDO = t.rgb * mix(0.45, 1.0, COLOR.g);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 0.95;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	BACKLIGHT = t.rgb * 0.35;
}"

var _camera := Camera3D.new()


func _init() -> void:
	await process_frame
	_light()
	_trees()
	var hero := _spawn("viking", Vector3(0, 0, 0))
	_attach(hero, "hand_r", "axe")
	_spawn("runestone", Vector3(2.0, 0, 1.6), -0.35)
	_spawn("ruin_arch", Vector3(-5.0, 0, 6.0), 0.3)
	_spawn("ruin_pillar", Vector3(-1.2, 0, 7.0), 0.4)
	_spawn("standing_stone", Vector3(5.2, 0, 4.0), -0.2)
	_spawn("rock_a", Vector3(3.6, 0, 2.0), 1.0)
	_spawn("rock_b", Vector3(-2.6, 0, 2.6), 0.2)
	var staff := _spawn("staff", Vector3(1.0, 1.15, 1.2))
	staff.rotation.z = 0.08
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 260:
		var p := Vector3(rng.randf_range(-9, 9), 0, rng.randf_range(-2, 10))
		if p.length() > 0.8:
			_spawn("fern_a" if i % 7 == 0 else "grass_a", p, rng.randf() * TAU)
	root.add_child(_camera)
	_camera.fov = 45.0
	var player := hero.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	player.play("idle")
	await _shot("front", Vector3(-1.0, 1.5, -3.1), Vector3(0.35, 1.1, 0))
	await _shot("face", Vector3(-0.45, 1.68, -1.25), Vector3(0, 1.55, 0))
	await _shot("back", Vector3(1.0, 1.9, 3.4), Vector3(0, 1.1, 0))
	await _shot("stone", Vector3(0.9, 1.5, -1.6), Vector3(2.0, 1.3, 1.6))
	await _shot("scene", Vector3(-1.0, 1.8, -9.0), Vector3(0, 3.2, 6))
	await _shot("far", Vector3(0, 3.0, -48.0), Vector3(0, 6.0, 0))
	player.play("sprint")
	player.seek(0.12, true)
	player.pause()
	await _shot("sprint", Vector3(-3.0, 1.2, -1.6), Vector3(0, 1.0, 0))
	quit()


func _light() -> void:
	var env := Environment.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.20, 0.27, 0.36)
	sky.sky_horizon_color = Color(0.62, 0.60, 0.58)
	sky.ground_horizon_color = Color(0.45, 0.45, 0.45)
	sky.ground_bottom_color = Color(0.12, 0.13, 0.12)
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.15
	env.ssao_enabled = true
	env.glow_enabled = true
	env.fog_enabled = true
	env.fog_density = 0.012
	env.fog_light_color = Color(0.55, 0.60, 0.66)
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-32, 145, 0)
	sun.light_color = Color(1.0, 0.84, 0.66)
	sun.light_energy = 1.7
	sun.shadow_enabled = true
	root.add_child(sun)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(300, 300)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.20, 0.24, 0.13)
	ground.material_override = mat
	root.add_child(ground)


func _trees() -> void:
	var names := ["pine_a", "pine_b", "birch_a"]
	for i in 27:
		var p := Vector3((i % 9 - 4) * 4.6 + sin(i * 7.0) * 1.5, 0, 11 + (i / 9) * 6 + cos(i * 3.0) * 1.5)
		_spawn(names[i % 3] if i % 5 else "pine_b", p, i * 1.7)
	# Hai hàng đối chiếu lod0 (trái) và lod1 (phải) cho ảnh "far".
	for i in 3:
		for lod in 2:
			_spawn(names[i], Vector3((-1 if lod == 0 else 1) * (8 + i * 6), 0, -10), 0.6, lod)


func _spawn(model: String, at: Vector3, yaw := 0.0, lod := 0) -> Node3D:
	var n := (load(MODELS + model + ".glb") as PackedScene).instantiate() as Node3D
	n.position = at
	n.rotation.y = yaw
	root.add_child(n)
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name).begins_with("lod"):
			mi.visible = String(mi.name) == "lod%d" % lod
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if src.resource_name == "leaves":
				var m := ShaderMaterial.new()
				m.shader = Shader.new()
				m.shader.code = LEAF
				m.set_shader_parameter("albedo", src.albedo_texture)
				mi.set_surface_override_material(i, m)
	return n


func _attach(hero: Node3D, bone: String, model: String) -> void:
	var hold := BoneAttachment3D.new()
	(hero.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D).add_child(hold)
	hold.bone_name = bone
	hold.add_child((load(MODELS + model + ".glb") as PackedScene).instantiate())


func _shot(id: String, from: Vector3, to: Vector3) -> void:
	_camera.look_at_from_position(from, to)
	for i in 6:
		await process_frame
	root.get_texture().get_image().save_png("res://captures/a_gd_%s.png" % id)
