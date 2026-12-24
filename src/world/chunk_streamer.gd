class_name ChunkStreamer
extends Node3D
## Nạp/bỏ chunk quanh tâm nhìn. Luồng phụ dựng mảng dữ liệu, luồng chính đổ lên GPU theo ngân sách mỗi khung.

signal near_ready ## các chunk quanh tâm đã có mesh và va chạm

const LOD_RANGES: PackedFloat32Array = [84.0, 170.0, 300.0] ## khoảng cách tới mép chunk
const LOAD_RADIUS := 420.0
const UNLOAD_MARGIN := 40.0
const LOD_HYSTERESIS := 10.0
const SOLID_RADIUS := 20.0
const APPLY_BUDGET_USEC := 2000
const LOADING_BUDGET_USEC := 14000
const MAX_JOBS := 4
const REFRESH_BUDGET_USEC := 500
const REPLAN_DISTANCE := 6.0
const POOL_LIMIT := 24
const HOLD_MARGIN := 30.0 ## m, đưa bụi lên GPU sớm hơn lúc cần thấy chừng này

const REGROW_DISTANCE := 150.0 ## m; gần hơn thì người chơi sẽ thấy cây bật ra từ hư không
const REGROW_CHECK := 5.0 ## giây

var builder: ChunkBuilder
var ledger: PlantLedger
var soil: DugSoil
var view_scale := 1.0
var grass_scale := 1.0

var _terrain_material: ShaderMaterial
var _chunks: Dictionary = {} ## Vector2i -> TerrainChunk
var _pool: Array[TerrainChunk] = []
var _queue: Array[TerrainChunk] = [] ## chờ dựng
var _stale: Array[TerrainChunk] = [] ## cần tính lại LOD và ẩn/hiện, làm rải qua nhiều khung
var _running: Array[ChunkJob] = []
var _steps: Array[Callable] = [] ## việc của luồng chính, mỗi việc đủ nhỏ để không khựng khung
var _untrimmed: Dictionary[TerrainChunk, bool] = {} ## có chỗ vừa dọn mà cỏ chưa biết
var _trims: Array[PlantTrim] = []
var _regrow_wait := REGROW_CHECK
var _focus := Vector2(INF, INF)
var _ready_sent := false


func setup(p_builder: ChunkBuilder, material: ShaderMaterial, state: WorldState) -> void:
	builder = p_builder
	ledger = PlantLedger.new(state)
	soil = DugSoil.new(state)
	_terrain_material = material


func _exit_tree() -> void:
	# Phải chờ hết task: thoát khi luồng phụ còn đọc dữ liệu sẽ rò hoặc sập.
	for job in _running:
		job.cancelled = true
	for job in _running:
		WorkerThreadPool.wait_for_task_completion(job.task_id)
	for trim in _trims:
		WorkerThreadPool.wait_for_task_completion(trim.task_id)
	_running.clear()
	_trims.clear()
	_untrimmed.clear()
	_steps.clear()
	_stale.clear()


## Gọi mỗi khung với vị trí tâm nhìn.
func update_focus(at: Vector3) -> void:
	var p := Vector2(at.x, at.z)
	if not _focus.is_finite() or p.distance_to(_focus) > REPLAN_DISTANCE:
		_focus = p
		_replan()
	_refresh_stale(REFRESH_BUDGET_USEC if _ready_sent else LOADING_BUDGET_USEC)
	_collect()
	_collect_trims()
	_start_trims()
	_dispatch()
	_apply(APPLY_BUDGET_USEC if _ready_sent else LOADING_BUDGET_USEC)
	if not _ready_sent and _near_is_complete():
		_ready_sent = true
		near_ready.emit()


func clear_plants(at: Vector3, radius: float) -> void:
	for coord in ledger.clear(Vector2(at.x, at.z), radius):
		if _chunks.has(coord):
			_untrimmed[_chunks[coord]] = true


## Cây, gỗ, đá quanh một điểm, chưa xếp thứ tự.
func plants_near(at: Vector3, reach: float) -> Array[PlantSpot]:
	var out: Array[PlantSpot] = []
	var flat := Vector2(at.x, at.z)
	var from := Vector2i(((flat - Vector2.ONE * reach) / ChunkBuilder.SIZE).floor())
	var to := Vector2i(((flat + Vector2.ONE * reach) / ChunkBuilder.SIZE).floor())
	for z in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			var chunk := get_chunk(Vector2i(x, z))
			if chunk == null:
				continue
			var local := flat - Vector2(chunk.coord) * ChunkBuilder.SIZE
			for rec: Dictionary in chunk.plants.values():
				var p: Vector3 = rec.position
				if absf(p.x - local.x) > reach or absf(p.z - local.y) > reach:
					continue
				var spot := PlantSpot.new()
				spot.chunk = chunk
				spot.coord = chunk.coord
				spot.record = rec
				spot.slot = builder.slots[rec.slot]
				spot.position = chunk.position + p
				spot.size = rec.scale
				out.append(spot)
	return out


## Đào (depth > 0) hoặc đắp đất tại chỗ, thấy và chạm được ngay trong khung này. Trả về các đỉnh vừa đổi.
func dig(at: Vector2, radius: float, depth: float, locked: Callable) -> Dictionary[Vector2i, float]:
	var naturals: Dictionary[Vector2i, float] = {}
	var natural := func(v: Vector2i) -> float: # cao độ tự nhiên; nhớ lại vì soil đổi giữa chừng
		if not naturals.has(v):
			naturals[v] = _corner(v) - soil.offset(v)
		return naturals[v]
	var changed := soil.stroke(at, radius, depth, natural, locked)
	var coords := DugSoil.chunks_of(changed)
	for coord in coords:
		var chunk := get_chunk(coord)
		if chunk == null:
			continue
		if chunk.can_be_solid():
			chunk.raise_corners(changed)
		elif chunk.job == null and chunk.lod >= 0:
			chunk.remesh = true
			_enqueue(chunk)
	# Pháp tuyến ở mép cần cao độ của chunk bên cạnh, nên tính sau khi mọi chunk đã nhận cao độ mới.
	for coord in coords:
		var chunk := get_chunk(coord)
		if chunk and chunk.can_be_solid():
			chunk.reshape(coords[coord], _corner)
	return changed


## Cao độ một đỉnh lưới, đã tính đào đắp.
func _corner(v: Vector2i) -> float:
	var chunk := get_chunk(Vector2i((Vector2(v) / ChunkBuilder.SIZE).floor()))
	return chunk.corner_height(v) if chunk and chunk.can_be_solid() else builder.generator.height(v.x, v.y) + soil.offset(v)


func pose_plant(spot: PlantSpot, turn: Basis) -> void:
	if spot.is_live():
		spot.chunk.pose(spot.record, turn, builder.slots)


func fell_plant(spot: PlantSpot) -> void:
	if not spot.is_live():
		return
	ledger.fell(spot.record.key)
	spot.chunk.fell(spot.record, builder.slots, ledger.mask_of(spot.coord))


## Cây mọc lại ở nơi xa. Chunk chưa nạp thì chỉ cần xoá sổ, lần dựng sau tự có cây.
func update_regrowth(delta: float) -> void:
	_regrow_wait -= delta
	if _regrow_wait > 0.0 or not _focus.is_finite():
		return
	_regrow_wait = REGROW_CHECK
	for coord in ledger.felled_chunks():
		if _distance(coord) < REGROW_DISTANCE or not ledger.regrow(coord):
			continue
		var chunk := get_chunk(coord)
		if chunk and chunk.has_coarse:
			chunk.refill_coarse = true
			_enqueue(chunk)


## Đổi mức đồ hoạ: tính lại tầm nhìn, không cần dựng lại dữ liệu.
func refresh(view: float, grass: float) -> void:
	view_scale = view
	grass_scale = grass
	if _focus.is_finite():
		_replan()


## Bán kính chắc chắn đã phủ kín bằng chunk; đảo thô chỉ vẽ ngoài vùng này.
func covered_radius() -> float:
	var reach := LOAD_RADIUS * view_scale
	for chunk: TerrainChunk in _chunks.values():
		if chunk.lod < 0:
			reach = minf(reach, _distance(chunk.coord))
	return maxf(reach - REPLAN_DISTANCE, 1.0)


func stats() -> Dictionary:
	var instances := 0
	for chunk: TerrainChunk in _chunks.values():
		instances += chunk.instance_total(builder.slots)
	return {"chunks": _chunks.size(), "instances": instances, "pending": _queue.size() + _running.size() + _steps.size() + _stale.size() + _trims.size() + _untrimmed.size(), "pooled": _pool.size()}


func is_solid_at(point: Vector3) -> bool:
	var chunk := get_chunk(Vector2i((Vector2(point.x, point.z) / ChunkBuilder.SIZE).floor()))
	return chunk != null and chunk.is_solid()


func get_chunk(coord: Vector2i) -> TerrainChunk:
	return _chunks.get(coord)


func _distance(coord: Vector2i) -> float:
	var corner := Vector2(coord) * ChunkBuilder.SIZE
	var size := Vector2.ONE * ChunkBuilder.SIZE
	return _focus.distance_to((_focus - corner).clamp(Vector2.ZERO, size) + corner)


func _lod_for(distance: float, current: int) -> int:
	for i in LOD_RANGES.size():
		var limit := LOD_RANGES[i] * view_scale
		# Trễ ở ranh giới: đi qua đi lại không dựng lại liên tục.
		if current >= 0 and current <= i:
			limit += LOD_HYSTERESIS
		if distance < limit:
			return i
	return LOD_RANGES.size()


func _replan() -> void:
	var radius := LOAD_RADIUS * view_scale
	for coord: Vector2i in _chunks.keys():
		if _distance(coord) > radius + UNLOAD_MARGIN:
			_drop(coord)
	var reach := ceili(radius / ChunkBuilder.SIZE) + 1
	var center := Vector2i((_focus / ChunkBuilder.SIZE).floor())
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var coord := center + Vector2i(dx, dz)
			if _distance(coord) > radius:
				continue
			# Ngoài khơi chỉ có đáy biển phẳng, không cần chunk.
			if not builder.generator.has_ground((Vector2(coord) + Vector2(0.5, 0.5)) * ChunkBuilder.SIZE, ChunkBuilder.SIZE):
				continue
			if not _chunks.has(coord):
				_chunks[coord] = _acquire(coord)
	# Lấy từ cuối mảng: chunk sát người chơi đứng cuối để luôn có va chạm trước, kể cả khi FPS thấp.
	var near: Array[TerrainChunk] = []
	_stale.clear()
	for chunk: TerrainChunk in _chunks.values():
		if _distance(chunk.coord) < SOLID_RADIUS + REPLAN_DISTANCE:
			near.append(chunk)
		else:
			_stale.append(chunk)
	_stale.append_array(near)


func _refresh_stale(budget_usec: int) -> void:
	var start := Time.get_ticks_usec()
	while not _stale.is_empty() and Time.get_ticks_usec() - start < budget_usec:
		_refresh(_stale.pop_back())


func _refresh(chunk: TerrainChunk) -> void:
	var distance := _distance(chunk.coord)
	chunk.wanted_lod = _lod_for(distance, chunk.lod)
	if chunk.wanted_lod > 0:
		chunk.forget_fine(builder.slots)
	_enqueue(chunk)
	for key: Vector2i in chunk.held:
		if not _in_reach(chunk, key):
			continue
		var step := _step_held.bind(chunk, chunk.coord, key)
		if distance < SOLID_RADIUS:
			_steps.push_front(step)
		else:
			_steps.append(step)
	chunk.update_visibility(_focus, builder.slots, view_scale, grass_scale)
	if distance > SOLID_RADIUS + LOD_HYSTERESIS:
		chunk.set_solid(false, builder.slots)
	elif distance < SOLID_RADIUS and chunk.can_be_solid() and not chunk.is_solid():
		_steps.push_front(_step_solid.bind(chunk, chunk.coord))


func _enqueue(chunk: TerrainChunk) -> void:
	if chunk.job == null and _needs_work(chunk) and not _queue.has(chunk):
		_queue.append(chunk)


func _needs_work(chunk: TerrainChunk) -> bool:
	return (chunk.lod != chunk.wanted_lod or chunk.remesh or not chunk.has_coarse or chunk.refill_coarse
			or (chunk.wanted_lod == 0 and (not chunk.has_fine or chunk.refill_fine)))


func _acquire(coord: Vector2i) -> TerrainChunk:
	var chunk: TerrainChunk
	if _pool.is_empty():
		chunk = TerrainChunk.new()
		add_child(chunk)
	else:
		chunk = _pool.pop_back()
	chunk.assign(coord)
	return chunk


func _drop(coord: Vector2i) -> void:
	var chunk: TerrainChunk = _chunks[coord]
	_chunks.erase(coord)
	_queue.erase(chunk)
	_untrimmed.erase(chunk)
	chunk.release()
	if _pool.size() < POOL_LIMIT:
		_pool.append(chunk)
	else:
		chunk.queue_free()


func _dispatch() -> void:
	while _running.size() < MAX_JOBS and not _queue.is_empty():
		var chunk := _take_nearest()
		if not _needs_work(chunk): # đã đổi ý trong lúc chờ
			continue
		var job := ChunkJob.new()
		job.coord = chunk.coord
		job.lod = chunk.wanted_lod
		job.with_coarse = not chunk.has_coarse or chunk.refill_coarse
		job.with_fine = job.lod == 0 and (not chunk.has_fine or chunk.refill_fine)
		ledger.brief(job)
		soil.brief(job)
		if not job.with_coarse:
			job.shades = chunk.shades
		chunk.job = job
		job.task_id = WorkerThreadPool.add_task(builder.build.bind(job), false, "chunk")
		_running.append(job)


func _take_nearest() -> TerrainChunk:
	var best := 0
	for i in range(1, _queue.size()):
		if _distance(_queue[i].coord) < _distance(_queue[best].coord):
			best = i
	var chunk := _queue[best]
	_queue[best] = _queue[-1]
	_queue.pop_back()
	return chunk


func _collect() -> void:
	for i in range(_running.size() - 1, -1, -1):
		var job := _running[i]
		if not WorkerThreadPool.is_task_completed(job.task_id):
			continue
		WorkerThreadPool.wait_for_task_completion(job.task_id) # trả id về cho pool
		_running.remove_at(i)
		var chunk: TerrainChunk = _chunks.get(job.coord)
		# Chunk đã bị bỏ (và có thể tạo lại với job khác) trong lúc dựng: bỏ kết quả.
		if job.cancelled or chunk == null or chunk.job != job:
			continue
		# Đất và va chạm trước, cây cỏ lên GPU sau; chunk dưới chân chen lên đầu hàng.
		var first: Array[Callable] = [_step_mesh.bind(chunk, job), _step_finish.bind(chunk, job)]
		_steps = first + _steps if _distance(job.coord) < SOLID_RADIUS else _steps + first


func _start_trims() -> void:
	for chunk: TerrainChunk in _untrimmed.keys():
		if chunk.trim: # đợi lượt trước xong
			continue
		_untrimmed.erase(chunk)
		if not chunk.has_coarse: # lượt dựng tự chừa ra, hoặc _step_finish thấy lệch và gọi lại
			continue
		var trim := PlantTrim.new()
		trim.mask = ledger.mask_of(chunk.coord).duplicate()
		var has_grass := false
		for key: Vector2i in chunk.kept:
			var slot := builder.slots[key.x]
			has_grass = has_grass or slot.is_fine()
			if slot.is_fine() or slot.is_shrub():
				trim.buffers[key] = (chunk.kept[key] as PackedFloat32Array).duplicate()
				trim.spread[key.x] = 0.0 if slot.is_fine() else slot.footprint() * ChunkBuilder.CLEAR_SPREAD
		if chunk.has_fine and not has_grass:
			chunk.refill_fine = true
			_enqueue(chunk)
		chunk.refresh_stumps(builder.slots, trim.mask)
		chunk.trim = trim
		trim.task_id = WorkerThreadPool.add_task(trim.run, true, "trim")
		_trims.append(trim)


func _collect_trims() -> void:
	for i in range(_trims.size() - 1, -1, -1):
		var trim := _trims[i]
		if not WorkerThreadPool.is_task_completed(trim.task_id):
			continue
		WorkerThreadPool.wait_for_task_completion(trim.task_id)
		_trims.remove_at(i)
		for chunk: TerrainChunk in _chunks.values():
			if chunk.trim != trim: # chunk đã bị bỏ trong lúc quét
				continue
			chunk.trim = null
			for key in trim.gone:
				_steps.push_front(_step_erase.bind(chunk, chunk.coord, key, trim.gone[key]))


## Số thứ tự vẫn đúng dù chunk vừa được dựng lại: vị trí cây tất định, cây đã mất vẫn giữ chỗ.
func _step_erase(chunk: TerrainChunk, coord: Vector2i, key: Vector2i, gone: PackedInt32Array) -> void:
	if chunk.coord != coord or not chunk.visible:
		return
	chunk.erase(key, gone, builder.slots[key.x])


func _apply(budget_usec: int) -> void:
	var start := Time.get_ticks_usec()
	while not _steps.is_empty() and Time.get_ticks_usec() - start < budget_usec:
		var step: Callable = _steps.pop_front()
		# Chunk có thể đã bị giải phóng khi hạ mức đồ hoạ lúc việc còn xếp hàng.
		if is_instance_valid(step.get_bound_arguments()[0]):
			step.call()


func _step_mesh(chunk: TerrainChunk, job: ChunkJob) -> void:
	if chunk.job == job:
		chunk.apply_mesh(job, _terrain_material)
		# Người chơi vừa đào trong lúc luồng phụ dựng theo bản chụp cũ: dựng lại lần nữa.
		chunk.remesh = job.dug_version != soil.version_of(job.coord)


func _in_reach(chunk: TerrainChunk, key: Vector2i) -> bool:
	return _distance(chunk.coord) < builder.slots[key.x].def.view_distance * view_scale + HOLD_MARGIN


func _step_held(chunk: TerrainChunk, coord: Vector2i, key: Vector2i) -> void:
	if chunk.coord != coord or not chunk.held.has(key):
		return
	var slot := builder.slots[key.x]
	chunk.apply_buffer(key, chunk.held[key], slot)
	chunk.update_cell(key, _focus, slot, view_scale, grass_scale)


func _step_finish(chunk: TerrainChunk, job: ChunkJob) -> void:
	if chunk.job != job:
		return
	chunk.held.merge(job.buffers, true)
	chunk.kept.merge(job.buffers, true)
	chunk.finish_scatter(job, builder.slots)
	chunk.job = null
	# Người chơi có thể vừa đốn cây hoặc dọn nền trong lúc luồng phụ còn dựng theo bản chụp cũ.
	for key: Vector2i in ledger.felled_in(job.coord):
		if chunk.plants.has(key):
			chunk.fell(chunk.plants[key], builder.slots, ledger.mask_of(job.coord))
	if ledger.mask_of(job.coord) != job.cleared:
		_untrimmed[chunk] = true
	# Cập nhật ẩn/hiện, va chạm, và xếp hàng lại nếu người chơi đã đi tiếp trong lúc dựng.
	_refresh(chunk)


func _step_solid(chunk: TerrainChunk, coord: Vector2i) -> void:
	if chunk.coord == coord and chunk.visible and chunk.can_be_solid():
		chunk.set_solid(true, builder.slots)


## Đủ va chạm và cây cỏ quanh chân để mở màn.
func _near_is_complete() -> bool:
	for chunk: TerrainChunk in _chunks.values():
		if _distance(chunk.coord) > SOLID_RADIUS:
			continue
		if not chunk.is_solid() or chunk.held.keys().any(func(key: Vector2i) -> bool: return _in_reach(chunk, key)):
			return false
	return not _chunks.is_empty()
