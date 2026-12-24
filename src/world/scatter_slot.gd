class_name ScatterSlot
extends RefCounted
## Một loại vật rải đã nạp xong: mesh theo LOD và các luật mọc gom từ mọi biome có cùng id.
## Luồng phụ chỉ đọc các trường này.

const FINE_VIEW_DISTANCE := 100.0
const SMALL_VIEW_DISTANCE := 200.0

var id: StringName
var def: ScatterDef
var lods: Array[Mesh] = []
var rules: Array[ScatterDef] = []
var rule_biomes: PackedInt32Array = []


## Cỏ và dương xỉ: chỉ có quanh người chơi, chia chunk làm 4 ô để loại bỏ ngoài khung hình tốt hơn.
func is_fine() -> bool:
	return def.view_distance <= FINE_VIEW_DISTANCE


## Bụi rậm và cây non: đi xuyên qua được, cao ngang người.
func is_shrub() -> bool:
	return not is_fine() and def.collision_radius == 0.0


func max_scale() -> float:
	var most := 0.0
	for rule in rules:
		most = maxf(most, rule.scale_range.y)
	return most


## Bán kính khoảnh đất bị che tối ở cỡ 1; vật thấp ôm đất nên quầng tối phải thò ra ngoài thân. 0 khi chỉ dùng luật mọc, chưa nạp mesh.
func footprint() -> float:
	if lods.is_empty():
		return 0.0
	var size := lods[0].get_aabb().size
	return maxf(size.x, size.z) * (0.5 if def.collision_height > 2.5 else 0.75)


## Bụi và vật nhỏ: chỉ lod0 đổ bóng, bóng của chúng ở xa không ai thấy.
func casts_shadow(level: int) -> bool:
	return def.cast_shadow and (level == 0 or def.view_distance > SMALL_VIEW_DISTANCE)


func cells() -> int:
	return 2 if is_fine() else 1
