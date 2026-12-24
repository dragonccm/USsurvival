class_name NorseIcons
extends RefCounted
## Hình khắc nhỏ vẽ bằng đa giác: món ăn, phép, trạng thái. Toạ độ trong ô -1..1, y xuống.

const INK := Color(0.03, 0.03, 0.035, 0.9)


static func draw(item: CanvasItem, id: StringName, center: Vector2, radius: float, tint: Color) -> void:
	item.draw_set_transform(center, 0.0, Vector2.ONE * radius)
	match id:
		&"meat": _meat(item, tint)
		&"honey": _honey(item, tint)
		&"soup": _soup(item, tint)
		&"mead": _mead(item, tint)
		&"mushroom": _mushroom(item, tint)
		&"chain_lightning", &"lightning": _bolt(item, tint)
		&"fireball", &"projectile", &"fire", &"burning": _flame(item, tint, Vector2(0, 0.05), 1.0)
		&"ward": _ward(item, tint)
		&"summon_wolf", &"summon", &"wolf": _wolf(item, tint)
		&"gungnir": _gungnir(item, tint)
		&"fimbulvetr": _fimbulvetr(item, tint)
		&"rested": _rested(item, tint)
		&"wet": _drop(item, tint)
		&"wood": _wood(item, tint)
		&"stone": _stone(item, tint)
		&"resin": _resin(item, tint)
		&"bone": _bone(item, tint)
		&"rune_fire": _tablet(item, tint, [Vector2(0.24, -0.46), Vector2(-0.22, 0.0), Vector2(0.24, 0.46)])
		&"rune_frost": _tablet(item, tint, [Vector2(0.0, -0.5), Vector2(0.0, 0.5)])
		&"rune_storm": _tablet(item, tint, [Vector2(-0.16, 0.52), Vector2(-0.16, -0.52), Vector2(-0.16, -0.28), Vector2(0.26, 0.0), Vector2(-0.16, 0.26)])
		&"giant_heart": _heart(item, tint)
		&"chilled", &"frost", &"frozen": _snowflake(item, tint)
		# Đồ nghề
		&"axe", &"iron_axe": _axe(item, tint)
		&"shovel": _shovel(item, tint)
		&"pickaxe": _pickaxe(item, tint)
		&"bow": _bow(item, tint)
		&"spear": _spear(item, tint)
		&"hand_torch": _torch(item, tint)
		&"iron_sword": _sword(item, tint)
		# Đồ mặc
		&"wolf_cloak": _cloak(item, tint)
		&"leather_armor", &"iron_armor": _armor(item, tint, id == &"iron_armor")
		&"iron_helm": _helm(item, tint)
		&"swamp_boots": _boot(item, tint)
		&"ember_amulet": _amulet(item, tint)
		# Vật liệu
		&"arrow": _arrow(item, tint)
		&"fiber": _fiber(item, tint)
		&"hide": _hide(item, tint)
		&"feather": _feather(item, tint)
		&"clay": _clay(item, tint)
		&"dirt": _dirt(item, tint)
		&"charcoal": _charcoal(item, tint)
		&"rope": _rope(item, tint)
		&"leather": _leather(item, tint)
		&"iron_ore": _iron_ore(item, tint)
		&"iron_ingot": _ingot(item, tint)
		&"ember_shard": _ember_shard(item, tint)
		&"fish_raw": _fish(item, tint, false)
		&"venom_gland": _gland(item, tint)
		&"troll_blood": _vial(item, tint)
		&"spirit_dust": _dust(item, tint)
		# Món ăn
		&"berries": _berries(item, tint)
		&"berry_pie": _pie(item, tint)
		&"grilled_meat": _grilled_meat(item, tint)
		&"grilled_fish": _fish(item, tint, true)
		&"hunter_stew": _stew(item, tint)
		&"healing_potion": _potion(item, tint, &"healing")
		&"antidote": _potion(item, tint, &"antidote")
		&"frost_potion": _potion(item, tint, &"frost")
		&"night_potion": _potion(item, tint, &"night")
		_: _rune(item, tint)
	item.draw_set_transform(Vector2.ZERO)


## Khối có viền mực và nửa dưới tối hơn: nổi rõ trên nền sắt.
static func _solid(item: CanvasItem, points: PackedVector2Array, color: Color) -> void:
	var outline := points.duplicate()
	outline.append(points[0])
	item.draw_polyline(outline, INK, 0.2, true)
	var shades := PackedColorArray()
	for p in points:
		shades.append(color.lightened(0.2).lerp(color.darkened(0.3), clampf(p.y * 0.5 + 0.5, 0.0, 1.0)))
	item.draw_polygon(points, shades)


static func _line(item: CanvasItem, points: PackedVector2Array, color: Color, width := 0.13) -> void:
	item.draw_polyline(points, INK, width + 0.14, true)
	item.draw_polyline(points, color, width, true)


static func _oval(center: Vector2, size: Vector2, tilt := 0.0, from := 0.0, to := TAU) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 20:
		var angle := lerpf(from, to, i / (20.0 if is_equal_approx(to - from, TAU) else 19.0))
		points.append(center + (Vector2.from_angle(angle) * size).rotated(tilt))
	return points


static func _meat(item: CanvasItem, tint: Color) -> void:
	var bone := NorseStyle.BONE
	_line(item, [Vector2(0.1, 0.1), Vector2(0.62, 0.62)], bone, 0.2)
	_solid(item, _oval(Vector2(0.76, 0.56), Vector2(0.15, 0.15)), bone)
	_solid(item, _oval(Vector2(0.58, 0.76), Vector2(0.15, 0.15)), bone)
	_solid(item, _oval(Vector2(-0.2, -0.2), Vector2(0.68, 0.5), PI / 4.0), tint)
	item.draw_polyline([Vector2(-0.52, -0.3), Vector2(-0.3, -0.52)], tint.lightened(0.45), 0.09, true)


static func _honey(item: CanvasItem, tint: Color) -> void:
	_solid(item, [Vector2(-0.5, -0.4), Vector2(0.5, -0.4), Vector2(0.68, 0.1), Vector2(0.45, 0.78), Vector2(-0.45, 0.78),
		Vector2(-0.68, 0.1)], Color(0.5, 0.34, 0.22))
	_solid(item, [Vector2(-0.58, -0.62), Vector2(0.58, -0.62), Vector2(0.58, -0.3), Vector2(0.34, -0.3), Vector2(0.28, 0.22),
		Vector2(0.12, 0.22), Vector2(0.06, -0.24), Vector2(-0.16, -0.24), Vector2(-0.22, 0.02), Vector2(-0.36, 0.02),
		Vector2(-0.4, -0.3), Vector2(-0.58, -0.3)], tint)


static func _soup(item: CanvasItem, tint: Color) -> void:
	_solid(item, _oval(Vector2(0, 0.05), Vector2(0.78, 0.7), 0.0, 0.0, PI), Color(0.44, 0.32, 0.22))
	_solid(item, _oval(Vector2(0, 0.05), Vector2(0.78, 0.2)), tint)
	for x: float in [-0.3, 0.05, 0.4]:
		_line(item, [Vector2(x, -0.3), Vector2(x - 0.1, -0.48), Vector2(x + 0.06, -0.64), Vector2(x - 0.04, -0.84)],
			NorseStyle.BONE, 0.07)


static func _mead(item: CanvasItem, tint: Color) -> void:
	_solid(item, [Vector2(-0.2, -0.55), Vector2(0.7, -0.4), Vector2(0.62, 0.08), Vector2(0.3, 0.5), Vector2(-0.2, 0.74),
		Vector2(-0.82, 0.78), Vector2(-0.34, 0.46), Vector2(-0.08, 0.1)], Color(0.74, 0.66, 0.52))
	_solid(item, _oval(Vector2(0.25, -0.5), Vector2(0.5, 0.17), 0.165), tint)
	_line(item, [Vector2(0.02, 0.0), Vector2(0.6, 0.12)], NorseStyle.GOLD, 0.1)


static func _mushroom(item: CanvasItem, tint: Color) -> void:
	_solid(item, [Vector2(-0.2, 0.0), Vector2(0.2, 0.0), Vector2(0.28, 0.8), Vector2(-0.28, 0.8)], NorseStyle.BONE)
	_solid(item, _oval(Vector2(0, 0.08), Vector2(0.8, 0.82), 0.0, PI, TAU), tint)
	for dot: Vector3 in [Vector3(-0.38, -0.22, 0.12), Vector3(0.08, -0.44, 0.14), Vector3(0.44, -0.12, 0.09)]:
		item.draw_circle(Vector2(dot.x, dot.y), dot.z, tint.lightened(0.6))


static func _bolt(item: CanvasItem, tint: Color) -> void:
	_solid(item, [Vector2(0.3, -0.9), Vector2(-0.5, 0.12), Vector2(-0.04, 0.12), Vector2(-0.3, 0.9), Vector2(0.55, -0.2),
		Vector2(0.08, -0.2)], tint)


static func _flame(item: CanvasItem, tint: Color, at: Vector2, size: float) -> void:
	var outer: PackedVector2Array = [Vector2(0.05, -0.92), Vector2(0.2, -0.45), Vector2(0.42, -0.6), Vector2(0.64, 0.12),
		Vector2(0.48, 0.6), Vector2(0, 0.82), Vector2(-0.48, 0.6), Vector2(-0.64, 0.12), Vector2(-0.42, -0.3), Vector2(-0.24, -0.12)]
	var inner: PackedVector2Array = [Vector2(0.06, -0.2), Vector2(0.3, 0.3), Vector2(0.18, 0.62), Vector2(-0.18, 0.62),
		Vector2(-0.28, 0.3)]
	for i in outer.size():
		outer[i] = at + outer[i] * size
	for i in inner.size():
		inner[i] = at + inner[i] * size
	_solid(item, outer, tint)
	item.draw_colored_polygon(inner, tint.lightened(0.55))


## Khiên tròn khắc rune Algiz (bảo hộ).
static func _ward(item: CanvasItem, tint: Color) -> void:
	_solid(item, _oval(Vector2.ZERO, Vector2(0.86, 0.86)), tint.darkened(0.55))
	item.draw_arc(Vector2.ZERO, 0.8, 0.0, TAU, 32, tint, 0.1, true)
	for stroke: PackedVector2Array in [
			PackedVector2Array([Vector2(0, 0.56), Vector2(0, -0.56)]),
			PackedVector2Array([Vector2(-0.4, -0.42), Vector2(0, 0.0), Vector2(0.4, -0.42)])]:
		_line(item, stroke, tint.lightened(0.35), 0.13)


static func _wolf(item: CanvasItem, tint: Color) -> void:
	_solid(item, [Vector2(-0.72, -0.86), Vector2(-0.3, -0.42), Vector2(0.3, -0.42), Vector2(0.72, -0.86), Vector2(0.78, -0.05),
		Vector2(0.4, 0.3), Vector2(0.2, 0.84), Vector2(-0.2, 0.84), Vector2(-0.4, 0.3), Vector2(-0.78, -0.05)], tint)
	for side: float in [-1.0, 1.0]:
		item.draw_colored_polygon([Vector2(side * 0.5, -0.14), Vector2(side * 0.16, 0.06), Vector2(side * 0.42, 0.08)], INK)
	item.draw_colored_polygon([Vector2(-0.14, 0.6), Vector2(0.14, 0.6), Vector2(0, 0.78)], INK)


## Giáo cắm xuống giữa hai tia sét.
static func _gungnir(item: CanvasItem, tint: Color) -> void:
	_line(item, _oval(Vector2(0, 0.66), Vector2(0.72, 0.2), 0.0, 0.0, PI), tint.darkened(0.2), 0.1)
	_line(item, [Vector2(-0.86, -0.4), Vector2(-0.42, -0.1), Vector2(-0.62, 0.06), Vector2(-0.3, 0.42)], tint.lightened(0.3), 0.09)
	_line(item, [Vector2(0.86, -0.4), Vector2(0.42, -0.1), Vector2(0.62, 0.06), Vector2(0.3, 0.42)], tint.lightened(0.3), 0.09)
	_line(item, [Vector2(0, -0.98), Vector2(0, 0.0)], NorseStyle.BONE, 0.13)
	_solid(item, [Vector2(0, 0.86), Vector2(-0.27, 0.12), Vector2(-0.1, -0.12), Vector2(0.1, -0.12), Vector2(0.27, 0.12)], tint)
	_line(item, [Vector2(-0.26, -0.22), Vector2(0.26, -0.22)], tint, 0.1)


## Bông tuyết sáu cánh toả từ một vòng gió xoáy.
static func _fimbulvetr(item: CanvasItem, tint: Color) -> void:
	for i in 6:
		var ray := Vector2.from_angle(i * TAU / 6.0 - PI / 2.0)
		var side := ray.orthogonal()
		_line(item, [ray * 0.2, ray * 0.94], tint.lightened(0.35), 0.11)
		_line(item, [ray * 0.84 + side * 0.24, ray * 0.6, ray * 0.84 - side * 0.24], tint, 0.09)
	_solid(item, _oval(Vector2.ZERO, Vector2(0.27, 0.27)), tint)
	for k in 3:
		var from := k * TAU / 3.0
		_line(item, _oval(Vector2.ZERO, Vector2(0.52, 0.52), 0.0, from, from + 1.25), tint.lightened(0.6), 0.07)


static func _rested(item: CanvasItem, tint: Color) -> void:
	_flame(item, Color(0.92, 0.55, 0.24), Vector2(0, 0.38), 0.56)
	_line(item, [Vector2(-0.9, 0.12), Vector2(0, -0.72), Vector2(0.9, 0.12)], tint, 0.17)
	_line(item, [Vector2(-0.16, -0.9), Vector2(0, -0.72), Vector2(0.16, -0.9)], tint, 0.1)


static func _drop(item: CanvasItem, tint: Color) -> void:
	var points := _oval(Vector2(0, 0.28), Vector2(0.54, 0.54), 0.0, -0.35, PI + 0.35)
	points.append(Vector2(0, -0.88))
	_solid(item, points, tint)
	item.draw_arc(Vector2(0, 0.28), 0.32, PI * 0.55, PI * 0.95, 8, tint.lightened(0.6), 0.09, true)


static func _snowflake(item: CanvasItem, tint: Color) -> void:
	for i in 6:
		var ray := Vector2.from_angle(TAU * i / 6.0 + PI / 6.0)
		_line(item, [Vector2.ZERO, ray * 0.86], tint, 0.1)
		for side: float in [-0.7, 0.7]:
			_line(item, [ray * 0.48, ray * 0.48 + ray.rotated(side) * 0.3], tint, 0.08)


static func _rune(item: CanvasItem, tint: Color) -> void:
	_solid(item, [Vector2(0, -0.8), Vector2(0.6, 0), Vector2(0, 0.8), Vector2(-0.6, 0)], tint)


## Hai khúc gỗ nằm, một khúc gác trên, đầu cắt thấy vòng năm.
static func _wood(item: CanvasItem, tint: Color) -> void:
	for at: Vector2 in [Vector2(0.0, 0.42), Vector2(0.06, -0.34)]:
		_solid(item, [at + Vector2(-0.62, -0.32), at + Vector2(0.78, -0.32), at + Vector2(0.78, 0.32), at + Vector2(-0.62, 0.32)], tint.darkened(0.35))
		_line(item, [at + Vector2(-0.2, -0.05), at + Vector2(0.55, -0.05)], tint.darkened(0.55), 0.04)
		_solid(item, _oval(at + Vector2(-0.6, 0.0), Vector2(0.24, 0.34)), tint.lightened(0.25))
		item.draw_polyline(_oval(at + Vector2(-0.6, 0.0), Vector2(0.12, 0.18)), tint.darkened(0.3), 0.06, true)


static func _stone(item: CanvasItem, tint: Color) -> void:
	_solid(item, [Vector2(-0.8, 0.5), Vector2(-0.62, -0.2), Vector2(-0.12, -0.68), Vector2(0.48, -0.5), Vector2(0.84, 0.14), Vector2(0.62, 0.6), Vector2(-0.3, 0.7)], tint)
	item.draw_colored_polygon([Vector2(-0.12, -0.6), Vector2(0.44, -0.44), Vector2(0.16, -0.02), Vector2(-0.4, -0.06)], tint.lightened(0.35))
	item.draw_polyline([Vector2(0.16, -0.02), Vector2(0.3, 0.6)], tint.darkened(0.45), 0.08, true)


static func _resin(item: CanvasItem, tint: Color) -> void:
	_solid(item, _oval(Vector2(0.5, 0.5), Vector2(0.3, 0.32)), tint.darkened(0.12))
	var points := _oval(Vector2(-0.12, 0.24), Vector2(0.56, 0.56), 0.0, -0.3, PI + 0.3)
	points.append_array([Vector2(-0.3, -0.4), Vector2(-0.04, -0.9), Vector2(0.14, -0.4)])
	_solid(item, points, tint)
	item.draw_circle(Vector2(-0.3, 0.12), 0.15, tint.lightened(0.65))


static func _bone(item: CanvasItem, tint: Color) -> void:
	for flip: float in [-1.0, 1.0]:
		var a := Vector2(-0.52 * flip, -0.52)
		_line(item, [a, -a], tint if flip > 0.0 else tint.darkened(0.2), 0.2)
		for end: Vector2 in [a, -a]:
			for side: float in [-1.0, 1.0]:
				_solid(item, _oval(end * 1.12 + end.normalized().orthogonal() * side * 0.15, Vector2(0.17, 0.17)), tint if flip > 0.0 else tint.darkened(0.2))


## Phiến đá khắc một rune rực sáng.
static func _tablet(item: CanvasItem, tint: Color, stroke: PackedVector2Array) -> void:
	_solid(item, [Vector2(-0.52, 0.84), Vector2(-0.66, -0.3), Vector2(-0.3, -0.84), Vector2(0.34, -0.88), Vector2(0.68, -0.24), Vector2(0.56, 0.84)],
		Color(0.34, 0.36, 0.41, tint.a).lerp(Color(tint, tint.a), 0.12))
	item.draw_polyline(stroke, Color(tint, 0.35 * tint.a), 0.42, true)
	item.draw_polyline(stroke, tint.lightened(0.3), 0.17, true)


static func _heart(item: CanvasItem, tint: Color) -> void:
	_solid(item, [Vector2(0.0, 0.88), Vector2(-0.72, 0.1), Vector2(-0.76, -0.44), Vector2(-0.4, -0.78), Vector2(-0.06, -0.42), Vector2(0.3, -0.84),
		Vector2(0.76, -0.5), Vector2(0.7, 0.12)], tint.darkened(0.25))
	item.draw_colored_polygon([Vector2(-0.06, -0.3), Vector2(0.32, -0.62), Vector2(0.5, -0.2), Vector2(0.0, 0.5)], tint.lightened(0.35))
	item.draw_polyline([Vector2(-0.06, -0.4), Vector2(-0.3, 0.02), Vector2(-0.08, 0.26), Vector2(0.0, 0.8)], Color(1, 1, 1, 0.8 * tint.a), 0.07, true)


# --- Đồ nghề ---

static func _axe(item: CanvasItem, tint: Color) -> void:
	_line(item, [Vector2(-0.44, 0.86), Vector2(0.32, -0.7)], Color(0.55, 0.36, 0.2), 0.16)
	_solid(item, [Vector2(0.08, -0.88), Vector2(0.76, -0.62), Vector2(0.9, -0.06), Vector2(0.58, -0.2), Vector2(0.3, -0.44), Vector2(0.04, -0.54)], tint)
	_line(item, [Vector2(0.68, -0.54), Vector2(0.8, -0.12)], tint.lightened(0.55), 0.06)
	_line(item, [Vector2(-0.36, -0.54), Vector2(0.04, -0.48)], Color(0.25, 0.17, 0.1), 0.07)


static func _shovel(item: CanvasItem, tint: Color) -> void:
	_line(item, [Vector2(0, -0.94), Vector2(0, 0.2)], Color(0.55, 0.36, 0.2), 0.14)
	_solid(item, [Vector2(-0.46, 0.12), Vector2(0.46, 0.12), Vector2(0.38, 0.68), Vector2(0, 0.95), Vector2(-0.38, 0.68)], tint)
	_line(item, [Vector2(-0.24, -0.88), Vector2(0.24, -0.88)], Color(0.72, 0.52, 0.32), 0.1)
	_line(item, [Vector2(0, 0.26), Vector2(0, 0.78)], tint.darkened(0.35), 0.05)


static func _pickaxe(item: CanvasItem, tint: Color) -> void:
	_line(item, [Vector2(0, 0.94), Vector2(0, -0.24)], Color(0.55, 0.36, 0.2), 0.14)
	_solid(item, [Vector2(-0.88, -0.14), Vector2(-0.46, -0.58), Vector2(0, -0.78), Vector2(0.46, -0.58), Vector2(0.88, -0.14),
		Vector2(0.5, -0.34), Vector2(0, -0.46), Vector2(-0.5, -0.34)], tint)
	_line(item, [Vector2(-0.66, -0.32), Vector2(-0.46, -0.5)], tint.lightened(0.45), 0.05)
	_line(item, [Vector2(0.66, -0.32), Vector2(0.46, -0.5)], tint.lightened(0.45), 0.05)


static func _bow(item: CanvasItem, tint: Color) -> void:
	var curve := PackedVector2Array([Vector2(-0.34, -0.86), Vector2(0.22, -0.66), Vector2(0.58, -0.24), Vector2(0.68, 0),
		Vector2(0.58, 0.24), Vector2(0.22, 0.66), Vector2(-0.34, 0.86)])
	_line(item, curve, Color(0.58, 0.38, 0.2), 0.15)
	_line(item, [Vector2(-0.34, -0.86), Vector2(-0.34, 0.86)], NorseStyle.BONE.darkened(0.12), 0.05)
	_line(item, [Vector2(-0.82, 0), Vector2(0.72, 0)], NorseStyle.BONE, 0.08)
	_solid(item, [Vector2(0.9, 0), Vector2(0.58, -0.18), Vector2(0.64, 0), Vector2(0.58, 0.18)], tint)


static func _spear(item: CanvasItem, tint: Color) -> void:
	_line(item, [Vector2(-0.74, 0.84), Vector2(0.4, -0.4)], Color(0.55, 0.36, 0.2), 0.13)
	_solid(item, [Vector2(0.94, -0.94), Vector2(0.62, -0.3), Vector2(0.34, -0.34), Vector2(0.3, -0.62)], tint)
	_line(item, [Vector2(0.18, -0.18), Vector2(0.3, -0.3)], NorseStyle.GOLD, 0.08)


static func _torch(item: CanvasItem, tint: Color) -> void:
	_line(item, [Vector2(-0.14, 0.9), Vector2(0.02, 0.08)], Color(0.55, 0.36, 0.2), 0.15)
	_solid(item, [Vector2(-0.28, 0.08), Vector2(0.3, 0.08), Vector2(0.2, -0.16), Vector2(-0.2, -0.16)], Color(0.36, 0.28, 0.18))
	_flame(item, tint if tint.a > 0.5 else Color(1.0, 0.62, 0.2), Vector2(0.02, -0.5), 0.72)


static func _sword(item: CanvasItem, tint: Color) -> void:
	_solid(item, [Vector2(0, -0.96), Vector2(0.16, -0.72), Vector2(0.16, 0.18), Vector2(-0.16, 0.18), Vector2(-0.16, -0.72)], tint)
	_line(item, [Vector2(0, -0.76), Vector2(0, 0.08)], tint.lightened(0.55), 0.06)
	_solid(item, [Vector2(-0.52, 0.16), Vector2(0.52, 0.16), Vector2(0.52, 0.32), Vector2(-0.52, 0.32)], NorseStyle.GOLD_DARK)
	_line(item, [Vector2(0, 0.3), Vector2(0, 0.72)], Color(0.35, 0.23, 0.14), 0.14)
	_solid(item, _oval(Vector2(0, 0.8), Vector2(0.16, 0.16)), NorseStyle.GOLD)


# --- Đồ mặc ---

static func _cloak(item: CanvasItem, tint: Color) -> void:
	_solid(item, [Vector2(-0.74, -0.72), Vector2(-0.24, -0.86), Vector2(0, -0.6), Vector2(0.24, -0.86), Vector2(0.74, -0.72),
		Vector2(0.88, 0.06), Vector2(0.54, 0.84), Vector2(0, 0.94), Vector2(-0.54, 0.84), Vector2(-0.88, 0.06)], tint)
	for side: float in [-1.0, 1.0]:
		_solid(item, [Vector2(side * 0.56, -0.76), Vector2(side * 0.24, -0.94), Vector2(side * 0.34, -0.56)], tint.lightened(0.25))
	for i in 5:
		item.draw_circle(Vector2(-0.36 + i * 0.18, -0.52 + absf(i - 2) * 0.05), 0.09, Color(NorseStyle.BONE, 0.5))


static func _armor(item: CanvasItem, tint: Color, iron: bool) -> void:
	_solid(item, [Vector2(-0.72, -0.72), Vector2(-0.3, -0.56), Vector2(0, -0.7), Vector2(0.3, -0.56), Vector2(0.72, -0.72),
		Vector2(0.54, 0.08), Vector2(0.44, 0.82), Vector2(-0.44, 0.82), Vector2(-0.54, 0.08)], tint)
	_line(item, [Vector2(0, -0.62), Vector2(0, 0.8)], tint.darkened(0.35), 0.06)
	_line(item, [Vector2(-0.46, 0.32), Vector2(0.46, 0.32)], NorseStyle.GOLD_DARK if iron else Color(0.28, 0.2, 0.13), 0.08)
	if iron:
		for side: float in [-1.0, 1.0]:
			_solid(item, [Vector2(side * 0.7, -0.7), Vector2(side * 0.38, -0.5), Vector2(side * 0.56, -0.12)], tint.lightened(0.25))
		item.draw_circle(Vector2(0, -0.18), 0.11, NorseStyle.GOLD)


static func _helm(item: CanvasItem, tint: Color) -> void:
	_solid(item, [Vector2(-0.58, 0.22), Vector2(-0.64, -0.24), Vector2(-0.38, -0.7), Vector2(0, -0.88), Vector2(0.38, -0.7),
		Vector2(0.64, -0.24), Vector2(0.58, 0.22), Vector2(0.22, 0.22), Vector2(0.18, 0.76), Vector2(0, 0.86), Vector2(-0.18, 0.76), Vector2(-0.22, 0.22)], tint)
	_line(item, [Vector2(-0.52, -0.06), Vector2(0.52, -0.06)], INK, 0.1)
	_line(item, [Vector2(0, -0.78), Vector2(0, 0.72)], tint.lightened(0.4), 0.08)


static func _boot(item: CanvasItem, tint: Color) -> void:
	_solid(item, [Vector2(-0.46, -0.8), Vector2(-0.02, -0.8), Vector2(0.02, 0.02), Vector2(0.28, 0.18), Vector2(0.74, 0.26),
		Vector2(0.84, 0.56), Vector2(0.76, 0.8), Vector2(-0.46, 0.8)], tint)
	_line(item, [Vector2(-0.5, -0.62), Vector2(0.04, -0.62)], tint.lightened(0.35), 0.1)
	_line(item, [Vector2(-0.48, 0.8), Vector2(0.78, 0.8)], INK, 0.12)
	_line(item, [Vector2(0.02, 0.26), Vector2(0.64, 0.36)], tint.darkened(0.35), 0.06)


static func _amulet(item: CanvasItem, tint: Color) -> void:
	var chain := PackedVector2Array([Vector2(-0.58, -0.88), Vector2(-0.5, -0.4), Vector2(-0.22, -0.18), Vector2(0, -0.1),
		Vector2(0.22, -0.18), Vector2(0.5, -0.4), Vector2(0.58, -0.88)])
	_line(item, chain, NorseStyle.GOLD_DARK, 0.08)
	_solid(item, [Vector2(0, -0.12), Vector2(0.44, 0.34), Vector2(0, 0.88), Vector2(-0.44, 0.34)], tint)
	_flame(item, tint.lightened(0.35), Vector2(0, 0.34), 0.34)


# --- Vật liệu ---

static func _arrow(item: CanvasItem, tint: Color) -> void:
	_line(item, [Vector2(-0.76, 0.76), Vector2(0.62, -0.62)], Color(0.58, 0.4, 0.22), 0.1)
	_solid(item, [Vector2(0.9, -0.9), Vector2(0.42, -0.66), Vector2(0.64, -0.62), Vector2(0.66, -0.42)], tint)
	_solid(item, [Vector2(-0.84, 0.48), Vector2(-0.42, 0.66), Vector2(-0.52, 0.36), Vector2(-0.7, 0.26)], NorseStyle.BONE)
	_solid(item, [Vector2(-0.6, 0.88), Vector2(-0.28, 0.62), Vector2(-0.5, 0.5), Vector2(-0.74, 0.68)], NorseStyle.BONE.darkened(0.15))


static func _fiber(item: CanvasItem, tint: Color) -> void:
	for i in 5:
		var sway := (i - 2) * 0.14
		_line(item, [Vector2(sway * 0.4, -0.88), Vector2(sway, 0.0), Vector2(sway * 0.7, 0.88)], tint.lightened(0.12 * (i % 2)), 0.09)
	_line(item, [Vector2(-0.32, 0.12), Vector2(0.32, 0.2)], Color(0.35, 0.24, 0.14), 0.16)


static func _hide(item: CanvasItem, tint: Color) -> void:
	_solid(item, [Vector2(-0.86, -0.74), Vector2(-0.36, -0.5), Vector2(-0.14, -0.76), Vector2(0, -0.46), Vector2(0.14, -0.76),
		Vector2(0.36, -0.5), Vector2(0.86, -0.74), Vector2(0.7, -0.16), Vector2(0.86, 0.3), Vector2(0.42, 0.14), Vector2(0.24, 0.76),
		Vector2(0, 0.9), Vector2(-0.24, 0.76), Vector2(-0.42, 0.14), Vector2(-0.86, 0.3), Vector2(-0.7, -0.16)], tint)
	item.draw_colored_polygon([Vector2(-0.3, -0.24), Vector2(0, -0.36), Vector2(0.28, -0.2), Vector2(0, 0.42)], Color(tint, 0.35).lightened(0.25))


static func _feather(item: CanvasItem, tint: Color) -> void:
	_line(item, [Vector2(-0.66, 0.7), Vector2(0.62, -0.72)], NorseStyle.BONE.darkened(0.2), 0.07)
	_solid(item, [Vector2(0.68, -0.86), Vector2(0.48, -0.24), Vector2(0.06, 0.12), Vector2(-0.2, -0.04), Vector2(0.14, -0.46), Vector2(0.4, -0.74)], tint)
	for i in 4:
		var t := 0.2 + i * 0.16
		_line(item, [Vector2(-0.3 + t, 0.34 - t * 1.4), Vector2(-0.02 + t, 0.12 - t * 1.4)], tint.lightened(0.35), 0.04)


static func _clay(item: CanvasItem, tint: Color) -> void:
	_solid(item, _oval(Vector2(0, 0.16), Vector2(0.78, 0.6)), tint)
	_solid(item, _oval(Vector2(-0.12, 0.38), Vector2(0.46, 0.3)), tint.lightened(0.2))
	item.draw_arc(Vector2(-0.08, 0.12), 0.3, 0.3, 4.2, 12, tint.darkened(0.38), 0.06, true)
	item.draw_arc(Vector2(0.24, -0.1), 0.16, 0.2, 3.8, 10, tint.darkened(0.3), 0.05, true)


static func _dirt(item: CanvasItem, tint: Color) -> void:
	_solid(item, [Vector2(-0.86, 0.56), Vector2(-0.5, 0.02), Vector2(-0.14, -0.18), Vector2(0.2, -0.08), Vector2(0.54, 0.18),
		Vector2(0.86, 0.6), Vector2(0.5, 0.78), Vector2(-0.44, 0.78)], tint)
	for dot: Vector3 in [Vector3(-0.36, 0.34, 0.09), Vector3(0.18, 0.48, 0.08), Vector3(0.46, 0.24, 0.07)]:
		item.draw_circle(Vector2(dot.x, dot.y), dot.z, tint.darkened(0.35))
	for x: float in [-0.24, 0.02, 0.26]:
		_line(item, [Vector2(x, -0.14), Vector2(x - 0.12, -0.58)], Color(0.36, 0.62, 0.22), 0.07)


static func _charcoal(item: CanvasItem, tint: Color) -> void:
	for chunk: Array in [[Vector2(-0.26, 0.24), 0.0], [Vector2(0.34, -0.12), 0.45], [Vector2(-0.2, -0.42), -0.35]]:
		var at: Vector2 = chunk[0]
		var turn: float = chunk[1]
		var pts := PackedVector2Array()
		for p: Vector2 in [Vector2(-0.42, -0.28), Vector2(0.16, -0.42), Vector2(0.48, -0.06), Vector2(0.34, 0.36), Vector2(-0.22, 0.42), Vector2(-0.5, 0.08)]:
			pts.append(at + p.rotated(turn))
		_solid(item, pts, tint.darkened(0.15).lerp(Color(0.1, 0.1, 0.11), 0.35))
		item.draw_circle(at + Vector2(0.04, -0.1).rotated(turn), 0.1, Color(1, 0.55, 0.2, 0.75))


static func _rope(item: CanvasItem, tint: Color) -> void:
	for r: float in [0.62, 0.36]:
		var coil := _oval(Vector2(0, 0.1), Vector2(r, r * 0.8))
		coil.append(coil[0])
		_line(item, coil, tint, 0.13)
	_line(item, [Vector2(0.46, 0.42), Vector2(0.76, 0.72), Vector2(0.6, 0.9)], tint.darkened(0.15), 0.12)


static func _leather(item: CanvasItem, tint: Color) -> void:
	_solid(item, [Vector2(-0.8, -0.54), Vector2(0.46, -0.7), Vector2(0.76, -0.44), Vector2(0.6, 0.62), Vector2(-0.66, 0.72), Vector2(-0.86, 0.42)], tint)
	_solid(item, _oval(Vector2(0.62, -0.34), Vector2(0.22, 0.4), 0.15), tint.lightened(0.22))
	item.draw_arc(Vector2(0.6, -0.34), 0.16, 0.2, 5.0, 10, tint.darkened(0.42), 0.06, true)
	for i in 4:
		item.draw_circle(Vector2(-0.6 + i * 0.28, 0.54 - i * 0.04), 0.045, NorseStyle.BONE.darkened(0.15))


static func _iron_ore(item: CanvasItem, tint: Color) -> void:
	_solid(item, [Vector2(-0.82, 0.46), Vector2(-0.64, -0.22), Vector2(-0.16, -0.7), Vector2(0.46, -0.56), Vector2(0.86, 0.08),
		Vector2(0.64, 0.64), Vector2(-0.3, 0.74)], tint)
	for at: Vector2 in [Vector2(-0.3, 0.18), Vector2(0.26, -0.24), Vector2(0.44, 0.28), Vector2(-0.06, -0.42)]:
		item.draw_circle(at, 0.09, Color(0.85, 0.36, 0.18))
	item.draw_polyline([Vector2(-0.16, -0.6), Vector2(0.16, -0.06), Vector2(0.3, 0.62)], tint.darkened(0.4), 0.06, true)


static func _ingot(item: CanvasItem, tint: Color) -> void:
	_solid(item, [Vector2(-0.72, -0.36), Vector2(0.46, -0.36), Vector2(0.76, -0.12), Vector2(-0.42, -0.12)], tint.lightened(0.35))
	_solid(item, [Vector2(-0.72, -0.36), Vector2(-0.42, -0.12), Vector2(-0.42, 0.48), Vector2(-0.72, 0.26)], tint.darkened(0.18))
	_solid(item, [Vector2(-0.42, -0.12), Vector2(0.76, -0.12), Vector2(0.76, 0.48), Vector2(-0.42, 0.48)], tint)
	_line(item, [Vector2(-0.06, 0.08), Vector2(0.5, 0.08)], tint.lightened(0.4), 0.06)


static func _ember_shard(item: CanvasItem, tint: Color) -> void:
	_solid(item, [Vector2(0.1, -0.94), Vector2(0.62, -0.26), Vector2(0.4, 0.62), Vector2(-0.06, 0.9), Vector2(-0.44, 0.22), Vector2(-0.24, -0.46)], tint)
	item.draw_colored_polygon([Vector2(0.08, -0.8), Vector2(0.48, -0.26), Vector2(0.06, 0.34), Vector2(-0.18, -0.3)], tint.lightened(0.5))
	_line(item, [Vector2(0.1, -0.5), Vector2(0.08, 0.52)], Color(1, 0.9, 0.65, 0.75), 0.06)


static func _fish(item: CanvasItem, tint: Color, cooked: bool) -> void:
	_solid(item, [Vector2(-0.86, 0.06), Vector2(-0.34, -0.34), Vector2(0.22, -0.42), Vector2(0.74, -0.1), Vector2(0.84, 0.14),
		Vector2(0.66, 0.34), Vector2(0.16, 0.42), Vector2(-0.34, 0.34)], tint)
	_solid(item, [Vector2(-0.72, 0.05), Vector2(-0.96, -0.42), Vector2(-0.96, 0.5)], tint.darkened(0.2))
	_solid(item, [Vector2(-0.04, -0.4), Vector2(0.24, -0.74), Vector2(0.4, -0.34)], tint.darkened(0.12))
	item.draw_circle(Vector2(0.56, -0.04), 0.09, INK)
	if cooked:
		_line(item, [Vector2(-0.46, 0.56), Vector2(0.62, 0.34)], Color(0.48, 0.3, 0.14), 0.09)
		for x: float in [-0.2, 0.12, 0.44]:
			_line(item, [Vector2(x, -0.24), Vector2(x + 0.04, 0.3)], tint.darkened(0.42), 0.06)
	else:
		item.draw_arc(Vector2(0.28, 0.06), 0.22, -0.4, 0.7, 8, tint.lightened(0.55), 0.06, true)


static func _gland(item: CanvasItem, tint: Color) -> void:
	_solid(item, _oval(Vector2(0, 0.16), Vector2(0.66, 0.72)), tint)
	_solid(item, _oval(Vector2(-0.34, -0.34), Vector2(0.32, 0.34)), tint.darkened(0.15))
	_solid(item, _oval(Vector2(0.38, -0.18), Vector2(0.28, 0.3)), tint.darkened(0.1))
	item.draw_circle(Vector2(-0.16, 0.02), 0.13, tint.lightened(0.55))
	item.draw_arc(Vector2(0.04, 0.3), 0.32, 0.2, 2.6, 10, tint.darkened(0.35), 0.06, true)
	for at: Vector2 in [Vector2(0.56, 0.62), Vector2(-0.56, 0.48)]:
		item.draw_circle(at, 0.09, tint.darkened(0.25))


static func _vial(item: CanvasItem, tint: Color) -> void:
	_solid(item, [Vector2(-0.28, -0.72), Vector2(0.28, -0.72), Vector2(0.4, -0.18), Vector2(0.38, 0.58), Vector2(0, 0.84),
		Vector2(-0.38, 0.58), Vector2(-0.4, -0.18)], Color(0.72, 0.78, 0.76, 0.92))
	_solid(item, [Vector2(-0.34, 0.06), Vector2(0.34, 0.06), Vector2(0.3, 0.54), Vector2(0, 0.74), Vector2(-0.3, 0.54)], tint)
	_solid(item, [Vector2(-0.3, -0.9), Vector2(0.3, -0.9), Vector2(0.24, -0.68), Vector2(-0.24, -0.68)], Color(0.55, 0.38, 0.2))
	item.draw_circle(Vector2(-0.12, 0.28), 0.09, tint.lightened(0.55))


static func _dust(item: CanvasItem, tint: Color) -> void:
	for star: Array in [[Vector2(0, -0.16), 0.52, 0.0], [Vector2(-0.52, 0.36), 0.26, 0.3], [Vector2(0.46, 0.44), 0.3, 0.15], [Vector2(0.36, -0.6), 0.2, 0.2]]:
		var at: Vector2 = star[0]
		var r: float = star[1]
		var turn: float = star[2]
		var pts := PackedVector2Array()
		for i in 8:
			var ray := Vector2.from_angle(turn + TAU * i / 8.0) * (r if i % 2 == 0 else r * 0.28)
			pts.append(at + ray)
		_solid(item, pts, tint)
	for dot: Vector2 in [Vector2(-0.28, -0.42), Vector2(0.72, 0.08), Vector2(-0.74, -0.1)]:
		item.draw_circle(dot, 0.07, tint.lightened(0.5))


# --- Món ăn ---

static func _berries(item: CanvasItem, tint: Color) -> void:
	for berry: Array in [[Vector2(-0.34, 0.18), 0.36], [Vector2(0.28, 0.24), 0.34], [Vector2(0, -0.24), 0.38], [Vector2(0.44, -0.28), 0.24]]:
		var at: Vector2 = berry[0]
		var r: float = berry[1]
		_solid(item, _oval(at, Vector2(r, r)), tint.darkened(0.1))
		item.draw_circle(at + Vector2(-0.12, -0.13), r * 0.28, tint.lightened(0.55))
	_line(item, [Vector2(0, -0.48), Vector2(0.14, -0.86)], Color(0.35, 0.28, 0.16), 0.08)
	_solid(item, [Vector2(0.12, -0.76), Vector2(0.62, -0.74), Vector2(0.34, -0.46)], Color(0.34, 0.62, 0.22))


static func _pie(item: CanvasItem, tint: Color) -> void:
	_solid(item, _oval(Vector2(0, 0.14), Vector2(0.82, 0.62)), Color(0.72, 0.48, 0.24))
	_solid(item, _oval(Vector2(0, 0.12), Vector2(0.66, 0.46)), tint)
	for i in 3:
		var x := -0.36 + i * 0.36
		_line(item, [Vector2(x - 0.26, -0.24), Vector2(x + 0.22, 0.42)], Color(0.82, 0.62, 0.34), 0.08)
		_line(item, [Vector2(x + 0.24, -0.22), Vector2(x - 0.18, 0.4)], Color(0.82, 0.62, 0.34), 0.08)
	item.draw_arc(Vector2(0, 0.12), 0.66, 0.0, TAU, 20, Color(0.86, 0.64, 0.36), 0.09, true)


static func _grilled_meat(item: CanvasItem, tint: Color) -> void:
	_meat(item, tint.darkened(0.12))
	for x: float in [-0.16, 0.14, 0.42]:
		_line(item, [Vector2(x, -0.42), Vector2(x + 0.16, 0.36)], tint.darkened(0.52), 0.07)
	_line(item, [Vector2(-0.68, -0.64), Vector2(0.78, -0.2)], Color(0.5, 0.33, 0.17), 0.08)


static func _stew(item: CanvasItem, tint: Color) -> void:
	_solid(item, [Vector2(-0.78, 0.08), Vector2(0.78, 0.08), Vector2(0.6, 0.72), Vector2(0, 0.86), Vector2(-0.6, 0.72)], Color(0.4, 0.3, 0.21))
	_solid(item, _oval(Vector2(0, 0.12), Vector2(0.7, 0.22)), tint)
	for at: Vector2 in [Vector2(-0.28, 0.04), Vector2(0.1, 0.16), Vector2(0.36, -0.02)]:
		item.draw_circle(at, 0.12, Color(0.72, 0.44, 0.28))
	for x: float in [-0.28, 0.06, 0.34]:
		_line(item, [Vector2(x, -0.2), Vector2(x - 0.1, -0.5), Vector2(x + 0.08, -0.78)], NorseStyle.BONE.darkened(0.25), 0.06)


static func _potion(item: CanvasItem, tint: Color, kind: StringName) -> void:
	_solid(item, [Vector2(-0.28, -0.72), Vector2(0.28, -0.72), Vector2(0.42, -0.18), Vector2(0.38, 0.58), Vector2(0, 0.86),
		Vector2(-0.38, 0.58), Vector2(-0.42, -0.18)], Color(0.72, 0.78, 0.78, 0.92))
	_solid(item, [Vector2(-0.36, 0.08), Vector2(0.36, 0.08), Vector2(0.32, 0.54), Vector2(0, 0.76), Vector2(-0.32, 0.54)], tint)
	_solid(item, [Vector2(-0.3, -0.92), Vector2(0.3, -0.92), Vector2(0.24, -0.68), Vector2(-0.24, -0.68)], Color(0.55, 0.38, 0.2))
	match kind:
		&"healing":
			_line(item, [Vector2(0, 0.16), Vector2(0, 0.56)], NorseStyle.BONE, 0.1)
			_line(item, [Vector2(-0.2, 0.36), Vector2(0.2, 0.36)], NorseStyle.BONE, 0.1)
		&"antidote":
			_solid(item, [Vector2(0, 0.14), Vector2(0.2, 0.4), Vector2(0, 0.6), Vector2(-0.2, 0.4)], Color(0.66, 0.9, 0.46))
		&"frost":
			for i in 3:
				var ray := Vector2.from_angle(i * PI / 3.0)
				_line(item, [Vector2(0, 0.36) - ray * 0.22, Vector2(0, 0.36) + ray * 0.22], NorseStyle.BONE, 0.07)
		&"night":
			item.draw_circle(Vector2(0.02, 0.36), 0.22, NorseStyle.BONE)
			item.draw_circle(Vector2(0.13, 0.28), 0.2, tint.darkened(0.1))
		_:
			item.draw_circle(Vector2(-0.1, 0.3), 0.1, tint.lightened(0.5))
