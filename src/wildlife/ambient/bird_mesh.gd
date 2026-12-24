class_name BirdMesh
## Lưới chim và bướm vài chục tam giác. UV.x = độ xa dọc cánh (0 ở thân, 1 ở đầu cánh) cho shader vỗ; màu nằm ở đỉnh.


## span: nửa sải cánh; length: nửa thân. Mỏ hướng -Z.
static func bird(length: float, span: float, body: Color, wing: Color, tip: Color, beak: Color) -> ArrayMesh:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := length * 0.30
	# Thân: hai chóp bốn cạnh úp vào nhau, đầu nhỏ phía trước.
	var ring: Array[Vector3] = [Vector3(w, 0, 0), Vector3(0, w, 0), Vector3(-w, 0, 0), Vector3(0, -w * 1.1, 0)]
	var head := Vector3(0, w * 0.35, -length * 0.78)
	var tail := Vector3(0, w * 0.1, length * 0.8)
	for i in 4:
		var a := ring[i]
		var b := ring[(i + 1) % 4]
		var shade := body if i < 2 else body.lightened(0.12)
		_tri(t, [a, b, head], [shade, shade, shade], [0, 0, 0])
		_tri(t, [b, a, tail], [shade, shade, shade], [0, 0, 0])
	_tri(t, [head + Vector3(w * 0.35, w * 0.1, 0), head + Vector3(-w * 0.35, w * 0.1, 0), head + Vector3(0, -w * 0.1, -length * 0.34)], [beak, beak, beak], [0, 0, 0])
	_tri(t, [tail + Vector3(0, 0, -length * 0.25), tail + Vector3(w * 0.95, 0, length * 0.45), tail + Vector3(-w * 0.95, 0, length * 0.45)], [wing, tip, tip], [0, 0, 0])
	for side: float in [1.0, -1.0]:
		var root_a := Vector3(side * w * 0.6, w * 0.4, -length * 0.42)
		var root_b := Vector3(side * w * 0.6, w * 0.4, length * 0.42)
		var mid_a := Vector3(side * span * 0.5, w * 0.4, -length * 0.55)
		var mid_b := Vector3(side * span * 0.5, w * 0.4, length * 0.34)
		var end_a := Vector3(side * span, w * 0.4, -length * 0.10)
		var end_b := Vector3(side * span * 0.86, w * 0.4, length * 0.42)
		_tri(t, [root_a, mid_a, mid_b], [wing, wing, wing], [0.0, 0.5, 0.5])
		_tri(t, [root_a, mid_b, root_b], [wing, wing, wing], [0.0, 0.5, 0.0])
		_tri(t, [mid_a, end_a, end_b], [wing, tip, tip], [0.5, 1.0, 0.95])
		_tri(t, [mid_a, end_b, mid_b], [wing, tip, wing], [0.5, 0.95, 0.5])
	return t.commit()


## Bướm: bốn cánh phẳng, thân là một vạch sẫm. Màu thật lấy từ màu instance.
static func butterfly(size: float) -> ArrayMesh:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pale := Color.WHITE
	var rim := Color(0.16, 0.13, 0.16)
	for side: float in [1.0, -1.0]:
		_tri(t, [Vector3(0, 0, -0.1) * size, Vector3(side * 0.95, 0, -0.85) * size, Vector3(side * 0.85, 0, 0.05) * size], [pale, rim, pale], [0.0, 1.0, 0.85])
		_tri(t, [Vector3(0, 0, 0.05) * size, Vector3(side * 0.85, 0, 0.05) * size, Vector3(side * 0.45, 0, 0.75) * size], [pale, pale, rim], [0.0, 0.85, 0.5])
	_tri(t, [Vector3(-0.06, 0.02, 0.3) * size, Vector3(0.06, 0.02, 0.3) * size, Vector3(0, 0.02, -0.4) * size], [rim, rim, rim], [0, 0, 0])
	return t.commit()


static func _tri(t: SurfaceTool, points: Array[Vector3], colors: Array[Color], reach: Array[float]) -> void:
	var normal := (points[1] - points[0]).cross(points[2] - points[0]).normalized()
	if normal.y < 0.0 and reach[1] > 0.0: # cánh luôn nhận sáng từ trên
		normal = -normal
	for i in 3:
		t.set_normal(normal)
		t.set_color(colors[i])
		t.set_uv(Vector2(reach[i], 0.0))
		t.add_vertex(points[i])
