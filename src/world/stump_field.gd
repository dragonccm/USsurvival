class_name StumpField
extends Node3D
## Gốc cây vừa đốn trong một chunk, mỗi loại vỏ một MultiMesh.

const VIEW := 90.0

static var _meshes: Dictionary[StringName, Mesh] = {}


## Cây nào để lại gốc: {bán kính mặt cắt, chiều cao, vỏ} ở cỡ 1. Cây non mảnh quá, chặt là hết.
const KINDS := {
	&"pine_a": {"radius": 0.215, "height": 0.40, "bark": &"stump_pine"},
	&"pine_b": {"radius": 0.265, "height": 0.45, "bark": &"stump_pine"},
	&"pine_bent": {"radius": 0.24, "height": 0.35, "bark": &"stump_pine"},
	&"pine_old": {"radius": 0.80, "height": 0.70, "bark": &"stump_pine"},
	&"birch": {"radius": 0.165, "height": 0.36, "bark": &"stump_birch"},
}


## part: "lod0" là gốc, "cap" là mặt cắt gắn dưới thân đổ. Tìm theo tên vì glb xếp mesh theo bảng chữ cái.
static func part_of(bark: StringName, part: String) -> Mesh:
	for mesh in ScatterLibrary.load_parts("res://assets/models/%s.glb" % bark):
		if mesh.resource_name.ends_with("_" + part):
			return mesh
	push_error("StumpField: %s thiếu mesh %s" % [bark, part])
	return null


## Nạp ở lần đầu, lúc dựng thế giới.
static func mesh_of(bark: StringName) -> Mesh:
	if not _meshes.has(bark):
		var mesh := part_of(bark, "lod0")
		var mat := ScatterLibrary.convert_material(mesh.surface_get_material(0) as BaseMaterial3D, false, false)
		mat.set_shader_parameter("bend", 0.0)
		mat.set_shader_parameter("lod_max", VIEW)
		mat.set_shader_parameter("shrink_from", VIEW * 0.85)
		mesh.surface_set_material(0, mat)
		_meshes[bark] = mesh
	return _meshes[bark]


## stumps: bản ghi cây như trong ChunkJob; mask: chỗ đã dọn thì gốc cũng biến mất.
func refill(stumps: Array[Dictionary], slots: Array[ScatterSlot], mask: PackedByteArray) -> void:
	for child in get_children():
		child.queue_free()
	var by_bark: Dictionary[StringName, Array] = {}
	for rec in stumps:
		var kind: Dictionary = KINDS.get(slots[rec.slot].id, {})
		var at: Vector3 = rec.position
		if kind.is_empty() or ClearMask.touches(mask, at.x, at.z, 0.3):
			continue
		var wide: float = kind.radius * rec.scale
		var pose := Transform3D((rec.basis as Basis) * Basis.from_scale(Vector3(wide, kind.height * rec.scale, wide)), at)
		if not by_bark.has(kind.bark):
			by_bark[kind.bark] = []
		by_bark[kind.bark].append(pose)
	for bark in by_bark:
		var poses: Array = by_bark[bark]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh_of(bark)
		mm.instance_count = poses.size()
		for i in poses.size():
			mm.set_instance_transform(i, poses[i])
		var view := MultiMeshInstance3D.new()
		view.multimesh = mm
		add_child(view)
