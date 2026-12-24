class_name ArenaStage
extends Node3D
## Phần dựng cảnh của đấu trường: mặt băng, vòng đá, tinh thể, cột sáng và rèm cực quang.

const STONES := 14
const RING := 21.8
const PILLAR_HEIGHT := 95.0
const CURTAINS := 3

var _ground := ShaderMaterial.new()
var _pillar := MeshInstance3D.new()
var _curtains: Array[MeshInstance3D] = []
var _aurora := 0.0
var _aurora_wanted := 0.0
var _wake_wanted := 0.0
var _wake := 0.0


func build(world: World, origin: Vector3, rng_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([rng_seed, "arena_stage"])
	_lay_ground(world, origin)
	_raise_stones(world, origin, rng)
	_raise_pillar()
	_hang_curtains()


## 0 ngủ, 1 giao chiến.
func wake(on: bool) -> void:
	_wake_wanted = 1.0 if on else 0.0
	_pillar.set_instance_shader_parameter(&"strength", 0.0 if on else 1.0)
	set_process(true)


func rage(on: bool) -> void:
	_ground.set_shader_parameter("rage", 1.0 if on else 0.0)


func aurora(strength: float) -> void:
	_aurora_wanted = strength
	set_process(true)


func warm(vfx: Vfx) -> void:
	vfx.warm(_curtains[0])


func _process(delta: float) -> void:
	_wake = move_toward(_wake, _wake_wanted, delta / 2.2)
	_ground.set_shader_parameter("wake", _wake)
	_aurora = move_toward(_aurora, _aurora_wanted, delta / 3.5)
	for curtain in _curtains:
		curtain.visible = _aurora > 0.0
		curtain.set_instance_shader_parameter(&"strength", _aurora)
	if _aurora == _aurora_wanted and _wake == _wake_wanted:
		set_process(false)


func _lay_ground(world: World, origin: Vector3) -> void:
	const RINGS := 12
	const SPOKES := 64
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in RINGS + 1:
		for s in SPOKES:
			var flat := Vector2.from_angle(s * TAU / SPOKES) * ArenaSite.FLAT * r / RINGS
			tool.set_normal(Vector3.UP)
			tool.set_tangent(Plane(1, 0, 0, 1))
			tool.set_uv(flat)
			tool.add_vertex(Vector3(flat.x, world.height_at(origin.x + flat.x, origin.z + flat.y) - origin.y + 0.04, flat.y))
	for r in RINGS:
		for s in SPOKES:
			var a := r * SPOKES + s
			var b := r * SPOKES + (s + 1) % SPOKES
			for i: int in [a, a + SPOKES, b, b, a + SPOKES, b + SPOKES]:
				tool.add_index(i)
	_ground.shader = preload("res://shaders/vfx_arena.gdshader")
	_ground.set_shader_parameter("noise_tex", preload("res://shaders/textures/noise.png"))
	_ground.set_shader_parameter("smooth_tex", preload("res://shaders/textures/noise.png"))
	_ground.set_shader_parameter("runes", preload("res://shaders/vfx_runes.png"))
	_ground.set_shader_parameter("radius", ArenaSite.FLAT)
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = _ground
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 160.0
	add_child(node)


func _raise_stones(world: World, origin: Vector3, rng: RandomNumberGenerator) -> void:
	var mesh := ScatterLibrary.load_parts("res://assets/models/frost_stone.glb")[0]
	for s in mesh.get_surface_count():
		mesh.surface_set_material(s, ScatterLibrary.convert_material(mesh.surface_get_material(s) as BaseMaterial3D, false, false))
	var ice := ScatterLibrary.load_parts("res://assets/models/frost_crystals.glb")[0]
	var solid := mesh.create_convex_shape()
	var body := StaticBody3D.new()
	body.collision_layer = TerrainChunk.COLLISION_LAYERS
	body.collision_mask = 0
	add_child(body)
	var stones: Array[Transform3D] = []
	var crystals: Array[Transform3D] = []
	for i in STONES:
		var a := TAU * (i + 0.5) / STONES
		var out := Vector3(sin(a), 0, cos(a))
		var tall := rng.randf_range(0.92, 1.35) * (1.18 if i % 7 == 0 else 1.0)
		var at := out * RING
		at.y = world.height_at(origin.x + at.x, origin.z + at.z) - origin.y - 0.1
		# Mặt khắc (-Z) quay vào tâm.
		var pose := Transform3D(Basis(Vector3.UP, a + rng.randf_range(-0.07, 0.07)) * Basis(Vector3.RIGHT, rng.randf_range(-0.05, 0.03)) * Basis.from_scale(Vector3.ONE * tall), at)
		stones.append(pose)
		var shape := CollisionShape3D.new()
		shape.shape = solid
		shape.transform = pose
		body.add_child(shape)
		for k in 2 + int(rng.randf() < 0.5):
			var side := a + (rng.randf_range(0.03, 0.10)) * (1.0 if k % 2 == 0 else -1.0)
			var foot := Vector3(sin(side), 0, cos(side)) * (RING + rng.randf_range(-0.5, 0.9))
			foot.y = world.height_at(origin.x + foot.x, origin.z + foot.z) - origin.y - 0.05
			crystals.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.45, 1.25)), foot))
	_scatter(mesh, stones)
	_scatter(ice, crystals)


func _scatter(mesh: Mesh, poses: Array[Transform3D]) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = poses.size()
	for i in poses.size():
		many.set_instance_transform(i, poses[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.visibility_range_end = 220.0
	add_child(node)


func _raise_pillar() -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = 0.7
	tube.bottom_radius = 1.5
	tube.height = PILLAR_HEIGHT
	tube.radial_segments = 14
	tube.rings = 1
	tube.cap_top = false
	tube.cap_bottom = false
	_pillar.mesh = tube
	_pillar.material_override = _light_material("vfx_pillar")
	_pillar.position.y = PILLAR_HEIGHT * 0.5
	_pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pillar.extra_cull_margin = 10.0
	add_child(_pillar)


func _hang_curtains() -> void:
	var sheet := PlaneMesh.new()
	sheet.orientation = PlaneMesh.FACE_Z
	sheet.size = Vector2(120, 34)
	sheet.subdivide_width = 40
	var mat := _light_material("vfx_curtain")
	for i in CURTAINS:
		var a := i * TAU / CURTAINS + 0.5
		var curtain := MeshInstance3D.new()
		curtain.mesh = sheet
		curtain.material_override = mat
		curtain.position = Vector3(sin(a) * 52.0, 44.0 + i * 4.0, cos(a) * 52.0)
		curtain.rotation.y = a
		curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		curtain.extra_cull_margin = 12.0
		curtain.visible = false
		curtain.set_instance_shader_parameter(&"seed", i * 3.7)
		add_child(curtain)
		_curtains.append(curtain)


func _light_material(shader: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/%s.gdshader" % shader)
	mat.set_shader_parameter("noise_tex", preload("res://shaders/textures/noise.png"))
	return mat
