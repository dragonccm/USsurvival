class_name Camp
extends Node3D
## Trại khởi đầu: lều mở về phía điểm xuất phát, bếp cháy dưới mái, vài món ăn. Chỗ nghỉ và hồi sinh.

## Vị trí trong lều (mặt mở là -Z), góc xoay, loại và điểm tiện nghi, có va chạm không.
const FURNITURE: Array[Dictionary] = [
	{"id": "furs", "at": Vector3(-1.25, 0.02, 1.35), "yaw": 0.12, "points": 2, "solid": false},
	{"id": "table", "at": Vector3(1.85, 0.0, 1.0), "yaw": 0.0, "points": 1, "solid": true},
	{"id": "trophy", "at": Vector3(0.0, 0.0, 2.25), "yaw": 0.0, "points": 1, "solid": true},
]
const HEARTH_AT := Vector3(0.0, 0.0, -0.9)
const RESPAWN_AT := Vector3(-1.25, 0.05, -1.7)
const CLEARING := 4.3 ## vừa phủ hết sàn lều
const TABLE_TOP := 0.76
## Món bày sẵn: hai món trên bàn, hai món cạnh lối vào.
## Tránh x = 1.85: khe ván giữa bàn, tia dò mặt đất của Pickup lọt qua đó.
const FOOD: Array[Dictionary] = [
	{"id": &"mead", "at": Vector3(1.7, TABLE_TOP, 1.5)},
	{"id": &"meat", "at": Vector3(1.7, TABLE_TOP, 0.55)},
	{"id": &"soup", "at": Vector3(1.2, 0.05, -1.9)},
	{"id": &"mushroom", "at": Vector3(-1.9, 0.05, -3.4)},
]

var hearth: Hearth

var _world: Node


func setup(world: Node) -> void:
	_world = world
	var site := CampSite.find(world.generator)
	position = site.at
	rotation.y = site.facing
	if world.has_method(&"add_clearing"):
		world.add_clearing(position, CLEARING)
	if world.has_method(&"level_ground"):
		world.level_ground(position, CLEARING)
	add_child(CampGround.new(world, global_transform))
	add_child(CampParts.build("shelter", true, false))
	for item in FURNITURE:
		var prop := ComfortProp.new(StringName(item.id), item.points)
		prop.add_child(CampParts.build(item.id, item.solid))
		prop.position = item.at
		prop.rotation.y = item.yaw
		add_child(prop)
	hearth = Hearth.new(world)
	hearth.position = HEARTH_AT
	add_child(hearth)
	var state: WorldState = world.get(&"state")
	for i in FOOD.size():
		if state and i in state.camp_taken:
			continue
		var pickup := Pickup.drop(self, FOOD[i].id, _on_ground(FOOD[i].at))
		pickup.remove_from_group(Pickup.LOOSE) # trại tự nhớ món nào đã nhặt
		if state:
			pickup.taken.connect(func() -> void: state.camp_taken.append(i))


## Cạnh bếp lửa, quay lưng ra cửa lều.
func respawn_point() -> Vector3:
	return _on_ground(RESPAWN_AT)


## Đồ trong lều đứng trên nền trại; chỉ chỗ nào đất cao hơn nền mới nhấc lên.
func _on_ground(at: Vector3) -> Vector3:
	var spot := global_transform * at
	spot.y = maxf(spot.y, _world.height_at(spot.x, spot.z) + 0.05)
	return spot
