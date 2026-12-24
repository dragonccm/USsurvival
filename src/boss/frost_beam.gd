class_name FrostBeam
extends Node3D
## Hình của luồng hơi băng phun từ trái tim: vỏ xoắn, lõi trắng và ánh sáng chạy dọc.

const WIDTH := 0.62

var _shell := MeshInstance3D.new()
var _core := MeshInstance3D.new()
var _fx: BossFx
var _lights: Array[VfxLight] = []


func _init(fx: BossFx) -> void:
	_fx = fx
	var tube := CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.height = 1.0
	tube.radial_segments = 12
	tube.rings = 14
	tube.cap_top = false
	tube.cap_bottom = false
	for part: MeshInstance3D in [_shell, _core]:
		part.mesh = tube
		part.material_override = fx.materials[&"beam"]
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.extra_cull_margin = 3.0
		# Trục Y của ống nằm dọc -Z của node, gốc ở một đầu.
		var wide := WIDTH if part == _shell else WIDTH * 0.36
		part.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0) * Basis.from_scale(Vector3(wide, 1, wide)), Vector3(0, 0, -0.5))
		add_child(part)
	_core.set_instance_shader_parameter(&"core", 1.0)
	visible = false


func aim(from: Vector3, to: Vector3, power: float) -> void:
	var span := from.distance_to(to)
	global_transform = Transform3D(Basis.looking_at(to - from, Vector3.UP) * Basis.from_scale(Vector3(1, 1, span)), from)
	visible = true
	for part: MeshInstance3D in [_shell, _core]:
		part.set_instance_shader_parameter(&"power", power)
		part.set_instance_shader_parameter(&"span", span)
	if _lights.is_empty():
		for i in 2:
			_lights.append(_fx.vfx.lights.hold(from, BossFx.ICE_BLUE, 4.0, 10.0, VfxLights.Priority.BLAST))
	_lights[0].position = from.lerp(to, 0.35)
	_lights[1].position = to + Vector3.UP * 0.6
	for light in _lights:
		light.energy = 5.0 * power
	if randf() < 0.5:
		_fx.vfx.burst(BossFx._chip, 4, to, (from - to).normalized() * 3.0 + Vector3.UP * 3.0, 3.0, 0.3)
	_fx.vfx.burst(BossFx._flake, 2, from.lerp(to, randf()), Vector3.ZERO, 1.6, 0.4)


func stop() -> void:
	visible = false
	for light in _lights:
		light.release()
	_lights.clear()
