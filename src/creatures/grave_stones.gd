class_name GraveStones
extends Node3D
## Vài phiến đá nghiêng đánh dấu bãi mộ, để người chơi nhìn từ xa mà đoán được có draugr.

const MODEL := "res://assets/models/standing_stone.glb"
const RANGE := 160.0


func build(camps: Array[Dictionary], ground: GroundMap, world_seed: int) -> void:
	var meshes := ScatterLibrary.load_parts(MODEL)
	if meshes.is_empty():
		return
	var mesh := meshes[0]
	for s in mesh.get_surface_count():
		mesh.surface_set_material(s, ScatterLibrary.convert_material(mesh.surface_get_material(s) as BaseMaterial3D, false, true))
	var shape := mesh.create_trimesh_shape()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, "graves"])
	for camp in camps:
		if camp.kind != "grave":
			continue
		var count := rng.randi_range(4, 6)
		for i in count:
			var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * (i + rng.randf() * 0.5) / count) * rng.randf_range(6.5, 8.0)
			var at := ground.at(camp.at + out)
			if at.y < 0.8:
				continue
			var lean := Vector3(rng.randf_range(-0.28, 0.28), rng.randf() * TAU, rng.randf_range(-0.28, 0.28))
			_place(mesh, shape, Transform3D(Basis.from_euler(lean).scaled(Vector3.ONE * rng.randf_range(0.42, 0.72)), at - Vector3.UP * 0.12))


func _place(mesh: Mesh, shape: Shape3D, at: Transform3D) -> void:
	var stone := MeshInstance3D.new()
	stone.mesh = mesh
	stone.transform = at
	stone.visibility_range_end = RANGE
	add_child(stone)
	var body := StaticBody3D.new()
	body.collision_layer = TerrainChunk.COLLISION_LAYERS
	body.collision_mask = 0
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	stone.add_child(body)
