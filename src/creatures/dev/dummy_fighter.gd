class_name DummyFighter
extends CharacterBody3D
## Bia tập theo quy ước Combat: ghi lại mọi cú trúng và trả lời theo ý người viết test.

var faction := Combat.PLAYERS
var answer := HitInfo.Outcome.HURT
var hits: Array[HitInfo] = []
var alive := true


func _init() -> void:
	collision_layer = 2
	collision_mask = 1
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	var collider := CollisionShape3D.new()
	collider.shape = capsule
	collider.position.y = 0.9
	add_child(collider)
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.35
	mesh.height = 1.8
	var view := MeshInstance3D.new()
	view.mesh = mesh
	view.position.y = 0.9
	add_child(view)
	add_to_group(Combat.GROUP)


func take_hit(hit: HitInfo) -> HitInfo.Outcome:
	hits.append(hit)
	return answer


func is_alive() -> bool:
	return alive


func aim_point() -> Vector3:
	return global_position + Vector3.UP * 1.1


func on_parried(_by: Node3D) -> void:
	pass


func _physics_process(delta: float) -> void:
	global_position += velocity * delta
