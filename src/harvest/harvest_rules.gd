class_name HarvestRules
extends RefCounted
## Mỗi loài cây, gỗ, đá chặt mấy nhát và cho gì. Một căn nhà nhỏ (30 mảnh, khoảng 60 gỗ) tốn 7 cây thường.

enum Kind { TREE, LOG, ROCK }

## yield: số vật liệu ở cỡ 1. blows: số nhát ở cỡ nhỏ nhất và lớn nhất. girth: bán kính thay cho cây non không có va chạm.
const RULES := {
	&"pine_young": {"kind": Kind.TREE, "blows": Vector2i(2, 2), "item": &"wood", "yield": 3.0, "resin": 0.1, "girth": 0.12},
	&"pine_bent": {"kind": Kind.TREE, "blows": Vector2i(3, 4), "item": &"wood", "yield": 6.0, "resin": 0.35},
	&"pine_a": {"kind": Kind.TREE, "blows": Vector2i(4, 4), "item": &"wood", "yield": 8.0, "resin": 0.35},
	&"pine_b": {"kind": Kind.TREE, "blows": Vector2i(4, 5), "item": &"wood", "yield": 8.5, "resin": 0.35},
	&"birch": {"kind": Kind.TREE, "blows": Vector2i(4, 4), "item": &"wood", "yield": 7.5, "extra": {&"fiber": 1.0}, "resin": 0.0},
	&"pine_old": {"kind": Kind.TREE, "blows": Vector2i(7, 7), "item": &"wood", "yield": 20.0, "resin": 1.0},
	&"log": {"kind": Kind.LOG, "blows": Vector2i(3, 4), "item": &"wood", "yield": 6.0, "resin": 0.0},
	&"stump": {"kind": Kind.LOG, "blows": Vector2i(3, 3), "item": &"wood", "yield": 3.0, "resin": 0.15},
	&"rock_a": {"kind": Kind.ROCK, "blows": Vector2i(4, 6), "item": &"stone", "yield": 5.0, "resin": 0.0},
	&"rock_b": {"kind": Kind.ROCK, "blows": Vector2i(4, 6), "item": &"stone", "yield": 5.0, "resin": 0.0},
	&"rocks": {"kind": Kind.ROCK, "blows": Vector2i(4, 6), "item": &"stone", "yield": 6.0, "resin": 0.0},
	&"cliff": {"kind": Kind.ROCK, "blows": Vector2i(6, 6), "item": &"stone", "yield": 9.0, "resin": 0.0},
	&"bog_tree": {"kind": Kind.TREE, "blows": Vector2i(4, 5), "item": &"wood", "yield": 9.0, "extra": {&"fiber": 1.0}, "resin": 0.2},
	&"drowned_birch": {"kind": Kind.TREE, "blows": Vector2i(4, 4), "item": &"wood", "yield": 7.0, "extra": {&"fiber": 1.0}, "resin": 0.0},
	&"palm": {"kind": Kind.TREE, "blows": Vector2i(4, 5), "item": &"wood", "yield": 7.0, "extra": {&"fiber": 1.2}, "resin": 0.0},
	&"thorn": {"kind": Kind.TREE, "blows": Vector2i(2, 3), "item": &"wood", "yield": 2.5, "extra": {&"fiber": 1.0, &"feather": 0.6, &"berries": 0.8}, "resin": 0.0},
	&"tamarisk": {"kind": Kind.TREE, "blows": Vector2i(3, 4), "item": &"wood", "yield": 3.5, "extra": {&"fiber": 1.0, &"feather": 0.5, &"berries": 0.5}, "resin": 0.0},
	&"redspire": {"kind": Kind.TREE, "blows": Vector2i(5, 6), "item": &"wood", "yield": 11.0, "extra": {&"fiber": 0.8, &"feather": 0.4}, "resin": 0.15},
	&"bogstone": {"kind": Kind.ROCK, "blows": Vector2i(3, 5), "item": &"stone", "yield": 4.0, "extra": {&"clay": 0.5}, "resin": 0.0},
	&"redrock": {"kind": Kind.ROCK, "blows": Vector2i(4, 6), "item": &"stone", "yield": 5.0, "resin": 0.0},
	&"emberstone": {"kind": Kind.ROCK, "blows": Vector2i(4, 6), "item": &"stone", "yield": 6.0, "extra": {&"ember_shard": 0.8}, "resin": 0.0},
	&"basalt": {"kind": Kind.ROCK, "blows": Vector2i(5, 7), "item": &"stone", "yield": 7.0, "extra": {&"ember_shard": 0.2}, "resin": 0.0},
	&"redarch": {"kind": Kind.ROCK, "blows": Vector2i(5, 7), "item": &"stone", "yield": 8.0, "resin": 0.0},
}
const RESIN_MAX := 2


static func blows(spot: PlantSpot) -> int:
	var span: Vector2i = RULES[spot.id()].blows
	var sizes := spot.slot.def.scale_range
	return roundi(remap(clampf(spot.size, sizes.x, sizes.y), sizes.x, sizes.y, span.x, span.y))


static func amount(spot: PlantSpot) -> int:
	return maxi(roundi(RULES[spot.id()].yield * spot.size), 1)


static func girth(spot: PlantSpot) -> float:
	return RULES[spot.id()].get("girth", spot.slot.def.collision_radius) * spot.size
