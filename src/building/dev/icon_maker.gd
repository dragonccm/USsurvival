extends Node3D
## Chụp hình nhỏ của từng mảnh cho thanh xây, ghi vào assets/textures/pieces. Chạy lại khi đổi model:
## tools/dev/gd_gpu.sh res://src/building/dev/icon_maker.tscn

const SIZE := 96
const OUT := "res://assets/textures/pieces/%s.png"
const FROM := Vector3(0.62, 0.48, 1.0) ## hướng máy ảnh
const BACK_SIDE: Array[StringName] = [&"dragon_head", &"banner", &"wall_window"] ## mặt đẹp quay về -Z


func _ready() -> void:
	var library := PieceLibrary.new()
	var stage := SubViewport.new()
	stage.size = Vector2i.ONE * SIZE * 2
	stage.transparent_bg = true
	stage.own_world_3d = true
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(stage)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.62, 0.70, 0.86)
	world.environment.ambient_light_energy = 0.75
	world.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	stage.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.90, 0.72)
	sun.light_energy = 1.7
	sun.rotation_degrees = Vector3(-42, -28, 0)
	stage.add_child(sun)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	stage.add_child(camera)
	var view := MultiMeshInstance3D.new()
	stage.add_child(view)
	for id in PieceCatalog.ORDER:
		var def := PieceCatalog.find(id)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = library.mesh(def) if def.model != &"" else _real_mesh("hearth")
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D(Basis(Vector3.UP, PI if id in BACK_SIDE else 0.0), Vector3.ZERO))
		mm.set_instance_custom_data(0, Color(1, 0, 1, 1))
		view.multimesh = mm
		var box := mm.get_instance_transform(0) * mm.mesh.get_aabb()
		if id == &"foundation": # kè đá sâu hai mét: chỉ khoe phần trên
			box = AABB(Vector3(-1, -0.9, -1), Vector3(2, 0.95, 2))
		var center := box.get_center()
		camera.look_at_from_position(center + FROM.normalized() * 12.0, center)
		camera.size = _span(box, camera.global_basis) * 1.06
		for i in 4:
			await RenderingServer.frame_post_draw
		var image := stage.get_texture().get_image()
		image.convert(Image.FORMAT_RGBA8)
		image.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
		image.save_png(OUT % id)
	print("ICONS ", PieceCatalog.ORDER.size())
	get_tree().quit()


static func _span(box: AABB, eye: Basis) -> float:
	var low := Vector2(INF, INF)
	var high := -low
	for i in 8:
		var corner := eye.inverse() * box.get_endpoint(i)
		low = low.min(Vector2(corner.x, corner.y))
		high = high.max(Vector2(corner.x, corner.y))
	return maxf(high.x - low.x, high.y - low.y)


static func _real_mesh(file: String) -> Mesh:
	var tool := ArrayMesh.new()
	for part in ScatterLibrary.load_parts("res://assets/models/%s.glb" % file):
		for s in part.get_surface_count():
			tool.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part.surface_get_arrays(s))
			tool.surface_set_material(tool.get_surface_count() - 1, part.surface_get_material(s))
	return tool
