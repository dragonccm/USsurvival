class_name Wardrobe
extends Node
## Đồ trên người nhân vật: thứ đang cầm ở hai tay và đồ mặc gắn vào xương. Chỉ là hình, không giữ luật.

const MODEL := "res://assets/models/%s.glb"
const POP_TIME := 0.16
## Món đồ -> [[xương, node trong gear.glb], ...]
const PARTS := {
	&"iron_helm": [["head", "helm"]],
	&"iron_armor": [["chest", "cuirass"], ["upper_arm_r", "pauldron_r"], ["upper_arm_l", "pauldron_l"]],
	&"leather_armor": [["chest", "jerkin"], ["upper_arm_r", "guard_r"], ["upper_arm_l", "guard_l"]],
	&"wolf_cloak": [["chest", "mantle"], ["cape_1", "pelt_1"], ["cape_2", "pelt_2"]],
	&"ember_amulet": [["chest", "amulet"]],
	&"swamp_boots": [["shin_r", "boot_r"], ["shin_l", "boot_l"]],
}
const WARM: Array[StringName] = [&"tool_shovel", &"tool_pickaxe", &"tool_spear", &"tool_bow", &"tool_hand_torch",
	&"tool_iron_sword", &"tool_iron_axe", &"gear"]

var _skeleton: Skeleton3D
var _right: BoneAttachment3D
var _left: BoneAttachment3D
var _tools: Dictionary[StringName, Node3D] = {}
var _shield: Node3D
var _held: Node3D
var _string: BowString
var _flame: HandFlame
var _pieces: Dictionary[StringName, Array] = {} ## món đồ -> các BoneAttachment3D
var _tween: Tween


func setup(skeleton: Skeleton3D, right: BoneAttachment3D, left: BoneAttachment3D) -> void:
	_skeleton = skeleton
	_right = right
	_left = left
	_held = right.get_child(0)
	_tools[&"axe"] = _held
	_shield = left.get_child(0)
	ResourceLoader.load_threaded_request(MODEL % "gear") # đồ mặc thường chưa cần ngay


func wield(weapon: WeaponDef) -> void:
	var next := _tool(weapon)
	if _string:
		_string.visible = false
	if _flame:
		_flame.burning = false
	_shield.visible = weapon.shield
	var changed := next != _held
	for tool: Node3D in _tools.values():
		tool.visible = tool == next
	_held = next
	if weapon.style == WeaponDef.Style.BOW:
		if _string == null:
			_string = BowString.new(get_parent(), _left, _right)
			next.add_child(_string)
		_string.visible = true
	if weapon.job == &"light":
		if _flame == null:
			_flame = HandFlame.new()
			next.add_child(_flame)
		_flame.burning = true
	if changed:
		if _tween:
			_tween.kill()
		next.scale = Vector3.ONE * 0.3
		_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tween.tween_property(next, "scale", Vector3.ONE, POP_TIME)


## Tay cầm món ăn thì tạm giấu đồ nghề.
func lay_down(down: bool) -> void:
	if _held and _held.get_parent() == _right:
		_held.visible = not down


func wear(worn: Dictionary[StringName, StringName]) -> void:
	for id in _pieces:
		if not worn.values().has(id):
			for part: Node3D in _pieces[id]:
				part.hide()
	for id: StringName in worn.values():
		if not _pieces.has(id):
			_pieces[id] = _sew(id)
		for part: Node3D in _pieces[id]:
			part.show()


func _tool(weapon: WeaponDef) -> Node3D:
	if not _tools.has(weapon.model):
		var path := MODEL % weapon.model
		var made: Node3D = (load(path if ResourceLoader.exists(path) else MODEL % "axe") as PackedScene).instantiate()
		(_left if weapon.hand_left else _right).add_child(made)
		_tools[weapon.model] = made
	return _tools[weapon.model]


## Mỗi mảnh là một lưới cứng, gốc toạ độ trùng gốc của xương trong tư thế dựng.
func _sew(id: StringName) -> Array:
	var made := []
	if not PARTS.has(id) or not ResourceLoader.exists(MODEL % "gear"):
		return made
	var scene := (load(MODEL % "gear") as PackedScene).instantiate()
	for part: Array in PARTS[id]:
		var source := scene.find_child(part[1], true, false) as MeshInstance3D
		var bone := _skeleton.find_bone(part[0])
		if source == null or bone < 0:
			continue
		var grip := BoneAttachment3D.new()
		_skeleton.add_child(grip)
		grip.bone_idx = bone
		grip.name = "Worn_%s" % part[1]
		var view := MeshInstance3D.new()
		view.mesh = source.mesh
		# Lưới vẽ theo toạ độ của cả người: đưa về hệ của xương ở tư thế dựng.
		view.transform = _skeleton.get_bone_global_rest(bone).affine_inverse()
		grip.add_child(view)
		made.append(grip)
	scene.free()
	return made
