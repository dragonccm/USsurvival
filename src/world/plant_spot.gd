class_name PlantSpot
extends RefCounted
## Một cây, khúc gỗ hoặc tảng đá cụ thể trên đảo, để gameplay chỉ vào.

var chunk: TerrainChunk
var coord: Vector2i ## của chunk lúc hỏi: chunk có thể đã bị thu về kho rồi dùng cho chỗ khác
var record: Dictionary ## {slot, index, key, position, scale, basis} trong chunk
var slot: ScatterSlot
var position: Vector3 ## toạ độ thế giới, ở gốc
var size: float


func id() -> StringName:
	return slot.id


func radius() -> float:
	return slot.def.collision_radius * size


func height() -> float:
	return slot.def.collision_height * size


func transform() -> Transform3D:
	return Transform3D((record.basis as Basis).scaled(Vector3.ONE * size), position)


## Sắc riêng của cây trong bộ rải (alpha là độ sáng ngẫu nhiên).
func tint() -> Color:
	var buffer: PackedFloat32Array = chunk.kept[Vector2i(record.slot, 0)]
	var at: int = record.index * ChunkBuilder.FLOATS_PER_INSTANCE + 12
	return Color(buffer[at], buffer[at + 1], buffer[at + 2], buffer[at + 3])


func is_live() -> bool:
	return is_instance_valid(chunk) and chunk.coord == coord and chunk.plants.has(record.key)
