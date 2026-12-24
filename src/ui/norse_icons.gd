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
