class_name ChunkBuilder
extends RefCounted
## Dựng dữ liệu chunk (mesh, lưới va chạm, vị trí cây cỏ). Chỉ tính toán, không chạm node hay RID.

const SIZE := 64
const LOD_STEPS: PackedInt32Array = [1, 2, 4, 8]
const FLOATS_PER_INSTANCE := 16 ## 12 transform + 4 custom data
const BIOME_CELLS := 8
const GLADE_GRID := 88.0
const GLADE_RADII: PackedFloat32Array = [25.0, 20.0, 15.5]
const GLADE_TRIES := 10
const GLADE_RING := 1.35 ## vành bụi rậm bao quanh, tính theo bán kính trảng
const GLADE_RELIEF := 0.22 ## chênh cao tối đa / bán kính
const WIND_YAW := 0.7
const OPENING_WIDTH := 6.0
const WET_GRASS := Color(0.58, 0.80, 0.95)
const DRY_GRASS := Color(1.40, 1.14, 0.70)
const SHADE_STEP := 2 ## chunk thưa hơn mức này thì khỏi tô đất dưới gốc cây
const SHADE_REACH := 4.0 ## m
const OLD_BIOMES := 3 ## đồng cỏ, rừng, cao nguyên; từ số này trở đi là các vùng đất nối thêm, thứ tự như IslandLand.weights()
const AFLOAT := 0.045 ## m trên mặt nước lặng
const CLEAR_SPREAD := 0.55 ## phần tán bụi được tính là chạm vào chỗ đã dọn

var generator: IslandGenerator
var slots: Array[ScatterSlot]
var biomes: Array[BiomeDef]
var glades: Array[Vector3] = [] ## (x, z, bán kính): trảng bằng phẳng, không cây không đá, chừa cho xây nhà và đánh nhau
var _indices: Array[PackedInt32Array] = []
var _opening: PackedVector2Array


func _init(p_generator: IslandGenerator, p_biomes: Array[BiomeDef], p_slots: Array[ScatterSlot]) -> void:
	generator = p_generator
	biomes = p_biomes
	slots = p_slots
	for step in LOD_STEPS:
		_indices.append(_build_indices(SIZE / step))
	var spawn := generator.spawn_point()
	_opening = [Vector2(spawn.x, spawn.z) - IslandGenerator.TREE_DIR * 7.0, generator.ruin_center]
	_find_glades()
	_find_land_glades()


func build(job: ChunkJob) -> void:
	if job.cancelled:
		return
	var step := LOD_STEPS[job.lod]
	var n := SIZE / step
	var origin := Vector2(job.coord) * SIZE
	# Lưới rộng hơn 1 ô mỗi phía để pháp tuyến ở mép khớp với chunk bên cạnh.
	var grid := PackedFloat32Array()
	var stride := n + 3
	grid.resize(stride * stride)
	for j in stride:
		if job.cancelled:
			return
		var z := origin.y + (j - 1) * step
		for i in stride:
			grid[j * stride + i] = generator.height(origin.x + (i - 1) * step, z)
	var land := _land_grid(grid, origin, n, step)
	# Đào đắp chỉ đổi mesh và va chạm; cây cỏ vẫn gieo theo đất tự nhiên (grid) để không xê dịch.
	var shown := DugSoil.raise(grid, job.dug, job.coord, step)
	var weights := _build_mesh(job, shown, land, origin, n, step)
	if job.lod == 0:
		job.heights = _crop(shown, n)
	var biome_grid := _biome_grid(origin) if job.with_coarse or job.with_fine else PackedVector3Array()
	# Chỉ gieo đủ số hạt cho nơi hợp nhất trong chunk: vùng đất vắng mặt thì khỏi thử.
	var most := Vector3(0.001, 0.001, 0.001)
	for w in biome_grid:
		most = most.max(w)
	most = (most * 1.05).min(Vector3.ONE)
	var land_most := _land_most(origin) if job.with_coarse or job.with_fine else PackedFloat32Array()
	for s in slots.size():
		if job.cancelled:
			return
		if job.with_coarse and not slots[s].is_fine():
			_scatter_coarse(job, s, origin, biome_grid, most, land_most, grid if step == 1 else PackedFloat32Array())
	if step > SHADE_STEP:
		return
	_shade_ground(job, n, step)
	for s in slots.size():
		if job.cancelled:
			return
		if job.with_fine and slots[s].is_fine():
			_scatter_fine(job, s, grid, weights, land, origin, most, land_most)


## Trọng số các vùng đất nối thêm ở từng đỉnh lưới, năm số một đỉnh; rỗng nếu chunk nằm hẳn trên đảo cũ.
func _land_grid(grid: PackedFloat32Array, origin: Vector2, n: int, step: int) -> PackedFloat32Array:
	if biomes.size() <= OLD_BIOMES or not generator.touches_lands(origin, SIZE):
		return PackedFloat32Array()
	var side := n + 1
	var out := PackedFloat32Array()
	out.resize(side * side * IslandLand.WEIGHTS)
	for j in side:
		for i in side:
			if grid[(j + 1) * (n + 3) + i + 1] < -3.5:
				continue
			var w := generator.land_weights(origin.x + i * step, origin.y + j * step)
			for b in w.size():
				out[(j * side + i) * IslandLand.WEIGHTS + b] = w[b]
	return out


## Trọng số lớn nhất của từng vùng đất nối thêm trong chunk; rỗng nếu không có vùng nào.
func _land_most(origin: Vector2) -> PackedFloat32Array:
	if biomes.size() <= OLD_BIOMES or not generator.touches_lands(origin, SIZE):
		return PackedFloat32Array()
	var out := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])
	var any := false
	for j in BIOME_CELLS + 1:
		for i in BIOME_CELLS + 1:
			var w := generator.land_weights(origin.x + i * SIZE / BIOME_CELLS, origin.y + j * SIZE / BIOME_CELLS)
			for b in w.size():
				out[b] = maxf(out[b], minf(w[b] * 1.05 + 0.04, 1.0) if w[b] > 0.0 else 0.0)
				any = true
	return out if any else PackedFloat32Array()


static func _sum(land: PackedFloat32Array) -> float:
	var total := 0.0
	for w in land:
		total += w
	return total


func _build_mesh(job: ChunkJob, grid: PackedFloat32Array, land: PackedFloat32Array, origin: Vector2, n: int, step: int) -> PackedVector3Array:
	var side := n + 1
	var total := side * side + side * 4
	var stride := n + 3
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var weights := PackedVector3Array()
	verts.resize(total)
	normals.resize(total)
	colors.resize(total)
	weights.resize(side * side)
	var lo := INF
	var hi := -INF
	for j in side:
		for i in side:
			var g := (j + 1) * stride + i + 1
			var h := grid[g]
			var k := j * side + i
			lo = minf(lo, h)
			hi = maxf(hi, h)
			verts[k] = Vector3(i * step, h, j * step)
			normals[k] = Vector3(grid[g - 1] - grid[g + 1], 2.0 * step, grid[g - stride] - grid[g + stride]).normalized()
			var x := origin.x + i * step
			var z := origin.y + j * step
			var w := generator.biome_weights(x, z) if h > -2.0 else Vector3(1, 0, 0)
			weights[k] = w
			colors[k] = ground_tint(w, x, z, land.slice(k * IslandLand.WEIGHTS, (k + 1) * IslandLand.WEIGHTS) if land else land)
	# Váy: viền rủ xuống che khe giữa hai chunk khác LOD.
	var drop := hem(step)
	for e in 4:
		for i in side:
			var src := _edge_index(e, i, n)
			var k := side * side + e * side + i
			verts[k] = verts[src] - Vector3(0, drop, 0)
			normals[k] = normals[src]
			colors[k] = colors[src]
	job.min_height = lo - drop
	job.max_height = hi
	job.arrays.resize(Mesh.ARRAY_MAX)
	job.arrays[Mesh.ARRAY_VERTEX] = verts
	job.arrays[Mesh.ARRAY_NORMAL] = normals
	job.arrays[Mesh.ARRAY_COLOR] = colors
	job.arrays[Mesh.ARRAY_INDEX] = _indices[job.lod]
	return weights


## rgb = màu nhuộm cỏ của biome, a = độ phủ nền rừng. Dùng chung cho đất và cho cỏ mọc trên đó.
## land: trọng số các vùng đất nối thêm (IslandGenerator.land_weights), rỗng nếu là đảo cũ.
func ground_tint(w: Vector3, x: float, z: float, land := PackedFloat32Array()) -> Color:
	var alt := generator.cluster(x * 0.35, z * 0.35)
	var c := Color(0, 0, 0, 0)
	for b in OLD_BIOMES:
		c += biomes[b].ground_color.lerp(biomes[b].ground_color_alt, alt) * w[b]
	var rest := 1.0
	if land and biomes.size() > OLD_BIOMES:
		rest -= _sum(land)
		c *= rest
		for b in land.size():
			if land[b] > 0.0:
				var def := biomes[OLD_BIOMES + b]
				c += def.ground_color.lerp(def.ground_color_alt, alt) * land[b]
	# Đám cỏ vài mét: chỗ ẩm xanh ngọc sẫm, chỗ khô vàng nắng.
	c *= WET_GRASS.lerp(DRY_GRASS, smoothstep(0.25, 0.75, generator.cluster(z * 1.9 + 400.0, x * 1.9)))
	c.a = w.y * rest
	return c


## Đất dưới tán, quanh bụi và chân đá sẫm lại, đầy lá mục: thay cho bóng tiếp xúc tính theo màn hình.
func _shade_ground(job: ChunkJob, n: int, step: int) -> void:
	var colors: PackedColorArray = job.arrays[Mesh.ARRAY_COLOR]
	var side := n + 1
	for s in job.shades:
		for j in range(maxi(ceili((s.y - s.z) / step), 0), mini(floori((s.y + s.z) / step), n) + 1):
			for i in range(maxi(ceili((s.x - s.z) / step), 0), mini(floori((s.x + s.z) / step), n) + 1):
				var x := float(i * step)
				var z := float(j * step)
				# Tắt dần ở mép chunk, kẻo lộ đường ghép với chunk bên cạnh.
				var rim := minf(minf(x, SIZE - x), minf(z, SIZE - z)) / 3.0
				var dark := (1.0 - smoothstep(0.35, 1.0, Vector2(x - s.x, z - s.y).length() / s.z)) * minf(rim, 1.0)
				var k := j * side + i
				var c := colors[k]
				var soil := c * lerpf(1.0, 0.55, dark)
				soil.a = maxf(c.a, dark * 0.85)
				colors[k] = soil
	job.arrays[Mesh.ARRAY_COLOR] = colors


func _crop(grid: PackedFloat32Array, n: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for j in n + 1:
		var from := (j + 1) * (n + 3) + 1
		out.append_array(grid.slice(from, from + n + 1))
	return out


## Váy của chunk rủ xuống bao nhiêu mét.
static func hem(step: int) -> float:
	return 0.8 + step * 0.9


static func _edge_index(edge: int, i: int, n: int) -> int:
	match edge:
		0: return i
		1: return n * (n + 1) + i
		2: return i * (n + 1)
	return i * (n + 1) + n


static func _build_indices(n: int) -> PackedInt32Array:
	var side := n + 1
	var idx := PackedInt32Array()
	for j in n:
		for i in n:
			var a := j * side + i
			# Đường chéo (0,0)-(1,1) trùng cách chia tam giác của heightfield trong Jolt.
			idx.append_array([a, a + 1, a + side + 1, a, a + side + 1, a + side])
	for e in 4:
		var base := side * side + e * side
		for i in n:
			var p := _edge_index(e, i, n)
			var q := _edge_index(e, i + 1, n)
			if e == 0 or e == 3:
				idx.append_array([p, base + i, q, q, base + i, base + i + 1])
			else:
				idx.append_array([p, q, base + i, q, base + i + 1, base + i])
	return idx


func _rng(job: ChunkJob, slot: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([generator.world_seed, job.coord, slots[slot].id])
	return rng


## Luật mọc của các vùng đất nối thêm rút số riêng, để chuỗi số của đảo cũ (và vị trí cây đã lưu) không xê dịch.
func _land_rng(job: ChunkJob, slot: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([generator.world_seed, job.coord, slots[slot].id, "land"])
	return rng


## Mỗi ô lưới thử vài điểm, lấy chỗ đầu tiên đủ bằng; ưu tiên trảng rộng.
func _find_glades() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([generator.world_seed, "glades"])
	var reach := int(IslandGenerator.RADIUS / GLADE_GRID)
	for j in range(-reach, reach + 1):
		for i in range(-reach, reach + 1):
			_try_glade(Vector2(i, j) * GLADE_GRID, rng)


## Trảng ở vùng đất nối thêm: nối vào sau danh sách cũ, rút số riêng.
func _find_land_glades() -> void:
	if biomes.size() <= OLD_BIOMES:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([generator.world_seed, "land_glades"])
	for land: IslandLand in [generator.swamp, generator.desert]:
		for i in 24:
			var radius := GLADE_RADII[i % GLADE_RADII.size()]
			var at := land.center + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * (land.radius - radius - 14.0)
			if generator.land_at(at.x, at.y) != land.id or not _is_level(at, radius, generator.height, 0.9):
				continue
			if not glades.any(func(g: Vector3) -> bool: return at.distance_to(Vector2(g.x, g.y)) < (g.z + radius) * GLADE_RING):
				glades.append(Vector3(at.x, at.y, radius))


func _try_glade(cell: Vector2, rng: RandomNumberGenerator) -> void:
	for radius in GLADE_RADII:
		for k in GLADE_TRIES:
			# Lệch tối đa sao cho trảng hai ô cạnh nhau không dính vào nhau.
			var at := cell + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * (GLADE_GRID * 0.5 - radius)
			if at.distance_to(generator.ruin_center) > IslandGenerator.RUIN_BLEND + radius and _is_level(at, radius, generator.island_height, 2.5):
				glades.append(Vector3(at.x, at.y, radius))
				return


func _is_level(at: Vector2, radius: float, height: Callable, dry: float) -> bool:
	var low: float = height.call(at.x, at.y)
	var high := low
	for i in 12:
		var p := at + Vector2.from_angle(i * TAU / 12.0) * radius * (0.55 if i % 2 else 0.95)
		var h: float = height.call(p.x, p.y)
		low = minf(low, h)
		high = maxf(high, h)
		if low < dry or high - low > radius * GLADE_RELIEF:
			return false
	return true


func _glades_near(origin: Vector2) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for g in glades:
		var c := Vector2(g.x, g.y)
		if c.distance_to(c.clamp(origin, origin + Vector2(SIZE, SIZE))) < g.z * GLADE_RING:
			out.append(g)
	return out


## Khoảng cách tới tâm trảng gần nhất, chia bán kính: < 1 là trong trảng, tới GLADE_RING là vành bụi.
static func _glade_ratio(near: Array[Vector3], x: float, z: float) -> float:
	var ratio := INF
	for g in near:
		ratio = minf(ratio, Vector2(g.x - x, g.y - z).length() / g.z)
	return ratio


## Trại, tàn tích và lối nhìn đầu tiên của game (sau lưng điểm xuất phát tới vòng đá) phải trống; vật dài (thân cây đổ) tính cả nửa chiều dài.
func _is_kept_clear(x: float, z: float, margin: float) -> bool:
	var p := Vector2(x, z)
	if generator.ruin_center.distance_to(p) < IslandGenerator.RUIN_FLAT + 1.0 + margin:
		return true
	if Geometry2D.get_closest_point_to_segment(p, _opening[0], _opening[1]).distance_to(p) < OPENING_WIDTH + margin:
		return true
	for c in generator.clearings:
		if Vector2(c.x, c.y).distance_to(p) < c.z + margin:
			return true
	return false


## Trọng số vùng đất đổi chậm nên lấy mẫu thưa rồi nội suy; lưới cố định, không theo LOD.
func _biome_grid(origin: Vector2) -> PackedVector3Array:
	var out := PackedVector3Array()
	for j in BIOME_CELLS + 1:
		for i in BIOME_CELLS + 1:
			out.append(generator.biome_weights(origin.x + i * SIZE / BIOME_CELLS, origin.y + j * SIZE / BIOME_CELLS))
	return out


static func _biome_at(grid: PackedVector3Array, lx: float, lz: float) -> Vector3:
	var fx := lx * BIOME_CELLS / SIZE
	var fz := lz * BIOME_CELLS / SIZE
	var i := mini(int(fx), BIOME_CELLS - 1)
	var j := mini(int(fz), BIOME_CELLS - 1)
	var k := j * (BIOME_CELLS + 1) + i
	var top := grid[k].lerp(grid[k + 1], fx - i)
	return top.lerp(grid[k + BIOME_CELLS + 1].lerp(grid[k + BIOME_CELLS + 2], fx - i), fz - j)


## (độ dốc x, độ cao, độ dốc z) trên đúng tam giác lưới 1 m. grid rỗng (chunk xa) thì tính lại từ hàm gốc.
func _ground_at(grid: PackedFloat32Array, origin: Vector2, lx: float, lz: float) -> Vector3:
	var i := mini(int(lx), SIZE - 1)
	var j := mini(int(lz), SIZE - 1)
	var fx := lx - i
	var fz := lz - j
	var upper := fx > fz
	var a: float
	var b: float # góc còn lại của tam giác
	var c: float
	if grid.is_empty():
		var x := origin.x + i
		var z := origin.y + j
		a = generator.height(x, z)
		b = generator.height(x + 1.0, z) if upper else generator.height(x, z + 1.0)
		c = generator.height(x + 1.0, z + 1.0)
	else:
		var g := (j + 1) * (SIZE + 3) + i + 1
		a = grid[g]
		b = grid[g + 1] if upper else grid[g + SIZE + 3]
		c = grid[g + SIZE + 4]
	var sx := b - a if upper else c - b
	var sz := c - b if upper else b - a
	return Vector3(sx, a + sx * fx + sz * fz, sz)


## Cây, bụi và đá. Vị trí không phụ thuộc LOD của chunk.
func _scatter_coarse(job: ChunkJob, s: int, origin: Vector2, biome_grid: PackedVector3Array, most: Vector3, land_most: PackedFloat32Array, grid: PackedFloat32Array) -> void:
	var slot := slots[s]
	var island_rng := _rng(job, s)
	var land_rng := _land_rng(job, s) if land_most else null
	var buffer := PackedFloat32Array()
	var near := _glades_near(origin)
	var footprint := slot.footprint()
	for r in slot.rules.size():
		if job.cancelled:
			return
		var rule := slot.rules[r]
		var min_up := cos(deg_to_rad(rule.max_slope_deg))
		var max_up := cos(deg_to_rad(rule.min_slope_deg))
		var biome := slot.rule_biomes[r]
		var foreign := biome >= OLD_BIOMES
		if foreign and (land_most.is_empty() or land_most[biome - OLD_BIOMES] <= 0.0):
			continue
		var rng := land_rng if foreign else island_rng
		var share := land_most[biome - OLD_BIOMES] if foreign else most[biome]
		for i in _roll_count(rng, rule.per_hectare * SIZE * SIZE / 10000.0 * share):
			var lx := rng.randf() * SIZE
			var lz := rng.randf() * SIZE
			var keep := rng.randf() * share
			var x := origin.x + lx
			var z := origin.y + lz
			var w := _biome_at(biome_grid, lx, lz)
			var chance := share if foreign else w[biome]
			if keep >= chance:
				continue
			var land := PackedFloat32Array()
			if land_most:
				land = generator.land_weights(x, z)
				if foreign:
					chance = 0.0 if land.is_empty() else land[biome - OLD_BIOMES]
				elif land:
					chance *= 1.0 - _sum(land)
				if keep >= chance:
					continue
			var glade := _glade_ratio(near, x, z)
			if glade < 1.0:
				continue
			if rule.edge > 0.0:
				var rim := 1.0 if glade < GLADE_RING else 4.0 * w.y * (1.0 - w.y)
				chance *= lerpf(1.0, rim, rule.edge)
			if rule.cluster > 0.0 and keep < chance:
				chance *= lerpf(1.0, smoothstep(0.35, 0.65, generator.cluster(x, z)), rule.cluster)
			if keep >= chance or _is_kept_clear(x, z, rule.collision_length * 0.5):
				continue
			var ground := _ground_at(grid, origin, lx, lz)
			var h := ground.y
			if h < rule.min_height or h > rule.max_height:
				continue
			var up := Vector3(-ground.x, 1.0, -ground.z).normalized()
			if up.y < min_up or up.y > max_up:
				continue
			var size := rng.randf_range(rule.scale_range.x, rule.scale_range.y)
			var pos := Vector3(lx, h - (1.0 - up.y) * 0.9 - 0.06, lz)
			if rule.afloat:
				pos.y = AFLOAT
				up = Vector3.UP
			# Đá và bụi nằm theo dốc, cây luôn mọc thẳng.
			var tilt := up if rule.collision_height < 2.5 else Vector3.UP
			var yaw := rng.randf() * TAU
			if rule.facing == ScatterDef.Facing.WINDSWEPT:
				yaw = WIND_YAW + (yaw / TAU - 0.5) * 0.8
			elif rule.facing == ScatterDef.Facing.DOWNHILL:
				yaw = atan2(up.x, up.z) + (yaw / TAU - 0.5) * 0.7
			var turn := _basis(tilt, yaw)
			var solid := rule.collision_radius > 0.0
			# Đã mất thì vẫn ghi một instance cỡ 0: số thứ tự và chuỗi ngẫu nhiên không được đổi.
			var gone := not solid and ClearMask.touches(job.cleared, lx, lz, footprint * size * CLEAR_SPREAD)
			if solid or rule.collision_height >= 2.5:
				var plant := {"slot": s, "index": buffer.size() / FLOATS_PER_INSTANCE, "key": WorldState.spot_key(x, z),
						"position": pos, "scale": size, "basis": turn}
				if job.felled.has(plant.key):
					job.stumps.append(plant)
					gone = true
				elif solid:
					job.colliders.append(plant)
				elif not gone:
					job.saplings.append(plant)
			_append_instance(buffer, pos, turn, 0.0 if gone else size, ground_tint(w, x, z, land), rng.randf())
			job.shades.append(Vector3(lx, lz, minf(footprint * size, SHADE_REACH)))
	job.buffers[Vector2i(s, 0)] = buffer


## Cỏ: hàng nghìn khóm nên nội suy từ lưới LOD0 đã tính sẵn.
func _scatter_fine(job: ChunkJob, s: int, grid: PackedFloat32Array, weights: PackedVector3Array, land: PackedFloat32Array, origin: Vector2, most: Vector3, land_most: PackedFloat32Array) -> void:
	var slot := slots[s]
	var island_rng := _rng(job, s)
	var land_rng := _land_rng(job, s) if land_most else null
	var cells := slot.cells()
	var cell_size := float(SIZE) / cells
	var stride := SIZE + 3
	var colors: PackedColorArray = job.arrays[Mesh.ARRAY_COLOR]
	for c in cells * cells:
		if job.cancelled:
			return
		var native := PackedFloat32Array()
		var newcomers := PackedFloat32Array()
		var cx := (c % cells) * cell_size
		var cz := (c / cells) * cell_size
		for r in slot.rules.size():
			var rule := slot.rules[r]
			var biome := slot.rule_biomes[r]
			var foreign := biome >= OLD_BIOMES
			if foreign and (land_most.is_empty() or land_most[biome - OLD_BIOMES] <= 0.0):
				continue
			var rng := land_rng if foreign else island_rng
			var buffer := newcomers if foreign else native
			var min_up := cos(deg_to_rad(rule.max_slope_deg))
			var max_up := cos(deg_to_rad(rule.min_slope_deg))
			var share := land_most[biome - OLD_BIOMES] if foreign else most[biome]
			for i in _roll_count(rng, rule.per_hectare * cell_size * cell_size / 10000.0 * share):
				var lx := cx + rng.randf() * cell_size
				var lz := cz + rng.randf() * cell_size
				var keep := rng.randf() * share
				var gx := mini(int(lx), SIZE - 1)
				var gz := mini(int(lz), SIZE - 1)
				var vertex := gz * (SIZE + 1) + gx
				var chance := 0.0 if foreign else weights[vertex][biome]
				if foreign:
					chance = land[vertex * IslandLand.WEIGHTS + biome - OLD_BIOMES]
				elif land:
					for b in IslandLand.WEIGHTS:
						chance -= land[vertex * IslandLand.WEIGHTS + b] * weights[vertex][biome]
				if keep >= chance:
					continue
				var g := (gz + 1) * stride + gx + 1
				var h00 := grid[g]
				var h11 := grid[g + stride + 1]
				var fx := lx - gx
				var fz := lz - gz
				var h := 0.0
				var sx := 0.0
				var sz := 0.0
				if fx > fz:
					sx = grid[g + 1] - h00
					sz = h11 - grid[g + 1]
				else:
					sx = h11 - grid[g + stride]
					sz = grid[g + stride] - h00
				h = h00 + sx * fx + sz * fz
				if h < rule.min_height or h > rule.max_height:
					continue
				var up := Vector3(-sx, 1.0, -sz).normalized()
				if up.y < min_up or up.y > max_up:
					continue
				var x := origin.x + lx
				var z := origin.y + lz
				if generator.is_cleared(x, z):
					continue
				if rule.cluster > 0.0 and keep >= chance * lerpf(1.0, smoothstep(0.35, 0.6, generator.cluster(x, z)), rule.cluster):
					continue
				var yaw := rng.randf() * TAU
				var size := rng.randf_range(rule.scale_range.x, rule.scale_range.y)
				_append_instance(buffer, Vector3(lx, h - 0.03, lz), _basis(up, yaw),
						0.0 if ClearMask.covers(job.cleared, lx, lz) else size, colors[vertex], rng.randf())
			if foreign: # mảng Packed gán qua biến khác là bản chép
				newcomers = buffer
			else:
				native = buffer
		var mixed := _shuffled(native, island_rng)
		if newcomers:
			mixed.append_array(newcomers)
			mixed = _shuffled(mixed, land_rng)
		job.buffers[Vector2i(s, c)] = mixed


## Mức cỏ thấp chỉ vẽ N khóm đầu của ô, nên phải trộn để mọi vùng đất thưa đều như nhau.
static func _shuffled(buffer: PackedFloat32Array, rng: RandomNumberGenerator) -> PackedFloat32Array:
	const STRIDE := 16
	var order := PackedInt32Array(range(buffer.size() / STRIDE))
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var held := order[i]
		order[i] = order[j]
		order[j] = held
	var out := PackedFloat32Array()
	for i in order:
		out.append_array(buffer.slice(i * STRIDE, (i + 1) * STRIDE))
	return out


static func _roll_count(rng: RandomNumberGenerator, expected: float) -> int:
	return int(expected) + (1 if rng.randf() < expected - floorf(expected) else 0)


static func _basis(up: Vector3, yaw: float) -> Basis:
	var right := up.cross(Vector3(sin(yaw), 0.0, cos(yaw))).normalized()
	return Basis(right, up, right.cross(up))


static func _append_instance(buffer: PackedFloat32Array, pos: Vector3, turn: Basis, size: float, tint: Color, random: float) -> void:
	var right := turn.x * size
	var top := turn.y * size
	var fwd := turn.z * size
	buffer.append_array([
		right.x, top.x, fwd.x, pos.x,
		right.y, top.y, fwd.y, pos.y,
		right.z, top.z, fwd.z, pos.z,
		tint.r, tint.g, tint.b, random])
