class_name DevCourse
extends Node3D
## Sân tập dựng bằng hộp: bậc thang, ba độ dốc, tường, hồ nước. Dùng chung cho test và chụp ảnh.
## Đóng vai World ở mức tối thiểu Player cần (water_height_at).

const POOL := Rect2(-24.0, -14.0, 12.0, 12.0) ## vùng nước theo x, z
const POOL_DEPTH := 3.0
const WATER_Y := -0.25
const STEP_SIZE := 0.3
const STEPS_AT := Vector3(0.0, 0.0, -10.0) ## chân cầu thang, đi về -Z
const GENTLE_AT := Vector3(8.0, 0.0, -10.0) ## dốc 30 độ
const STEEP_AT := Vector3(14.0, 0.0, -10.0) ## dốc 55 độ, không trèo được
const WALL_AT := Vector3(20.0, 0.0, -10.0)
const LEDGE_AT := Vector3(26.0, 0.0, -10.0) ## gờ 0.6 m, cao hơn mức bước lên

var _stone := _grid_material(Color(0.36, 0.37, 0.39))
var _accent := _grid_material(Color(0.42, 0.34, 0.26))


func _init() -> void:
	_floor_around_pool()
	for i in 6:
		var height := STEP_SIZE * (i + 1)
		_box(STEPS_AT + Vector3(0, height * 0.5, -0.35 - 0.7 * i), Vector3(4, height, 0.7), _accent)
	_box(STEPS_AT + Vector3(0, 0.9, -6.2), Vector3(4, 1.8, 4), _stone)
	_ramp(GENTLE_AT, 30.0, 8.0)
	_ramp(STEEP_AT, 55.0, 6.0)
	_box(WALL_AT + Vector3(0, 2, -0.5), Vector3(4, 4, 1), _stone)
	_box(LEDGE_AT + Vector3(0, 0.3, -1.5), Vector3(4, 0.6, 3), _accent)
	_add_water()


func water_height_at(x: float, z: float) -> float:
	return WATER_Y if POOL.has_point(Vector2(x, z)) else -INF


func _floor_around_pool() -> void:
	const HALF := 60.0
	var p := POOL
	_slab(Rect2(-HALF, -HALF, HALF * 2, p.position.y + HALF))
	_slab(Rect2(-HALF, p.end.y, HALF * 2, HALF - p.end.y))
	_slab(Rect2(-HALF, p.position.y, p.position.x + HALF, p.size.y))
	_slab(Rect2(p.end.x, p.position.y, HALF - p.end.x, p.size.y))
	var center := p.get_center()
	_box(Vector3(center.x, -POOL_DEPTH - 0.5, center.y), Vector3(p.size.x, 1, p.size.y), _accent)
	# Bờ thoải ở phía +Z để lội ra khỏi hồ.
	var run := POOL_DEPTH / tan(deg_to_rad(25.0))
	_ramp(Vector3(center.x, -POOL_DEPTH, p.end.y - run), -25.0, POOL_DEPTH / sin(deg_to_rad(25.0)))


func _slab(area: Rect2) -> void:
	var c := area.get_center()
	_box(Vector3(c.x, -2.0, c.y), Vector3(area.size.x, 4, area.size.y), _stone)


## Mặt dốc bắt đầu ở foot; góc dương dốc lên về -Z, góc âm dốc lên về +Z.
func _ramp(foot: Vector3, degrees: float, length: float) -> void:
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(degrees))
	var side := -signf(degrees)
	var center := foot + tilt * Vector3(0, -0.5, side * length * 0.5)
	_box(center, Vector3(4, 1, length), _accent, tilt)


func _box(at: Vector3, size: Vector3, material: Material, tilt := Basis.IDENTITY) -> void:
	var body := StaticBody3D.new()
	body.transform = Transform3D(tilt, at)
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var view := MeshInstance3D.new()
	view.mesh = mesh
	body.add_child(view)
	add_child(body)


func _add_water() -> void:
	var plane := PlaneMesh.new()
	plane.size = POOL.size
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.08, 0.2, 0.24, 0.72)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.12
	plane.material = material
	var view := MeshInstance3D.new()
	view.mesh = plane
	var c := POOL.get_center()
	view.position = Vector3(c.x, WATER_Y, c.y)
	add_child(view)


## Lưới 1 m theo toạ độ thế giới: nhìn ảnh là đo được bước chân và tốc độ.
static func _grid_material(color: Color) -> StandardMaterial3D:
	var image := Image.create_empty(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var line := x == 0 or y == 0
			var checker := 0.06 if (x / 32 + y / 32) % 2 == 0 else 0.0
			var grain := fposmod(sin(x * 12.9 + y * 78.2) * 43758.5, 1.0) * 0.05
			image.set_pixel(x, y, color.darkened(0.45 if line else checker + grain))
	image.generate_mipmaps()
	var material := StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	material.roughness = 0.9
	return material
