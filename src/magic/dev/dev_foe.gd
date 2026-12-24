class_name DevFoe
extends StaticBody3D
## Bia tập cho bệ thử và test phép: theo đúng quy ước Combat, không di chuyển.

var faction := Combat.UNDEAD
var health := 100.0
var state: PlayerState ## chỉ có khi đóng vai đồng đội
var status := StatusEffects.new()
var taken: Array[HitInfo] = []
var amounts: Array[float] = []
var immortal := false


func _init() -> void:
	collision_layer = 4
	collision_mask = 0
	var shape := CapsuleShape3D.new()
	shape.radius = 0.38
	shape.height = 1.8
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = 0.9
	add_child(collider)
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.38
	mesh.height = 1.8
	mesh.radial_segments = 10
	mesh.rings = 4
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.30, 0.33, 0.30)
	mesh.material = material
	var view := MeshInstance3D.new()
	view.mesh = mesh
	view.position.y = 0.9
	add_child(view)
	add_to_group(Combat.GROUP)


func is_alive() -> bool:
	return health > 0.0


func aim_point() -> Vector3:
	return global_position + Vector3.UP * 1.1


func on_parried(_by: Node3D) -> void:
	pass


func take_hit(hit: HitInfo) -> HitInfo.Outcome:
	if not is_alive() or not Combat.hostile(hit.faction, faction):
		return HitInfo.Outcome.IGNORED
	var amount := hit.total(status.resist())
	taken.append(hit)
	amounts.append(amount)
	if hit.status:
		status.apply(hit.status)
	if not immortal:
		health = maxf(health - amount, 0.0)
	var outcome := HitInfo.Outcome.HURT if is_alive() else HitInfo.Outcome.KILLED
	Events.combat_hit.emit(aim_point(), outcome, amount, self)
	return outcome
