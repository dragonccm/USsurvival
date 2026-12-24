class_name DevGround
extends Node
## Thay World trong test trại: có địa hình thật nhưng không dựng chunk.

var generator: IslandGenerator


func _init(world_seed: int) -> void:
	generator = IslandGenerator.new(world_seed)


func height_at(x: float, z: float) -> float:
	return generator.surface_height(x, z)


func rain() -> float:
	return 0.0
