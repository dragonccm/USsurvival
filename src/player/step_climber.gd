class_name StepClimber
extends RefCounted
## Dò bậc thấp trước mặt. Tách khỏi Player vì đây là hình học thuần, không dính trạng thái.

const PROBE := 0.16 ## đủ để đáy tròn của capsule đặt được lên mép bậc


## Quãng dời tới chỗ đứng vững trên bậc; Vector3.ZERO nếu không có bậc hoặc không trèo nổi.
## Phải dời cả lên lẫn tới: chỉ nhấc lên thì đáy capsule chưa có gì đỡ và sẽ rơi lại.
static func find(body: CharacterBody3D, motion: Vector3, max_height: float) -> Vector3:
	var flat := Vector3(motion.x, 0.0, motion.z)
	if flat.length_squared() < 1e-6:
		return Vector3.ZERO
	var from := body.global_transform
	var hit := KinematicCollision3D.new()
	if not body.test_move(from, flat, hit) or hit.get_angle() <= body.floor_max_angle:
		return Vector3.ZERO

	# Nhấc lên, đi tới, rồi hạ xuống xem có chỗ đứng không.
	var lift := Vector3.UP * max_height
	if body.test_move(from, lift, hit):
		lift = hit.get_travel()
	from.origin += lift
	var forward := flat.normalized() * maxf(flat.length(), PROBE)
	if body.test_move(from, forward):
		return Vector3.ZERO
	from.origin += forward
	if not body.test_move(from, -lift, hit) or hit.get_angle() > body.floor_max_angle:
		return Vector3.ZERO
	return forward + lift + hit.get_travel()
