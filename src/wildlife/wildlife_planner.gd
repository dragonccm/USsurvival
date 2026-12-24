class_name WildlifePlanner
## Chọn chỗ ở cho từng bầy từ seed. Thuần toán: cùng seed thì cùng bản đồ.

const FIELD := 300.0
const ATTEMPTS := 260 ## mỗi kiểu bầy
const PACK_GAP := 26.0 ## giữa hai bầy khác kiểu


## keep_out: (x, z, bán kính) nơi không bầy nào được ở (trại, tàn tích, mồ mả).
static func plan(world_seed: int, spawn: Vector3, ground: GroundMap, generator: IslandGenerator,
		packs: Array[PackDef], keep_out: Array[Vector3]) -> Array[WildSite]:
	var sites: Array[WildSite] = []
	for def in packs:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([world_seed, "wild", def.id])
		var made := 0
		for i in ATTEMPTS:
			if made >= def.count:
				break
			var greeting := made == 0 and def.greeting_ring != Vector2.ZERO and i < ATTEMPTS / 2
			var flat := Vector3(rng.randf_range(-FIELD, FIELD), 0.0, rng.randf_range(-FIELD, FIELD))
			if greeting:
				flat = spawn + Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU) * rng.randf_range(def.greeting_ring.x, def.greeting_ring.y)
			var luck := rng.randf()
			var clear := def.greeting_ring.x if greeting else def.min_from_start
			if not _fits(flat, def, spawn, clear, sites, ground, keep_out):
				continue
			if generator and not greeting and luck > _chance(generator, flat, def):
				continue
			sites.append(_settle(def, ground.at(flat), rng, sites.size()))
			made += 1
	return sites


static func _chance(generator: IslandGenerator, flat: Vector3, def: PackDef) -> float:
	var chance := generator.biome_weights(flat.x, flat.z).dot(def.biomes)
	if not def.lands.is_empty():
		var land := generator.land_weights(flat.x, flat.z)
		for i in mini(land.size(), def.lands.size()):
			chance += land[i] * def.lands[i]
	return chance


static func _fits(at: Vector3, def: PackDef, spawn: Vector3, clear: float, sites: Array[WildSite],
		ground: GroundMap, keep_out: Array[Vector3]) -> bool:
	if _flat(at, spawn) < clear:
		return false
	for zone in keep_out:
		if Vector2(at.x - zone.x, at.z - zone.y).length() < zone.z:
			return false
	for site in sites:
		if _flat(at, site.home) < (def.spacing if site.def == def else PACK_GAP):
			return false
	return ground.is_standable(at, 5.0, 2.4) and ground.height(at.x, at.z) > 1.5


static func _settle(def: PackDef, at: Vector3, rng: RandomNumberGenerator, index: int) -> WildSite:
	var site := WildSite.new()
	site.index = index
	site.def = def
	site.home = at
	for id in def.members:
		var span := def.members[id]
		for i in rng.randi_range(span.x, span.y):
			site.members.append(id)
	site.back_at.resize(site.members.size())
	site.back_at.fill(-1.0)
	return site


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
