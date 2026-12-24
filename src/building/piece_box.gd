class_name PieceBox
extends RefCounted
## Hộp xoay tự do: thử hai mảnh có chạm hay lấn nhau không. Không dùng vật lý để kết quả luôn tất định.

const EDGE := 0.15 ## chồng mép tối đa vẫn coi là ghép khít
const EDGE_SHARE := 0.6 ## với mảnh mỏng: phần bề dày được phép chồng

var center: Vector3
var axes: Basis ## trực chuẩn
var half: Vector3
var bounds: AABB


func _init(p_center: Vector3, p_axes: Basis, size: Vector3) -> void:
	center = p_center
	axes = p_axes.orthonormalized()
	half = size * 0.5
	var reach := axes.x.abs() * half.x + axes.y.abs() * half.y + axes.z.abs() * half.z
	bounds = AABB(center - reach, reach * 2.0)


static func of(def: PieceDef, at: Transform3D) -> PieceBox:
	return PieceBox.new(at * def.contact_at, at.basis * Basis(Vector3.RIGHT, deg_to_rad(def.contact_pitch)), def.contact_size)


## Hai hộp cách nhau không quá gap (m).
func touches(other: PieceBox, gap: float) -> bool:
	return bounds.grow(gap).intersects(other.bounds) and _meets(other, half + Vector3.ONE * gap, other.half)


## Lấn vào nhau nhiều hơn mức hai mảnh ghép cạnh vẫn chồng mép.
func digs_into(other: PieceBox) -> bool:
	return bounds.intersects(other.bounds) and _meets(other, half - _slack(half), other.half - _slack(other.half))


static func _slack(h: Vector3) -> Vector3:
	return (h * EDGE_SHARE).min(Vector3.ONE * EDGE)


## Định lý trục tách.
func _meets(other: PieceBox, mine: Vector3, theirs: Vector3) -> bool:
	var to := other.center - center
	var a: Array[Vector3] = [axes.x * mine.x, axes.y * mine.y, axes.z * mine.z]
	var b: Array[Vector3] = [other.axes.x * theirs.x, other.axes.y * theirs.y, other.axes.z * theirs.z]
	for i in 3:
		if _apart(axes[i], to, a, b) or _apart(other.axes[i], to, a, b):
			return false
	for i in 3:
		for k in 3:
			var axis := axes[i].cross(other.axes[k])
			if axis.length_squared() > 1e-4 and _apart(axis, to, a, b):
				return false
	return true


static func _apart(axis: Vector3, to: Vector3, a: Array[Vector3], b: Array[Vector3]) -> bool:
	return absf(to.dot(axis)) > absf(a[0].dot(axis)) + absf(a[1].dot(axis)) + absf(a[2].dot(axis)) \
			+ absf(b[0].dot(axis)) + absf(b[1].dot(axis)) + absf(b[2].dot(axis))
