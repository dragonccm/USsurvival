class_name GaitMeter
extends RefCounted
## Đo vận tốc mặt đất "tự nhiên" của một clip đi/chạy: điểm chạm của đế giày trôi ngược hướng đi.
## Đo thẳng từ clip để khi model được làm lại, chân vẫn không trượt mà khỏi chỉnh số tay.

const SAMPLES := 48
const CONTACT_HEIGHT := 0.03
const SOLE_SAMPLES := 96
const SOLE_HEIGHT := 0.012
## Gót, ức bàn chân, mũi giày so với mắt cá trong tư thế dựng. Đế lăn nên chỉ điểm đang chạm mới đứng yên.
const SOLE: Array[Vector3] = [Vector3(0, -0.098, 0.070), Vector3(0, -0.098, -0.120), Vector3(0, -0.084, -0.222)]


## Ba điểm của đế giày theo trục của skeleton ở tư thế hiện tại.
static func sole_points(skeleton: Skeleton3D, foot: int) -> Array[Vector3]:
	var pose := skeleton.get_bone_global_pose(foot)
	var from_rest := pose.basis * skeleton.get_bone_global_rest(foot).basis.inverse()
	var points: Array[Vector3] = []
	for point in SOLE:
		points.append(pose.origin + from_rest * point)
	return points


## Người chơi: đo theo đế giày nên đúng cả khi đi ngang, đi lùi. x = sang phải, y = tới trước (m/s). Trả về fallback khi bộ xương không có bàn chân hoặc clip không bước.
static func ground_velocity(anim: AnimationPlayer, skeleton: Skeleton3D, clip: StringName,
		feet: Array[int], fallback: Vector2) -> Vector2:
	if feet.is_empty():
		return fallback
	var step := anim.get_animation(clip).length / SOLE_SAMPLES
	var sideways: Array[float] = []
	var ahead: Array[float] = []
	anim.play(clip)
	for foot in feet:
		var last: Array[Vector3] = []
		for i in SOLE_SAMPLES + 1:
			anim.seek(i * step, true)
			var points := sole_points(skeleton, foot)
			for k in last.size():
				if maxf(points[k].y, last[k].y) < SOLE_HEIGHT:
					sideways.append((last[k].x - points[k].x) / step)
					ahead.append((points[k].z - last[k].z) / step)
			last = points
	anim.stop()
	skeleton.reset_bone_poses()
	if ahead.is_empty():
		return fallback
	sideways.sort()
	ahead.sort()
	var median := Vector2(sideways[sideways.size() / 2], ahead[ahead.size() / 2])
	return median if median.length() > 0.3 else fallback


## Quái và thú: chỉ cần tốc độ tới trước, đo theo khớp bàn chân. Trả về fallback khi bộ xương không có bàn chân hoặc clip không bước.
static func ground_speed(anim: AnimationPlayer, skeleton: Skeleton3D, clip: StringName,
		feet: Array[int], fallback: float) -> float:
	if feet.is_empty():
		return fallback
	var step := anim.get_animation(clip).length / SAMPLES
	var speeds: Array[float] = []
	anim.play(clip)
	for foot in feet:
		var path: Array[Vector3] = []
		var lowest := INF
		for i in SAMPLES + 1:
			anim.seek(i * step, true)
			var point := skeleton.get_bone_global_pose(foot).origin
			path.append(point)
			lowest = minf(lowest, point.y)
		for i in SAMPLES:
			if maxf(path[i].y, path[i + 1].y) < lowest + CONTACT_HEIGHT:
				speeds.append((path[i + 1].z - path[i].z) / step)
	anim.stop()
	skeleton.reset_bone_poses()
	if speeds.is_empty():
		return fallback
	speeds.sort()
	var median := speeds[speeds.size() / 2]
	return median if median > 0.3 else fallback
