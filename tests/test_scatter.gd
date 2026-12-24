extends SceneTree
## Kiểm thử rải cây cỏ: trảng trống, khung nhìn mở đầu, độ phủ sườn dốc. tools/dev/gd.sh -s res://tests/test_scatter.gd

var _failed := 0
var _checks := 0


func _init() -> void:
	var biomes: Array[BiomeDef] = []
	for id in ["meadow", "forest", "highland"]:
		biomes.append(load("res://data/biomes/%s.tres" % id))
	var slots := ScatterLibrary.new(biomes).slots
	for island_seed in [1, 1337]:
		_test_island(ChunkBuilder.new(IslandGenerator.new(island_seed), biomes, slots), island_seed)
	print("test_scatter: %d kiểm tra, %d lỗi" % [_checks, _failed])
	quit(1 if _failed > 0 else 0)


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		printerr("LỖI: ", what)


func _test_island(builder: ChunkBuilder, island_seed: int) -> void:
	var gen := builder.generator
	_check(builder.glades.size() >= 6, "seed %d: chỉ có %d trảng để dựng nhà" % [island_seed, builder.glades.size()])
	for g in builder.glades:
		_check(g.z >= 15.0 and g.z <= 30.0, "seed %d: trảng bán kính %.1f" % [island_seed, g.z])
	var spawn := gen.spawn_point()
	var opening := 0
	var blocked := 0
	var steep := 0
	var steep_plants := 0
	for cz in range(-3, 3):
		for cx in range(-3, 3):
			var job := ChunkJob.new()
			job.coord = Vector2i(cx, cz)
			job.lod = 3
			job.with_coarse = true
			builder.build(job)
			for buffer: PackedFloat32Array in job.buffers.values():
				for i in range(0, buffer.size(), ChunkBuilder.FLOATS_PER_INSTANCE):
					var p := Vector2(cx * ChunkBuilder.SIZE + buffer[i + 3], cz * ChunkBuilder.SIZE + buffer[i + 11])
					opening += int(p.distance_to(Vector2(spawn.x, spawn.z)) < 5.0)
					for g in builder.glades:
						blocked += int(p.distance_to(Vector2(g.x, g.y)) < g.z - 0.1)
					steep_plants += int(gen.normal(p.x, p.y).y < 0.82)
			for k in 64:
				var q := Vector2(cx + (k % 8) / 8.0, cz + (k / 8) / 8.0) * ChunkBuilder.SIZE
				steep += int(gen.height(q.x, q.y) > 3.0 and gen.normal(q.x, q.y).y < 0.82)
	_check(opening == 0, "seed %d: %d bụi che điểm xuất phát" % [island_seed, opening])
	_check(blocked == 0, "seed %d: %d cây, đá mọc trong trảng" % [island_seed, blocked])
	# Mỗi điểm lưới đại diện 64 m2; sườn dốc phải có bụi, đá, cỏ cao chứ không trơ đất.
	var density := steep_plants * 10000.0 / maxf(steep * 64.0, 1.0)
	_check(density > 700.0, "seed %d: sườn dốc chỉ có %.0f vật/ha" % [island_seed, density])
