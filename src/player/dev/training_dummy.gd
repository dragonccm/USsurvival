class_name TrainingDummy
extends StaticBody3D
## Hình nộm tối thiểu theo quy ước Combat, cho sân tập và test: ghi lại mọi thứ xảy ra với nó.

var faction := Combat.UNDEAD
var hits: Array[HitInfo] = []
var parried := 0
var staggered := false
var alive := true


func _init() -> void:
	collision_layer = 4
	add_to_group(Combat.GROUP)
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.8
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = 0.9
	add_child(collider)
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.35
	mesh.height = 1.8
	var view := MeshInstance3D.new()
	view.mesh = mesh
	view.position.y = 0.9
	add_child(view)


func take_hit(hit: HitInfo) -> HitInfo.Outcome:
	hits.append(hit)
	Events.combat_hit.emit(aim_point(), HitInfo.Outcome.HURT, hit.total(), self)
	return HitInfo.Outcome.HURT


func is_alive() -> bool:
	return alive


func is_staggered() -> bool:
	return staggered


func aim_point() -> Vector3:
	return global_position + Vector3.UP * 1.1


func on_parried(_by: Node3D) -> void:
	parried += 1


## Đánh thử một đòn vào mục tiêu.
func attack(target: Node3D, amount := 12.0, stagger := 0.0, projectile := false) -> HitInfo.Outcome:
	var hit := HitInfo.create(self, faction, {&"slash": amount}, stagger)
	hit.is_projectile = projectile
	hit.knockback = 2.0
	return target.take_hit(hit)
