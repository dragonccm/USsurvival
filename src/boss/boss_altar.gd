class_name BossAltar
extends Node3D
## Tế đàn ba hốc rune giữa đấu trường. Bấm E để đặt rune; lúc giao chiến thì chìm xuống băng.

signal offered(player: Node3D)

const MODEL := "res://assets/models/frost_altar.glb"
const RUNES: Array[StringName] = [&"rune_fire", &"rune_frost", &"rune_storm"]
const RUNE_COLORS: Array[Color] = [Color(1.0, 0.45, 0.14), Color(0.40, 0.85, 1.0), Color(0.78, 0.55, 1.0)]
const SOCKET_X: Array[float] = [-0.52, 0.0, 0.52] ## khớp SOCKETS trong tools/blender/frost_altar.py
const TABLE := 1.44
const DEPTH := 3.6 ## chìm sâu hơn chiều cao
const SINK_TIME := 1.7
const GROUP := &"interactable"

var gate: Callable

var _body := StaticBody3D.new()
var _shape := CollisionShape3D.new()
var _runes: Array[MeshInstance3D] = []
var _vfx: Vfx
var _tween: Tween
var _light := OmniLight3D.new()


func build(vfx: Vfx) -> void:
	_vfx = vfx
	var mesh := ScatterLibrary.load_parts(MODEL)[0]
	for s in mesh.get_surface_count():
		mesh.surface_set_material(s, ScatterLibrary.convert_material(mesh.surface_get_material(s) as BaseMaterial3D, false, false))
	var view := MeshInstance3D.new()
	view.mesh = mesh
	_shape.shape = mesh.create_trimesh_shape()
	_body.collision_layer = TerrainChunk.COLLISION_LAYERS
	_body.collision_mask = 0
	_body.add_child(_shape)
	_body.add_child(view)
	add_child(_body)
	for i in 3:
		var rune := MeshInstance3D.new()
		rune.mesh = ScatterLibrary.load_parts("res://assets/models/item_%s.glb" % RUNES[i])[0]
		rune.position = Vector3(SOCKET_X[i], TABLE + 0.16, 0)
		rune.scale = Vector3.ONE * 1.25
		rune.visible = false
		_body.add_child(rune)
		_runes.append(rune)
	_light.light_color = Color(0.35, 0.8, 1.0)
	_light.omni_range = 9.0
	_light.light_energy = 1.4
	_light.position = Vector3(0, 2.4, -0.9)
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 50.0
	_light.distance_fade_length = 15.0
	add_child(_light)
	add_to_group(GROUP)


func interact_prompt() -> String:
	return "Đặt rune lên tế đàn"


func interact(player: Node3D) -> void:
	var refusal: String = gate.call() if gate.is_valid() else ""
	if refusal != "":
		Events.notice.emit(refusal)
		return
	offered.emit(player)


## Ba rune lần lượt sáng lên rồi cả tế đàn chìm xuống.
func ignite() -> void:
	remove_from_group(GROUP)
	_restart()
	for i in 3:
		_tween.tween_callback(_light_rune.bind(i))
		_tween.tween_interval(0.38)
	_tween.tween_callback(_shape.set_disabled.bind(true))
	_tween.tween_property(_body, "position:y", -DEPTH, SINK_TIME).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_tween.parallel().tween_property(_light, "light_energy", 0.0, SINK_TIME)
	_tween.tween_callback(_body.hide)


func restore() -> void:
	if is_in_group(GROUP):
		return
	_restart()
	_body.show()
	_tween.tween_property(_body, "position:y", 0.0, SINK_TIME * 1.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_tween.parallel().tween_property(_light, "light_energy", 1.4, SINK_TIME)
	_tween.tween_callback(func() -> void:
		_shape.disabled = false
		for rune in _runes:
			rune.hide()
		add_to_group(GROUP))


func _restart() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()


func _light_rune(i: int) -> void:
	var rune := _runes[i]
	rune.show()
	var at := rune.global_position
	var star := ParticleStyle.make(ParticleStyle.Tile.STAR, RUNE_COLORS[i], Vector2(0.22, 0.05), Vector2(0.4, 0.9), {"gravity": 1.5, "drag": 1.6, "glow": 1.5})
	_vfx.burst(star, 22, at, Vector3.UP * 2.4, 2.4, 0.15)
	_vfx.lights.flash(at + Vector3.UP * 0.4, RUNE_COLORS[i], 7.0, 9.0, 0.9, VfxLights.Priority.BLAST)
	_vfx.bolt(at, at + Vector3.UP * 14.0, RUNE_COLORS[i], 0.16, 0.5, 0.0, 0.5)
