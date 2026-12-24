class_name BowString
extends Node3D
## Dây cung và mũi tên đang lắp: hai đoạn dây từ hai đầu cung tới tay phải, căng theo mức giương.

const TOP := Vector3(0, 0.70, 0.13) ## đầu cánh cung trong toạ độ của cung (mặt trước là -Z)
const REST := 0.15 ## m, dây nằm sau tay nắm khi buông
const THICK := 0.006
const LENGTH := 0.72 ## arrow.glb: gốc ở mũi, thân kéo về +Z

var _avatar: PlayerAvatar
var _right: Node3D
var _halves: Array[MeshInstance3D] = []
var _arrow := Arrow.model()
var _drawn := 0.0
var _twang := 0.0


func _init(avatar: PlayerAvatar, _left: Node3D, right: Node3D) -> void:
	_avatar = avatar
	_right = right
	var thread := CylinderMesh.new()
	thread.top_radius = THICK
	thread.bottom_radius = THICK
	thread.height = 1.0
	thread.radial_segments = 4
	thread.rings = 1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.86, 0.80, 0.66)
	mat.roughness = 0.9
	thread.material = mat
	for i in 2:
		var half := MeshInstance3D.new()
		half.mesh = thread
		add_child(half)
		_halves.append(half)
	add_child(_arrow)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var pull := _avatar.bow_draw
	if pull < _drawn - 0.2:
		_twang = 1.0 # vừa buông: dây rung
	_drawn = pull
	_twang = maxf(_twang - delta * 3.5, 0.0)
	var rest := Vector3(0, 0, REST + sin(_twang * 60.0) * 0.03 * _twang)
	var hand := to_local(_right.global_position)
	var nock := rest.lerp(hand, smoothstep(0.0, 0.25, pull)) if pull > 0.0 else rest
	for i in 2:
		_stretch(_halves[i], TOP * Vector3(1, 1.0 if i == 0 else -1.0, 1), nock)
	_arrow.visible = pull > 0.02
	if _arrow.visible:
		var to_grip := (Vector3(0.0, 0.03, 0.0) - nock).normalized()
		_arrow.transform = Transform3D(Basis.looking_at(to_grip, Vector3.UP), nock + to_grip * LENGTH)


static func _stretch(half: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var way := b - a
	var up := way.normalized()
	var side := up.cross(Vector3.RIGHT).normalized()
	half.transform = Transform3D(Basis(up.cross(side), up * way.length(), side), (a + b) * 0.5)
