extends SceneTree
## Kiểm thử mô-đun thế giới: tools/dev/gd.sh -s res://tests/test_world.gd
## World phụ thuộc autoload nên chỉ nạp (load) sau khung đầu tiên, không tham chiếu tĩnh.

const SEEDS: Array[int] = [1, 1337, 90210]

var _failed := 0
var _checks := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	for s in SEEDS:
		_test_generator(s)
	for s: int in [1, 2, 3, 4, 5, 6, 7, 1337]:
		_test_landscape(s)
	_test_determinism()
	_test_mesh_matches_height()
	_test_level_ground()
	_test_ground_shade()
	_test_waves()
	_test_palette_and_flora()
	await _test_streaming()
	print("test_world: %d kiểm tra, %d lỗi" % [_checks, _failed])
	quit(1 if _failed > 0 else 0)


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		printerr("LỖI: ", what)


func _biomes() -> Array[BiomeDef]:
	var out: Array[BiomeDef] = []
	for id in ["meadow", "forest", "highland"]:
		out.append(load("res://data/biomes/%s.tres" % id))
	return out


func _builder(island_seed: int) -> ChunkBuilder:
	var biomes := _biomes()
	return ChunkBuilder.new(IslandGenerator.new(island_seed), biomes, ScatterLibrary.new(biomes).slots)


func _build(builder: ChunkBuilder, coord: Vector2i, lod: int) -> ChunkJob:
	var job := ChunkJob.new()
	job.coord = coord
	job.lod = lod
	job.with_coarse = true
	job.with_fine = lod == 0
	builder.build(job)
	return job


func _test_generator(s: int) -> void:
	var gen := IslandGenerator.new(s)
	var spawn := gen.spawn_point()
	_check(spawn.y > 2.0 and spawn.y < 25.0, "seed %d: điểm xuất phát phải trên cạn (y=%.2f)" % [s, spawn.y])
	_check(rad_to_deg(acos(gen.normal(spawn.x, spawn.z).y)) < 25.0, "seed %d: điểm xuất phát quá dốc" % s)
	# Đường từ điểm xuất phát tới tàn tích phải đi bộ được.
	var steepest := 0.0
	for i in 28:
		var p := Vector2(spawn.x, spawn.z).lerp(gen.ruin_center, i / 27.0)
		steepest = maxf(steepest, rad_to_deg(acos(gen.normal(p.x, p.y).y)))
	_check(steepest < 35.0, "seed %d: đường tới tàn tích dốc %.1f độ" % [s, steepest])
	var sea := 0
	for i in 48:
		var p := Vector2.from_angle(i * TAU / 48.0) * 480.0
		if gen.land_at(p.x, p.y) != &"island":
			continue
		sea += 1
		_check(gen.height(p.x, p.y) < -1.0, "seed %d: ngoài khơi phải là biển" % s)
	_check(sea >= 20, "seed %d: không còn đủ biển quanh đảo (%d điểm)" % [s, sea])
	var land := 0
	var peak := 0.0
	for z in range(-400, 400, 10):
		for x in range(-400, 400, 10):
			var h := gen.height(x, z)
			land += 1 if h > 0.0 else 0
			peak = maxf(peak, h)
	_check(land * 100 > 120000 and land * 100 < 450000, "seed %d: diện tích đất %d m2" % [s, land * 100])
	_check(peak > 35.0, "seed %d: thiếu vùng cao (đỉnh %.1f m)" % [s, peak])


## Đất phải đi được, có trảng để dựng nhà, và Yggdrasil luôn nhìn thấy được từ điểm xuất phát.
func _test_landscape(s: int) -> void:
	const HALF := 440
	const STEP := 4
	const N := HALF * 2 / STEP
	var gen := IslandGenerator.new(s)
	var h := PackedFloat32Array()
	h.resize(N * N)
	for k in N * N:
		h[k] = gen.height(k % N * STEP - HALF, k / N * STEP - HALF)
	var land := 0
	var steep := 0
	var wood := 0.0
	var glades := 0
	var hills := 0
	for j in range(4, N - 4):
		for i in range(4, N - 4):
			var k := j * N + i
			if h[k] < 1.0:
				continue
			land += 1
			hills += 1 if h[k] > 18.0 else 0
			steep += 1 if Vector2(h[k + 1] - h[k - 1], h[k + N] - h[k - N]).length() / (2.0 * STEP) > tan(deg_to_rad(35.0)) else 0
			var w := gen.biome_weights(i * STEP - HALF, j * STEP - HALF)
			wood += w.y
			# Trảng: đồng cỏ có vòng 16 m quanh nó chênh không quá 1.6 m.
			if w.x > 0.6 and i % 4 == 0 and j % 4 == 0:
				var rise := 0.0
				for q: int in [4, -4, 4 * N, -4 * N, 3 * N + 3, 3 * N - 3, -3 * N + 3, -3 * N - 3]:
					rise = maxf(rise, absf(h[k + q] - h[k]))
				glades += 1 if rise < 1.6 else 0
	_check(steep < land * 0.25, "seed %d: %.0f%% đất dốc quá 35 độ" % [s, 100.0 * steep / land])
	_check(wood > land * 0.5, "seed %d: rừng chỉ phủ %.0f%%" % [s, 100.0 * wood / land])
	_check(hills > land * 0.15, "seed %d: đồi chỉ chiếm %.0f%%" % [s, 100.0 * hills / land])
	_check(glades >= 25, "seed %d: thiếu trảng phẳng (%d ô)" % [s, glades])
	var spawn := gen.spawn_point()
	var start := (int(spawn.z) + HALF) / STEP * N + (int(spawn.x) + HALF) / STEP
	var reach := _flood(h, N, STEP, start, false)
	var home := _flood(h, N, STEP, start, true)
	var stuck := 0
	for k in N * N:
		stuck += 1 if h[k] > 0.5 and reach[k] and not home[k] else 0
	_check(stuck == 0, "seed %d: %d ô rơi xuống được mà không leo ra được" % [s, stuck])
	var highest := 0.0
	for step in range(6, 100):
		var p := Vector2(spawn.x, spawn.z) + IslandGenerator.TREE_DIR * step * 3.0
		highest = maxf(highest, rad_to_deg(atan2(gen.height(p.x, p.y) - spawn.y - 1.6, step * 3.0)))
	_check(highest < 5.0, "seed %d: đất che chân Yggdrasil (%.1f độ)" % [s, highest])
	var backdrop: MeshInstance3D = load("res://src/world/backdrop.gd").new()
	backdrop.setup(gen)
	var verts: PackedVector3Array = backdrop.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	_check(verts.size() / 3 <= 6000 and verts.size() / 3 > 3000, "seed %d: núi xa %d tam giác" % [s, verts.size() / 3])
	var blocked := 0
	for v in verts:
		var flat := Vector2(v.x, v.z)
		_check_quiet(flat.length() > 560.0, "núi xa lấn vào đảo")
		blocked += 1 if v.y > 5.0 and absf((flat - gen.ruin_center).angle_to(IslandGenerator.TREE_DIR)) < 0.17 else 0
	_check(blocked == 0, "seed %d: núi xa chắn cửa vịnh trước Yggdrasil" % s)
	backdrop.free()


## Như _check nhưng chỉ đếm khi hỏng, cho vòng lặp hàng nghìn lần.
func _check_quiet(ok: bool, what: String) -> void:
	if not ok:
		_check(false, what)


## Các ô tới được từ start khi chỉ leo được dốc 45 độ; reverse: các ô đi về được start.
func _flood(h: PackedFloat32Array, n: int, step: int, start: int, reverse: bool) -> PackedByteArray:
	var seen := PackedByteArray()
	seen.resize(n * n)
	seen[start] = 1
	var stack: Array[int] = [start]
	while not stack.is_empty():
		var k: int = stack.pop_back()
		if k % n in [0, n - 1] or k < n or k >= n * (n - 1):
			continue
		for q: int in [k + 1, k - 1, k + n, k - n]:
			var climb := h[k] - h[q] if reverse else h[q] - h[k]
			if seen[q] or climb > step:
				continue
			seen[q] = 1
			stack.append(q)
	return seen


func _test_determinism() -> void:
	var a := _build(_builder(1337), Vector2i(-1, -2), 0)
	var b := _build(_builder(1337), Vector2i(-1, -2), 0)
	var c := _build(_builder(1338), Vector2i(-1, -2), 0)
	_check(a.arrays[Mesh.ARRAY_VERTEX] == b.arrays[Mesh.ARRAY_VERTEX], "cùng seed phải ra cùng mesh")
	_check(a.buffers == b.buffers, "cùng seed phải ra cùng vị trí cây cỏ")
	_check(a.arrays[Mesh.ARRAY_VERTEX] != c.arrays[Mesh.ARRAY_VERTEX], "khác seed phải ra đảo khác")
	var total := 0
	for buffer: PackedFloat32Array in a.buffers.values():
		_check(buffer.size() % ChunkBuilder.FLOATS_PER_INSTANCE == 0, "bộ đệm instance lệch cỡ")
		total += buffer.size() / ChunkBuilder.FLOATS_PER_INSTANCE
	_check(total > 100, "chunk trên cạn phải có cây cỏ (%d)" % total)


func _test_mesh_matches_height() -> void:
	var builder := _builder(1337)
	var gen := builder.generator
	for lod in 4:
		var step := ChunkBuilder.LOD_STEPS[lod]
		var n := ChunkBuilder.SIZE / step
		var left := _build(builder, Vector2i(-2, -2), lod)
		var right := _build(builder, Vector2i(-1, -2), lod)
		var lv: PackedVector3Array = left.arrays[Mesh.ARRAY_VERTEX]
		var rv: PackedVector3Array = right.arrays[Mesh.ARRAY_VERTEX]
		var ln: PackedVector3Array = left.arrays[Mesh.ARRAY_NORMAL]
		var rn: PackedVector3Array = right.arrays[Mesh.ARRAY_NORMAL]
		var worst := 0.0
		for k in (n + 1) * (n + 1):
			var v := lv[k]
			worst = maxf(worst, absf(v.y - gen.height(v.x - 128.0, v.z - 128.0)))
		_check(worst < 0.001, "LOD%d: đỉnh lệch hàm độ cao %.4f" % [lod, worst])
		var gap := 0.0
		var bend := 0.0
		for j in n + 1:
			gap = maxf(gap, absf(lv[j * (n + 1) + n].y - rv[j * (n + 1)].y))
			bend = maxf(bend, ln[j * (n + 1) + n].distance_to(rn[j * (n + 1)]))
		_check(gap < 0.0001 and bend < 0.001, "LOD%d: mép chunk hở %.4f, pháp tuyến lệch %.4f" % [lod, gap, bend])
	var surface_error := 0.0
	for k in 50:
		var x := -100.0 + k * 1.37
		var z := -90.0 + k * 0.73
		surface_error = maxf(surface_error, absf(gen.surface_height(x, z) - gen.height(x, z)))
	_check(surface_error < 0.5, "surface_height lệch xa hàm gốc: %.3f" % surface_error)


## Nền trại phẳng tuyệt đối trên mọi đảo, mép không thành vách.
func _test_level_ground() -> void:
	const PAD := 4.3 # Camp.CLEARING; gọi thẳng Camp thì kéo theo autoload chưa có
	for s in [1, 4, 1337]:
		var gen := IslandGenerator.new(s)
		var at: Vector3 = load("res://src/camp/camp_site.gd").find(gen).at
		gen.pads.append(Vector4(at.x, at.z, at.y, PAD))
		var uneven := 0.0
		var steeper := 0.0 # mép nền dốc hơn đất tự nhiên quanh đó bao nhiêu
		var natural := 0.0
		for i in 600:
			var out := Vector2.from_angle(i * 2.4) * (PAD * 2.8 * sqrt(i / 600.0))
			var x := at.x + out.x
			var z := at.z + out.y
			if out.length() < PAD:
				uneven = maxf(uneven, absf(gen.height(x, z) - at.y))
			steeper = maxf(steeper, _slope(gen.height, x, z))
			natural = maxf(natural, _slope(gen._shaped_height, x, z))
		_check(uneven < 0.01, "seed %d: nền trại lệch %.2f m" % [s, uneven])
		_check(steeper < tan(deg_to_rad(50.0)), "seed %d: mép nền dốc %.2f, đất tự nhiên %.2f" % [s, steeper, natural])


func _slope(height: Callable, x: float, z: float) -> float:
	return Vector2(height.call(x + 0.5, z) - height.call(x - 0.5, z), height.call(x, z + 0.5) - height.call(x, z - 0.5)).length()


## Đất dưới gốc cây sẫm hơn, và vẫn sẫm đúng như vậy khi chunk được dựng lại mà không gieo cây lần nữa.
func _test_ground_shade() -> void:
	var builder := _builder(1337)
	var bare := ChunkJob.new()
	var shaded := ChunkJob.new()
	shaded.shades = [Vector3(32, 32, 3)]
	for job: ChunkJob in [bare, shaded]:
		job.coord = Vector2i(-1, -2)
		builder.build(job)
	var a: PackedColorArray = bare.arrays[Mesh.ARRAY_COLOR]
	var b: PackedColorArray = shaded.arrays[Mesh.ARRAY_COLOR]
	var trunk := 32 * (ChunkBuilder.SIZE + 1) + 32
	_check(b[trunk].g < a[trunk].g * 0.7 and b[trunk].a > 0.8, "đất dưới gốc cây không sẫm lại")
	_check(b[trunk + 4].is_equal_approx(a[trunk + 4]) and b[0].is_equal_approx(a[0]), "vệt sẫm lan quá tán cây")


func _test_waves() -> void:
	var gen := IslandGenerator.new(1337)
	var waves := OceanWaves.new(gen)
	waves.advance(3.0, 0.6, 1.0)
	var lo := INF
	var hi := -INF
	var inverse_error := 0.0
	var count := 0
	for i in 900:
		var p := Vector2(430.0 + i % 30 * 9.7, -180.0 + i / 30 * 12.0)
		if waves.floor_height(p) > -OceanWaves.FULL_DEPTH - 1.0:
			continue
		count += 1
		var h := waves.height_at(p.x, p.y)
		lo = minf(lo, h)
		hi = maxf(hi, h)
		# Đỉnh lưới dịch tới đâu thì height_at tại đó phải trả đúng độ cao của nó.
		var o := waves.offset(p)
		inverse_error = maxf(inverse_error, absf(waves.height_at(p.x + o.x, p.y + o.z) - o.y))
		if count >= 400:
			break
	var limit := 0.0
	for a in OceanWaves.AMPLITUDES:
		limit += a
	_check(hi <= limit and lo >= -limit and hi - lo > 0.6, "sóng bão ngoài khoảng: %.2f..%.2f" % [lo, hi])
	_check(inverse_error < 0.03, "nghịch đảo Gerstner lệch %.4f m" % inverse_error)
	waves.advance(0.0, 0.6, 0.0)
	_check(absf(waves.height_at(450, 0)) < limit * OceanWaves.CALM + 0.001, "lặng gió mà sóng vẫn cao")
	_check(absf(waves.floor_height(Vector2(-90, -130)) - gen.height(-90, -130)) < 1.5, "bản đồ độ sâu lệch địa hình")


func _test_palette_and_flora() -> void:
	for stops: Array[Color] in [DayPalette.ZENITH, DayPalette.HORIZON, DayPalette.GLOW, DayPalette.SUN, DayPalette.AMBIENT, DayPalette.FILL]:
		_check(stops.size() == DayPalette.HEIGHTS.size(), "bảng màu lệch số mốc độ cao mặt trời")
	# Đêm phải còn đọc được: ánh trời không bao giờ tụt về đen.
	for hour in 24:
		var c := DayPalette.sample(DayPalette.AMBIENT, DayPalette.sun_direction(hour).y)
		_check(c.get_luminance() > 0.2, "%d giờ: ánh trời quá tối (%.2f)" % [hour, c.get_luminance()])
	var library := ScatterLibrary.new(_biomes())
	var seen: Array[StringName] = []
	for slot in library.slots:
		seen.append(slot.id)
		if slot.id in [&"flowers", &"heather", &"moonbell", &"glowcap"]:
			var mat := slot.lods[0].surface_get_material(0) as ShaderMaterial
			_check(mat.get_shader_parameter("emission_tex") != null, "%s mất texture phát sáng" % slot.id)
	for id: StringName in [&"flowers", &"heather", &"moonbell", &"glowcap"]:
		_check(seen.has(id), "thiếu loài %s" % id)


func _wait_idle(world: Node3D) -> bool:
	for i in 1500:
		await process_frame
		if world.stats().pending == 0:
			return true
	return false


func _test_streaming() -> void:
	var world: Node3D = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	root.add_child(world)
	var state := WorldState.new()
	state.world_seed = 1337
	var ready_count := [0]
	world.ready_to_play.connect(func() -> void: ready_count[0] += 1)
	world.setup(state)
	var focus := Node3D.new()
	root.add_child(focus)
	focus.position = world.spawn_point()
	world.set_focus(focus)
	_check(await _wait_idle(world), "nạp chunk không kết thúc")
	_check(ready_count[0] == 1, "ready_to_play phải phát đúng một lần (%d)" % ready_count[0])
	var first: Dictionary = world.stats()
	_check(first.chunks > 40 and first.instances > 1000, "nạp quá ít: %s" % first)

	# Va chạm phải trùng mặt đất mà height_at trả về.
	await physics_frame
	await physics_frame
	var space := world.get_world_3d().direct_space_state
	var worst := 0.0
	var hits := 0
	for i in 60:
		var x: float = focus.position.x + (i % 10) * 1.33 - 6.0
		var z: float = focus.position.z + (i / 10) * 1.71 - 5.0
		var ground: float = world.height_at(x, z)
		var query := PhysicsRayQueryParameters3D.create(Vector3(x, ground + 0.6, z), Vector3(x, ground - 2.0, z), 1)
		var hit := space.intersect_ray(query)
		if not hit.is_empty() and hit.position.y < ground + 0.3:
			hits += 1
			worst = maxf(worst, absf(hit.position.y - ground))
	_check(hits > 45, "tia bắn xuống không chạm đất (%d/60)" % hits)
	_check(worst < 0.02, "va chạm lệch height_at %.3f m" % worst)

	# Dịch chuyển liên tục khi job còn chạy: chunk bị bỏ giữa chừng không được để lại rác.
	for i in 30:
		focus.position = Vector3(cos(i * 1.7), 0, sin(i * 1.7)) * 300.0
		await process_frame
	focus.position = Vector3(2000, 0, 2000)
	_check(await _wait_idle(world), "không dứt sau khi rời đảo")
	_check(world.stats().chunks == 0, "rời đảo phải bỏ hết chunk (%s)" % world.stats())
	focus.position = world.spawn_point()
	_check(await _wait_idle(world), "nạp lại không kết thúc")
	var again: Dictionary = world.stats()
	_check(again.chunks == first.chunks and again.instances == first.instances, "nạp lại khác lần đầu: %s vs %s" % [again, first])

	for id in ["overcast", "fog", "storm", "blizzard", "clear"]:
		world.set_weather(StringName(id), true)
		await process_frame
		_check(state.weather_id == StringName(id), "set_weather không ghi vào state")
	# Thoát khi còn job đang chạy: _exit_tree phải chờ luồng phụ.
	focus.position = Vector3(-200, 0, 200)
	await process_frame
	world.queue_free()
	focus.queue_free()
	await process_frame
	await process_frame
