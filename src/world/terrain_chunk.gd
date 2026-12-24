class_name TerrainChunk
extends Node3D
## Phần hiển thị và va chạm của một chunk. Được tái sử dụng: ẩn đi khi rời tầm, đổ dữ liệu mới khi cần.

const COLLISION_LAYERS := 0b1001 ## world + props
const BASIS_FLOATS: PackedInt32Array = [0, 1, 2, 4, 5, 6, 8, 9, 10] ## phần xoay và cỡ trong 12 số của một instance
const FAR_FINE_SHARE := 0.4 ## phần cỏ còn vẽ ở ô xa nhất

var coord: Vector2i
var lod := -1 ## LOD đang hiển thị, -1 = chưa có mesh
var wanted_lod := 0
var job: ChunkJob ## lượt dựng đang chạy, nếu có
var has_coarse := false
var has_fine := false
var held: Dictionary = {} ## Vector2i(slot, ô) -> bộ đệm của bụi còn ngoài tầm nhìn, chưa đưa lên GPU
var kept: Dictionary = {} ## cùng khoá: bản CPU để sửa từng cây; đọc ngược từ GPU sẽ khựng. Cỏ chỉ giữ khi ở gần
var plants: Dictionary = {} ## spot_key -> bản ghi trong ChunkJob: cây, gỗ, đá đang đứng
var refill_coarse := false ## dựng lại cây (vừa mọc lại) trong khi bản cũ vẫn hiện
var refill_fine := false ## dựng lại cỏ vì không còn bản CPU để sửa
var remesh := false ## đất vừa bị đào trong lúc đang dựng, hoặc ở LOD xa: phải dựng lại mesh
var trim: PlantTrim ## lượt dọn cỏ đang chạy, nếu có

var shades: PackedVector3Array = [] ## giữ lại để tô đất khi chunk đổi LOD

var _terrain := MeshInstance3D.new()
var _instances: Dictionary = {} ## Vector3i(slot, ô, lod) -> MultiMeshInstance3D
var _body: StaticBody3D
var _heights: PackedFloat32Array
var _ground: HeightMapShape3D ## null khi chưa có va chạm
var _height_range: Vector2
var _stumps: Array[Dictionary] = []
var _stump_view: StumpField


func _init() -> void:
	_terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_terrain)


func assign(p_coord: Vector2i) -> void:
	coord = p_coord
	position = Vector3(coord.x, 0, coord.y) * ChunkBuilder.SIZE
	visible = true


## Trả chunk về trạng thái trống để đưa vào kho.
func release() -> void:
	if job:
		job.cancelled = true
		job = null
	lod = -1
	has_coarse = false
	has_fine = false
	visible = false
	_terrain.mesh = null
	_heights = PackedFloat32Array()
	plants = {}
	_stumps = []
	if _stump_view:
		_stump_view.queue_free()
		_stump_view = null
	held.clear()
	kept.clear()
	refill_coarse = false
	refill_fine = false
	remesh = false
	trim = null
	set_solid(false, [])
	for mmi: MultiMeshInstance3D in _instances.values():
		mmi.visible = false # giữ bộ đệm cũ, lần dùng sau sẽ ghi đè


func apply_mesh(done: ChunkJob, material: Material) -> void:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, done.arrays)
	mesh.surface_set_material(0, material)
	_terrain.mesh = mesh
	_terrain.custom_aabb = AABB()
	lod = done.lod
	_height_range = Vector2(done.min_height, done.max_height)
	if lod == 0:
		_heights = done.heights


func apply_buffer(key: Vector2i, buffer: PackedFloat32Array, slot: ScatterSlot) -> void:
	held.erase(key)
	for l in slot.lods.size():
		var id := Vector3i(key.x, key.y, l)
		var mmi: MultiMeshInstance3D = _instances.get(id)
		if mmi == null:
			if buffer.is_empty():
				continue
			mmi = _new_instance(slot, l)
			_instances[id] = mmi
		var mm := mmi.multimesh
		mm.instance_count = buffer.size() / ChunkBuilder.FLOATS_PER_INSTANCE
		if buffer.is_empty():
			mmi.visible = false
			continue
		mm.buffer = buffer
		# Đặt AABB sẵn: engine khỏi quét lại toàn bộ instance.
		var size := float(ChunkBuilder.SIZE) / slot.cells()
		var corner := Vector3((key.y % slot.cells()) * size, _height_range.x, (key.y / slot.cells()) * size)
		var tall := slot.lods[l].get_aabb().end.y * slot.max_scale() + 1.0
		mmi.custom_aabb = AABB(corner, Vector3(size, _height_range.y - _height_range.x + tall, size)).grow(2.0)


## Cao độ một đỉnh lưới (toạ độ thế giới) nằm trong chunk này, đã tính đào đắp.
func corner_height(v: Vector2i) -> float:
	var local := v - coord * ChunkBuilder.SIZE
	return _heights[local.y * (ChunkBuilder.SIZE + 1) + local.x]


func raise_corners(changed: Dictionary[Vector2i, float]) -> void:
	const N := ChunkBuilder.SIZE
	for v in changed:
		var local := v - coord * N
		if local.x >= 0 and local.y >= 0 and local.x <= N and local.y <= N:
			_heights[local.y * (N + 1) + local.x] += changed[v]


## Ghi thẳng các đỉnh quanh area (đỉnh thế giới, tính cả hai mép) vào bộ đệm GPU và lưới va chạm: dựng lại cả mesh thì khựng.
func reshape(area: Rect2i, corner: Callable) -> void:
	const N := ChunkBuilder.SIZE
	const SIDE := N + 1
	var mesh := _terrain.mesh as ArrayMesh
	var origin := coord * N
	var from := (area.position - origin - Vector2i.ONE).clampi(0, N)
	var to := (area.end - origin + Vector2i.ONE).clampi(0, N)
	var wide := to.x - from.x + 1
	var rid := mesh.get_rid()
	var normals_at := mesh.surface_get_array_len(0) * 12 # bộ đệm đỉnh: mọi vị trí trước, rồi pháp tuyến gói 2 x 16 bit
	var hem := Vector3(0, ChunkBuilder.hem(1), 0)
	var height := func(i: int, j: int) -> float:
		return _heights[j * SIDE + i] if i >= 0 and j >= 0 and i <= N and j <= N else corner.call(origin + Vector2i(i, j))
	for j in range(from.y, to.y + 1):
		var points := PackedVector3Array()
		var normals := PackedByteArray()
		normals.resize(wide * 4)
		for i in range(from.x, to.x + 1):
			var h := _heights[j * SIDE + i]
			_height_range = Vector2(minf(_height_range.x, h - hem.y), maxf(_height_range.y, h))
			points.append(Vector3(i, h, j))
			var n := Vector3(height.call(i - 1, j) - height.call(i + 1, j), 2.0, height.call(i, j - 1) - height.call(i, j + 1)).normalized().octahedron_encode()
			normals.encode_u16((i - from.x) * 4, roundi(n.x * 65535.0))
			normals.encode_u16((i - from.x) * 4 + 2, roundi(n.y * 65535.0))
		var first := j * SIDE + from.x
		RenderingServer.mesh_surface_update_vertex_region(rid, 0, first * 12, points.to_byte_array())
		RenderingServer.mesh_surface_update_vertex_region(rid, 0, normals_at + first * 4, normals)
		for i in range(from.x, to.x + 1): # váy ở mép đi theo
			if i > 0 and i < N and j > 0 and j < N:
				continue
			for edge in 4:
				var along := i if edge < 2 else j
				if ChunkBuilder._edge_index(edge, along, N) != j * SIDE + i:
					continue
				var k := SIDE * SIDE + edge * SIDE + along
				RenderingServer.mesh_surface_update_vertex_region(rid, 0, k * 12, PackedVector3Array([points[i - from.x] - hem]).to_byte_array())
				RenderingServer.mesh_surface_update_vertex_region(rid, 0, normals_at + k * 4, normals.slice((i - from.x) * 4, (i - from.x) * 4 + 4))
	_terrain.custom_aabb = AABB(Vector3(0, _height_range.x, 0), Vector3(N, _height_range.y - _height_range.x, N))
	if _ground:
		_ground.map_data = _heights


## Cỏ ở chunk xa không ai dọn; bỏ bản CPU cho nhẹ RAM. Bụi còn chờ lên GPU thì vẫn nằm trong held.
func forget_fine(slots: Array[ScatterSlot]) -> void:
	for key: Vector2i in kept.keys():
		if slots[key.x].is_fine():
			kept.erase(key)


## Dựng lại hướng của một cây (rung khi bị chém). turn = Basis() là đứng yên như cũ.
func pose(rec: Dictionary, turn: Basis, slots: Array[ScatterSlot]) -> void:
	var size: float = rec.scale
	_write(rec, turn * (rec.basis as Basis) * Basis.from_scale(Vector3.ONE * size), slots)


## Cây hoặc đá biến khỏi bộ rải và hết va chạm ngay lập tức.
func fell(rec: Dictionary, slots: Array[ScatterSlot], mask: PackedByteArray) -> void:
	_write(rec, Basis.from_scale(Vector3.ZERO), slots)
	plants.erase(rec.key)
	if _body and rec.has("owner"):
		_body.remove_shape_owner(rec.owner)
	if StumpField.KINDS.has(slots[rec.slot].id):
		_stumps.append(rec)
		refresh_stumps(slots, mask)


func erase(key: Vector2i, gone: PackedInt32Array, slot: ScatterSlot) -> void:
	if not kept.has(key):
		return
	var buffer: PackedFloat32Array = kept[key]
	for i in gone:
		var at := i * ChunkBuilder.FLOATS_PER_INSTANCE
		for k: int in BASIS_FLOATS:
			buffer[at + k] = 0.0
	kept[key] = buffer
	_upload(key, buffer, slot.lods.size())
	if slot.def.collision_height >= 2.5 and not slot.is_fine(): # cây non cũng nằm trong danh sách chặt được
		for rec: Dictionary in plants.values():
			if rec.slot == key.x and gone.has(rec.index):
				plants.erase(rec.key)


func refresh_stumps(slots: Array[ScatterSlot], mask: PackedByteArray) -> void:
	if _stumps.is_empty() and _stump_view == null:
		return
	if _stump_view == null:
		_stump_view = StumpField.new()
		add_child(_stump_view)
	_stump_view.refill(_stumps, slots, mask)


func _write(rec: Dictionary, shape: Basis, slots: Array[ScatterSlot]) -> void:
	var key := Vector2i(rec.slot, 0)
	if not kept.has(key):
		return
	var buffer: PackedFloat32Array = kept[key]
	var at: int = rec.index * ChunkBuilder.FLOATS_PER_INSTANCE
	for row in 3:
		buffer[at + row * 4] = shape.x[row]
		buffer[at + row * 4 + 1] = shape.y[row]
		buffer[at + row * 4 + 2] = shape.z[row]
	kept[key] = buffer
	_upload(key, buffer, slots[rec.slot].lods.size())


func _upload(key: Vector2i, buffer: PackedFloat32Array, lods: int) -> void:
	if held.has(key):
		held[key] = buffer
		return
	for l in lods:
		var mmi: MultiMeshInstance3D = _instances.get(Vector3i(key.x, key.y, l))
		if mmi and mmi.multimesh.instance_count * ChunkBuilder.FLOATS_PER_INSTANCE == buffer.size():
			mmi.multimesh.buffer = buffer


func _new_instance(slot: ScatterSlot, l: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = slot.lods[l]
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_ON if slot.casts_shadow(l)
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	add_child(mmi)
	return mmi


func finish_scatter(done: ChunkJob, slots: Array[ScatterSlot]) -> void:
	if done.with_coarse:
		has_coarse = true
		refill_coarse = false
		plants = {}
		for plant in done.colliders + done.saplings:
			plants[plant.key] = plant
		_stumps = done.stumps
		refresh_stumps(slots, done.cleared)
		shades = done.shades
	if done.with_fine:
		has_fine = true
		refill_fine = false


func update_visibility(focus: Vector2, slots: Array[ScatterSlot], view: float, grass: float) -> void:
	for id: Vector3i in _instances:
		_update_group(id, focus, slots[id.x], view, grass)


## Như trên nhưng chỉ cho một ô vừa đổ dữ liệu.
func update_cell(key: Vector2i, focus: Vector2, slot: ScatterSlot, view: float, grass: float) -> void:
	for l in slot.lods.size():
		var id := Vector3i(key.x, key.y, l)
		if _instances.has(id):
			_update_group(id, focus, slot, view, grass)


## Tắt hẳn nhóm ngoài tầm LOD để đỡ draw call; phần chọn từng cây nằm trong shader.
func _update_group(id: Vector3i, focus: Vector2, slot: ScatterSlot, view: float, grass: float) -> void:
	var mmi: MultiMeshInstance3D = _instances[id]
	var count := mmi.multimesh.instance_count if _is_filled(slot) and not held.has(Vector2i(id.x, id.y)) else 0
	var size := float(ChunkBuilder.SIZE) / slot.cells()
	var corner := Vector2(position.x, position.z) + Vector2(id.y % slot.cells(), id.y / slot.cells()) * size
	var rel := focus - corner
	var near := rel.distance_to(rel.clamp(Vector2.ZERO, Vector2(size, size)))
	var far := near + size * 1.42
	var split := slot.def.lod_distance * view
	var margin := 12.0 # camera lệch khỏi nhân vật
	var on := count > 0 and near < slot.def.view_distance * view + margin
	if slot.lods.size() > 1:
		on = on and (near < split + margin if id.z == 0 else far > split - margin)
	mmi.visible = on
	if on and slot.is_fine():
		# Khóm đã trộn ngẫu nhiên nên bớt dần theo khoảng cách vẫn đều; từng ít một, mắt khó thấy.
		var thin := lerpf(1.0, FAR_FINE_SHARE, smoothstep(12.0, 48.0, near / view))
		mmi.multimesh.visible_instance_count = ceili(count * grass * thin)


func can_be_solid() -> bool:
	return lod == 0 and not _heights.is_empty() and has_coarse


func is_solid() -> bool:
	return _body != null


## Va chạm chỉ tồn tại quanh người chơi: heightfield + trụ cho cây, đá.
func set_solid(on: bool, slots: Array[ScatterSlot]) -> void:
	if not on:
		if _body:
			_body.queue_free()
			_body = null
			_ground = null
		return
	if _body:
		return
	_body = StaticBody3D.new()
	_body.collision_layer = COLLISION_LAYERS
	_body.collision_mask = 0
	var side := ChunkBuilder.SIZE + 1
	var ground := HeightMapShape3D.new()
	ground.map_width = side
	ground.map_depth = side
	ground.map_data = _heights
	_ground = ground
	_add_shape(ground, Vector3(1, 0, 1) * ChunkBuilder.SIZE * 0.5)
	for c: Dictionary in plants.values():
		var def := slots[c.slot].def
		if def.collision_radius == 0.0:
			continue
		var height: float = def.collision_height * c.scale
		if def.collision_length > 0.0:
			var box := BoxShape3D.new()
			box.size = Vector3(def.collision_radius * 2.0 * c.scale, height, def.collision_length * c.scale)
			c.owner = _add_shape(box, c.position + c.basis.y * height * 0.5, c.basis)
			continue
		if def.collision_posts:
			for post in def.collision_posts:
				var pillar := CylinderShape3D.new()
				pillar.radius = post.z * c.scale
				pillar.height = height
				_add_shape(pillar, c.position + (c.basis as Basis) * Vector3(post.x, 0, post.y) * c.scale + Vector3.UP * height * 0.5)
			continue
		var shape := CylinderShape3D.new()
		shape.radius = def.collision_radius * c.scale
		shape.height = height
		c.owner = _add_shape(shape, c.position + Vector3.UP * height * 0.5)
	add_child(_body)


func _add_shape(shape: Shape3D, at: Vector3, turn := Basis()) -> int:
	var id := _body.create_shape_owner(_body)
	_body.shape_owner_set_transform(id, Transform3D(turn, at))
	_body.shape_owner_add_shape(id, shape)
	return id


## Chunk lấy từ kho còn giữ bộ đệm cũ; chỉ tin khi đã được đổ dữ liệu mới.
func _is_filled(slot: ScatterSlot) -> bool:
	return has_fine if slot.is_fine() else has_coarse


func instance_total(slots: Array[ScatterSlot]) -> int:
	var total := 0
	for id: Vector3i in _instances:
		if id.z == 0 and _is_filled(slots[id.x]) and not held.has(Vector2i(id.x, id.y)):
			total += (_instances[id] as MultiMeshInstance3D).multimesh.instance_count
	for buffer: PackedFloat32Array in held.values():
		total += buffer.size() / ChunkBuilder.FLOATS_PER_INSTANCE
	return total
