class_name CampParts
## Nạp model của trại: đổi sang shader ngấm mưa của thế giới và dựng va chạm từ chính lưới.

const MODELS := "res://assets/models/%s.glb"


## solid: thêm va chạm đúng hình (mái lều phải chặn được tia dò mưa).
static func build(id: String, solid: bool, indoors := true) -> Node3D:
	var holder := Node3D.new()
	holder.name = id.capitalize()
	for mesh in ScatterLibrary.load_parts(MODELS % id):
		for s in mesh.get_surface_count():
			var source := mesh.surface_get_material(s) as BaseMaterial3D
			var material := ScatterLibrary.convert_material(source, false, false)
			material.set_shader_parameter("bend", 0.0) # nhà gỗ không ngả nghiêng như cây
			material.set_shader_parameter("open_sky", 0.0 if indoors else 1.0)
			mesh.surface_set_material(s, material)
		var view := MeshInstance3D.new()
		view.mesh = mesh
		holder.add_child(view)
		if solid:
			var shape := mesh.create_trimesh_shape()
			shape.backface_collision = true # vách mỏng phải chặn từ cả hai phía
			holder.add_child(body(shape))
	return holder


static func body(shape: Shape3D, at := Vector3.ZERO) -> StaticBody3D:
	var solid := StaticBody3D.new()
	solid.collision_layer = TerrainChunk.COLLISION_LAYERS
	solid.collision_mask = 0
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = at
	solid.add_child(collider)
	return solid
