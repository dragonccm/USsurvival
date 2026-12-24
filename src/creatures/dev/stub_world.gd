class_name StubWorld
extends Node3D
## Đảo giả cho test và sân tập: đất là một hàm, va chạm chỉ có ở phần giữa như game thật.

const SOLID_HALF := 30.0

var hills := false


func _init(p_hills := false) -> void:
	hills = p_hills
	_build_floor()


func height_at(x: float, z: float) -> float:
	if x > 80.0: # bờ biển dốc xuống ở phía +X
		return 2.0 - (x - 80.0) * 0.4
	return 2.0 + (sin(x * 0.16) + cos(z * 0.13)) * 1.6 if hills else 2.0


func water_height_at(_x: float, _z: float) -> float:
	return 0.0


## Tường đặc: tâm chân tường, kích thước.
func add_wall(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at + Vector3.UP * size.y * 0.5
	var box := BoxShape3D.new()
	box.size = size
	var collider := CollisionShape3D.new()
	collider.shape = box
	body.add_child(collider)
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = DevCourse._grid_material(Color(0.4, 0.4, 0.42))
	var view := MeshInstance3D.new()
	view.mesh = mesh
	body.add_child(view)
	add_child(body)
	return body


func _build_floor() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in range(-SOLID_HALF, SOLID_HALF):
		for z in range(-SOLID_HALF, SOLID_HALF):
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				tool.add_vertex(Vector3(x + corner.x, height_at(x + corner.x, z + corner.y), z + corner.y))
	tool.generate_normals()
	tool.set_material(DevCourse._grid_material(Color(0.27, 0.32, 0.22)))
	var view := MeshInstance3D.new()
	view.mesh = tool.commit()
	add_child(view)
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	collider.shape = view.mesh.create_trimesh_shape()
	body.add_child(collider)
	add_child(body)
