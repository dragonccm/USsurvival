@tool
extends EditorScenePostImport
## Texture nhúng trong glb không có mipmap nên sẽ lấp lánh ở xa: tạo mipmap ngay lúc nhập.
## Lá cây cắt theo alpha còn được giữ độ phủ, nếu không tán lá sẽ mỏng dần rồi biến mất theo khoảng cách.

const SLOTS: Array[BaseMaterial3D.TextureParam] = [
	BaseMaterial3D.TEXTURE_ALBEDO, BaseMaterial3D.TEXTURE_NORMAL, BaseMaterial3D.TEXTURE_ROUGHNESS,
	BaseMaterial3D.TEXTURE_METALLIC, BaseMaterial3D.TEXTURE_EMISSION,
]

var _done: Dictionary[Texture2D, Texture2D] = {}


func _post_import(scene: Node) -> Object:
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if mat == null:
				continue
			for slot in SLOTS:
				var tex := mat.get_texture(slot)
				if tex:
					mat.set_texture(slot, _with_mipmaps(tex, slot, mat))
	return scene


func _with_mipmaps(tex: Texture2D, slot: BaseMaterial3D.TextureParam, mat: BaseMaterial3D) -> Texture2D:
	if _done.has(tex):
		return _done[tex]
	var img := tex.get_image()
	img.generate_mipmaps(slot == BaseMaterial3D.TEXTURE_NORMAL)
	if slot == BaseMaterial3D.TEXTURE_ALBEDO and mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
		img = _keep_coverage(img, roundi(mat.alpha_scissor_threshold * 255.0))
	var out := ImageTexture.create_from_image(img)
	out.resource_name = tex.resource_name
	_done[tex] = out
	return out


## Nhân alpha của từng mức mip sao cho tỉ lệ texel vượt ngưỡng bằng mức gốc.
func _keep_coverage(img: Image, threshold: int) -> Image:
	img.convert(Image.FORMAT_RGBA8)
	var data := img.get_data()
	var target := 0.0
	for level in img.get_mipmap_count() + 1:
		var start := img.get_mipmap_offset(level)
		var end := img.get_mipmap_offset(level + 1) if level < img.get_mipmap_count() else data.size()
		var histogram := PackedInt32Array()
		histogram.resize(256)
		for p in range(start + 3, end, 4):
			histogram[data[p]] += 1
		var total := (end - start) / 4
		var above := 0
		var cut := 256
		while cut > 1 and (above < target * total if level > 0 else cut > threshold):
			cut -= 1
			above += histogram[cut]
		if level == 0:
			target = float(above) / total
			continue
		var gain := float(threshold + 1) / cut
		for p in range(start + 3, end, 4):
			data[p] = mini(int(data[p] * gain), 255)
	return Image.create_from_data(img.get_width(), img.get_height(), true, Image.FORMAT_RGBA8, data)
