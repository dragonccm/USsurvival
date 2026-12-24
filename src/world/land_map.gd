class_name LandMap
## Bản đồ các vùng đất nối thêm cho shader, phủ đúng khung của OceanWaves:
## r đầm lầy, g cát trống, b đất nứt than hồng, a thảo nguyên khô. Mép loang mềm vào đảo cũ.

const SIZE := 192


static func bake(generator: IslandGenerator) -> ImageTexture:
	var rows: Array[PackedByteArray] = []
	rows.resize(SIZE)
	var cell := OceanWaves.MAP_EXTENT / SIZE
	var bake_row := func(j: int) -> void:
		var row := PackedByteArray()
		row.resize(SIZE * 4)
		var z := (j + 0.5) * cell - OceanWaves.MAP_EXTENT * 0.5
		for i in SIZE:
			var w := generator.land_colors((i + 0.5) * cell - OceanWaves.MAP_EXTENT * 0.5, z)
			if w.is_empty():
				continue
			row[i * 4] = roundi(w[0] * 255.0)
			row[i * 4 + 1] = roundi((w[2] + w[4]) * 255.0)
			row[i * 4 + 2] = roundi(w[4] * 255.0)
			row[i * 4 + 3] = roundi(w[1] * 255.0)
		rows[j] = row
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(bake_row, SIZE, -1, true, "lands"))
	var out := PackedByteArray()
	for row in rows:
		out.append_array(row)
	return ImageTexture.create_from_image(Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, out))
