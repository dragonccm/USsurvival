class_name ScatterLibrary
extends RefCounted
## Nạp glb của các ScatterDef, đổi vật liệu sang shader gió/LOD và gộp luật theo id.

const FOLIAGE: Shader = preload("res://shaders/foliage.gdshader")
const PROP: Shader = preload("res://shaders/prop.gdshader")
const NOISE: Texture2D = preload("res://shaders/textures/noise.png")
const CAMERA_GAP := 1.7 ## m; bụi sát máy ảnh thì ẩn, kẻo lá che kín màn hình
const TALL_TREE := 13.0 ## m; cây cao hơn thì thân cứng hơn, kẻo ngọn quét cả mét
## Sắc tán theo loài: thông xanh thẫm ngả lam, bạch dương ngả vàng để rừng có nóng có lạnh.
const LEAF_GAIN := {
	&"pine_a": Vector3(0.62, 1.12, 0.92), &"pine_b": Vector3(0.58, 1.05, 1.02), &"birch": Vector3(1.45, 1.22, 0.50),
	&"grass": Vector3(0.62, 0.96, 0.46), &"fern": Vector3(0.65, 1.15, 0.75),
	&"pine_young": Vector3(0.75, 1.30, 0.80), &"pine_old": Vector3(0.72, 1.12, 0.80), &"pine_bent": Vector3(0.78, 1.10, 0.86),
	&"juniper": Vector3(1.15, 1.45, 1.10), &"bush_b": Vector3(1.15, 1.25, 1.05),
}
## Rêu shader phủ thêm; model mới đã vẽ sẵn rêu nên chỉ cần rất ít, nhiều quá thì mất vân đá.
const MOSS := {&"log": 0.0, &"stump": 0.0, &"cliff": 0.17, &"rocks": 0.17, &"rock_a": 0.30, &"rock_b": 0.30}
## Thấy được từ xa nhưng vẫn phải hoà màu với đất như cỏ thường.
const GROUND_TINTED: Array[StringName] = [&"tallgrass"]

var slots: Array[ScatterSlot] = []
var _materials: Array[Dictionary] = [] ## {material, near, far} để cập nhật khi đổi mức đồ hoạ


func _init(biomes: Array[BiomeDef]) -> void:
	var by_id := {}
	for b in biomes.size():
		for def in biomes[b].scatter:
			var slot: ScatterSlot = by_id.get(def.id)
			if slot == null:
				slot = ScatterSlot.new()
				slot.id = def.id
				slot.def = def
				if not _load_meshes(slot):
					continue
				by_id[def.id] = slot
				slots.append(slot)
			slot.rules.append(def)
			slot.rule_biomes.append(b)


func set_view_scale(view: float) -> void:
	for m in _materials:
		var mat: ShaderMaterial = m.material
		mat.set_shader_parameter("lod_min", m.near * view)
		mat.set_shader_parameter("lod_max", m.far * view)
		mat.set_shader_parameter("shrink_from", m.shrink * view)


## Trả về các MeshInstance3D (đã đổi vật liệu) của một glb; rỗng nếu thiếu file.
static func load_parts(path: String) -> Array[Mesh]:
	var out: Array[Mesh] = []
	var scene := load(path) as PackedScene if ResourceLoader.exists(path) else null
	if scene == null:
		push_error("World: thiếu hoặc hỏng model %s, bỏ qua." % path)
		return out
	var root := scene.instantiate()
	for node in root.find_children("*", "MeshInstance3D", true, false):
		out.append((node as MeshInstance3D).mesh.duplicate() as Mesh)
	root.free()
	if out.is_empty():
		push_error("World: model %s không có mesh." % path)
	return out


func _load_meshes(slot: ScatterSlot) -> bool:
	slot.lods = load_parts(slot.def.model_path)
	var far := slot.def.view_distance
	for i in slot.lods.size():
		var mesh := slot.lods[i]
		var has_lod := slot.lods.size() > 1
		var near_at := slot.def.lod_distance if has_lod and i > 0 else (CAMERA_GAP if slot.is_shrub() else 0.0)
		var far_at := slot.def.lod_distance if has_lod and i == 0 else far
		var shrink := far_at if has_lod and i == 0 else far * 0.86
		for s in mesh.get_surface_count():
			var mat := convert_material(mesh.surface_get_material(s) as BaseMaterial3D, slot.is_fine() or slot.id in GROUND_TINTED, slot.def.collision_height < 2.5)
			var tall := maxf(mesh.get_aabb().end.y / TALL_TREE, 1.0)
			mat.set_shader_parameter("bend", float(mat.get_shader_parameter("bend")) / (tall * tall))
			if slot.id == &"glowcap": # rực như bia rune thì cháy trắng mất màu
				mat.set_shader_parameter("emission_energy", 1.9)
			if MOSS.has(slot.id):
				mat.set_shader_parameter("moss", MOSS[slot.id])
			if mat.shader == FOLIAGE:
				mat.set_shader_parameter("color_gain", LEAF_GAIN.get(slot.id, Vector3.ONE))
			mesh.surface_set_material(s, mat)
			_materials.append({"material": mat, "near": near_at, "far": far_at, "shrink": shrink})
	return not slot.lods.is_empty()


## Lấy texture từ vật liệu glb và gắn vào shader của thế giới.
static func convert_material(src: BaseMaterial3D, ground_cover: bool, mossy: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	var is_leaf := src.resource_name.begins_with("leaves")
	mat.shader = FOLIAGE if is_leaf else PROP
	mat.set_shader_parameter("albedo_tex", src.albedo_texture)
	mat.set_shader_parameter("bend", 0.0 if ground_cover or mossy else 0.0035)
	if is_leaf:
		mat.set_shader_parameter("flutter", 0.32 if ground_cover else 0.26)
		mat.set_shader_parameter("ground_tint", 0.65 if ground_cover else 0.0)
		mat.set_shader_parameter("up_normal", 0.85 if ground_cover else 0.3)
		if src.emission_texture:
			mat.set_shader_parameter("emission_tex", src.emission_texture)
			mat.set_shader_parameter("emission_energy", 1.5)
			mat.set_shader_parameter("ground_tint", 0.0) # hoa giữ màu riêng
			mat.set_shader_parameter("translucency", 0.25)
		return mat
	if src.normal_texture:
		mat.set_shader_parameter("normal_tex", src.normal_texture)
	if src.roughness_texture:
		mat.set_shader_parameter("orm_tex", src.roughness_texture)
	mat.set_shader_parameter("noise_tex", NOISE)
	mat.set_shader_parameter("moss", 0.42 if mossy else 0.0)
	if src.emission_texture:
		mat.set_shader_parameter("emission_tex", src.emission_texture)
		mat.set_shader_parameter("emission_energy", 5.0)
	return mat
