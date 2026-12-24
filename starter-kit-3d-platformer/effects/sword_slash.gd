extends Node3D
## Reveals a crescent from SwordHandAttachment and follows the sword swing.

const SLASH_SHADER: Shader = preload("res://effects/slash.gdshader")
const SLASH_GRADIENT: Texture2D = preload("res://effects/up_down.tga")

const ARC_SEGMENTS: int = 48
const ARC_START_DEGREES: float = -145.0
const ARC_SWEEP_DEGREES: float = 230.0
const INNER_RADIUS: float = 0.62
const OUTER_RADIUS: float = 1.52
const SWEEP_DURATION: float = 0.13
const FADE_DURATION: float = 0.25

## Which local sword axis points from the hand toward the blade tip.
enum ForwardAxis { BASIS_X, BASIS_NEG_X, BASIS_Y, BASIS_NEG_Y, BASIS_Z, BASIS_NEG_Z }
@export var forward_axis: ForwardAxis = ForwardAxis.BASIS_Z

var _mesh_instance: MeshInstance3D
var _material: ShaderMaterial
var _elapsed: float = 0.0
var _sweep_progress: float = 0.0
var _is_active: bool = false
var _hand_attachment: Node3D
var _weapon: Node3D
var _fallback_forward: Vector3 = Vector3.FORWARD


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh_instance)
	_material = ShaderMaterial.new()
	_material.shader = SLASH_SHADER
	_material.set_shader_parameter("Slash_Texture", SLASH_GRADIENT)
	_material.set_shader_parameter("duration", SWEEP_DURATION + FADE_DURATION)
	_material.set_shader_parameter("speed", 0.0)
	_material.set_shader_parameter("intensity", 1.2)
	_material.set_shader_parameter("flicker_speed", 9.0)
	_material.set_shader_parameter("flicker_strength", 0.05)
	_material.set_shader_parameter("fade_start", 0.62)
	_material.set_shader_parameter("fade_end", 1.0)
	_material.set_shader_parameter("emission_strength", 2.2)
	_material.set_shader_parameter("Bright_Color", Vector3(0.72, 0.94, 1.0))
	_material.set_shader_parameter("Mid_Color", Vector3(0.18, 0.62, 1.0))
	_material.set_shader_parameter("Dark_Color", Vector3(0.015, 0.08, 0.2))
	_material.set_shader_parameter("Gradient_Sharpness", 0.9)
	_mesh_instance.material_override = _material
	_mesh_instance.mesh = _build_arc_mesh(0.0)
	_mesh_instance.visible = false


func play_slash(weapon: Node3D, fallback_forward: Vector3) -> void:
	_hand_attachment = get_parent() as Node3D
	_weapon = weapon
	if not is_instance_valid(_hand_attachment) or not is_instance_valid(_weapon):
		return
	_fallback_forward = fallback_forward
	_sweep_progress = 0.0
	_elapsed = 0.0
	_material.set_shader_parameter("speed", 0.0)
	_mesh_instance.mesh = _build_arc_mesh(0.0)
	_mesh_instance.visible = true
	_is_active = true
	_update_transform_from_attachment()


func _process(delta: float) -> void:
	if not _is_active:
		return
	# Rebuild the transform from the animated sword every frame; there is no follow lag.
	_update_transform_from_attachment()

	_elapsed += delta
	var total_duration := SWEEP_DURATION + FADE_DURATION
	_material.set_shader_parameter("speed", _elapsed)
	if _sweep_progress < 1.0:
		_sweep_progress = minf(_elapsed / SWEEP_DURATION, 1.0)
		_mesh_instance.mesh = _build_arc_mesh(_sweep_progress)
	if _elapsed >= total_duration:
		_mesh_instance.visible = false
		_is_active = false


func _update_transform_from_attachment() -> void:
	if not is_instance_valid(_hand_attachment):
		return
	# Refresh transforms before sampling the animated hand and sword nodes.
	_hand_attachment.force_update_transform()
	if is_instance_valid(_weapon):
		_weapon.force_update_transform()
	var weapon_basis := _weapon.global_transform.basis if is_instance_valid(_weapon) else _hand_attachment.global_transform.basis
	var slash_forward := _axis_from_basis(weapon_basis)
	if slash_forward.length_squared() < 0.0001:
		slash_forward = _fallback_forward
	if slash_forward.length_squared() < 0.0001:
		slash_forward = Vector3.FORWARD
	slash_forward = slash_forward.normalized()

	# This project moves along local +Z; this cross-product keeps the arc unmirrored.
	var right := Vector3.UP.cross(slash_forward)
	if right.length_squared() < 0.0001:
		right = weapon_basis.x
	right = right.normalized()
	var up := slash_forward.cross(right).normalized()

	var target_basis := Basis(right, up, slash_forward).orthonormalized()
	var target_center := _hand_attachment.global_position
	global_transform = Transform3D(target_basis, target_center)


func _axis_from_basis(b: Basis) -> Vector3:
	match forward_axis:
		ForwardAxis.BASIS_X:
			return b.x
		ForwardAxis.BASIS_NEG_X:
			return -b.x
		ForwardAxis.BASIS_Y:
			return b.y
		ForwardAxis.BASIS_NEG_Y:
			return -b.y
		ForwardAxis.BASIS_Z:
			return b.z
		ForwardAxis.BASIS_NEG_Z:
			return -b.z
	return b.z


func _build_arc_mesh(reveal: float) -> ArrayMesh:
	var arc := ArrayMesh.new()
	if reveal <= 0.0:
		return arc
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var visible_segments := maxi(1, ceili(float(ARC_SEGMENTS) * reveal))
	for segment in range(visible_segments + 1):
		var progress := float(segment) / float(ARC_SEGMENTS)
		var angle := deg_to_rad(ARC_START_DEGREES + ARC_SWEEP_DEGREES * progress)
		var radial := Vector2(cos(angle), sin(angle))
		vertices.append(Vector3(radial.x * INNER_RADIUS, radial.y * INNER_RADIUS, 0.0))
		vertices.append(Vector3(radial.x * OUTER_RADIUS, radial.y * OUTER_RADIUS, 0.0))
		uvs.append(Vector2(progress, 0.0))
		uvs.append(Vector2(progress, 1.0))
		if segment > 0:
			var previous := (segment - 1) * 2
			var current := segment * 2
			indices.append_array(PackedInt32Array([previous, previous + 1, current, current, previous + 1, current + 1]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	arc.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return arc
