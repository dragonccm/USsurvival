class_name PieceLibrary
extends RefCounted
## Nạp homestead.glb: gộp mọi chất liệu thành một mảng texture, nên mỗi loại mảnh chỉ còn một draw call.

const MODELS := "res://assets/models/%s.glb"
const SHADER := preload("res://shaders/homestead.gdshader")
const TEXTURE := 128

var material := ShaderMaterial.new()

var _meshes: Dictionary[StringName, ArrayMesh] = {}
var _shapes: Dictionary[StringName, Array] = {} ## id -> [[Transform3D, BoxShape3D], ...]
var _layers: Dictionary[StringName, int] = {}
var _albedo: Array[Image] = []
var _normal: Array[Image] = []
var _rough: Array[Image] = []


func _init() -> void:
	material.shader = SHADER
	_load("homestead", &"")
	_load("hearth", &"hearth") # chỉ để vẽ bóng mờ: bếp thật tự dựng hình
	for texture: Array in [["albedo_tex", _albedo], ["normal_tex", _normal], ["orm_tex", _rough]]:
		var stack := Texture2DArray.new()
		stack.create_from_images(texture[1])
		material.set_shader_parameter(texture[0], stack)
	for list: Array[Image] in [_albedo, _normal, _rough]:
		list.clear()


func mesh(def: PieceDef) -> ArrayMesh:
	return _meshes[def.model if def.model != &"" else def.id]


## Khối va chạm dùng chung giữa các mảnh cùng loại.
func shapes(def: PieceDef) -> Array:
	if not _shapes.has(def.id):
		var made := []
		var turn := Basis(Vector3.RIGHT, deg_to_rad(def.box_pitch))
		for i in range(0, def.boxes.size(), 2):
			var shape := BoxShape3D.new()
			shape.size = def.boxes[i + 1]
			made.append([Transform3D(turn, def.boxes[i]), shape])
		_shapes[def.id] = made
	return _shapes[def.id]


func _load(file: String, merge_into: StringName) -> void:
	var scene := (load(MODELS % file) as PackedScene).instantiate()
	for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if merge_into == &"":
			_meshes[StringName(node.name)] = _merged([node.mesh], true)
	if merge_into != &"":
		var parts := scene.find_children("*", "MeshInstance3D", true, false).map(func(n: MeshInstance3D) -> Mesh: return n.mesh)
		_meshes[merge_into] = _merged(parts, false)
	scene.free()


## Gộp các surface; số lớp texture nằm trong alpha của màu đỉnh.
func _merged(parts: Array, textured: bool) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for part: Mesh in parts:
		for s in part.get_surface_count():
			var arrays := part.surface_get_arrays(s)
			var first := points.size()
			var layer := _layer(part.surface_get_material(s) as BaseMaterial3D) if textured else 0
			var count: int = arrays[Mesh.ARRAY_VERTEX].size()
			points.append_array(arrays[Mesh.ARRAY_VERTEX])
			normals.append_array(arrays[Mesh.ARRAY_NORMAL])
			tangents.append_array(arrays[Mesh.ARRAY_TANGENT])
			uvs.append_array(arrays[Mesh.ARRAY_TEX_UV])
			var shade: Variant = arrays[Mesh.ARRAY_COLOR]
			for i in count:
				var light: float = shade[i].r if shade is PackedColorArray else 1.0
				colors.append(Color(light, light, light, layer / 255.0))
			for i: int in arrays[Mesh.ARRAY_INDEX]:
				indices.append(first + i)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	out.surface_set_material(0, material)
	return out


func _layer(source: BaseMaterial3D) -> int:
	var key := StringName(source.resource_name)
	if not _layers.has(key):
		_layers[key] = _albedo.size()
		var color := _image(source.albedo_texture, Color.GRAY)
		if source.emission_texture:
			_write_glow(color, _image(source.emission_texture, Color.BLACK))
		color.generate_mipmaps()
		_albedo.append(color)
		_normal.append(_with_mipmaps(_image(source.normal_texture, Color(0.5, 0.5, 1.0))))
		_rough.append(_with_mipmaps(_image(source.roughness_texture, Color(1.0, 0.9, 0.0))))
	return _layers[key]


## Alpha của albedo = 1 - độ tự sáng (nét rune); ảnh thường có alpha 1 nên không sáng.
static func _write_glow(color: Image, glow: Image) -> void:
	var texels := color.get_data()
	var light := glow.get_data()
	for i in range(3, texels.size(), 4):
		texels[i] = 255 - light[i - 1]
	color.set_data(TEXTURE, TEXTURE, false, Image.FORMAT_RGBA8, texels)


static func _image(texture: Texture2D, blank: Color) -> Image:
	if texture == null:
		var plain := Image.create_empty(TEXTURE, TEXTURE, false, Image.FORMAT_RGBA8)
		plain.fill(blank)
		return plain
	var image := texture.get_image()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	if image.get_width() != TEXTURE:
		image.resize(TEXTURE, TEXTURE, Image.INTERPOLATE_NEAREST)
	return image


static func _with_mipmaps(image: Image) -> Image:
	image.generate_mipmaps()
	return image
