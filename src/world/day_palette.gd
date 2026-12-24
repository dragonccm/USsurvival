class_name DayPalette
extends RefCounted
## Bảng màu theo độ cao mặt trời (sin góc nâng). Màu ở không gian tuyến tính, shader trời dùng thẳng.

const HEIGHTS: PackedFloat32Array = [-0.30, -0.12, -0.02, 0.10, 0.32, 0.80]
const ZENITH: Array[Color] = [Color(.0070, .0190, .062), Color(.040, .058, .205), Color(.095, .105, .360), Color(.080, .165, .500), Color(.028, .150, .580), Color(.012, .105, .530)]
const HORIZON: Array[Color] = [Color(.016, .056, .092), Color(.420, .165, .200), Color(.780, .260, .230), Color(.860, .470, .240), Color(.400, .560, .690), Color(.240, .480, .720)]
const GLOW: Array[Color] = [Color(0, 0, 0), Color(.620, .140, .130), Color(1.70, .460, .110), Color(1.50, .620, .160), Color(.620, .460, .230), Color(.300, .260, .170)]
const SUN: Array[Color] = [Color(0, 0, 0), Color(0, 0, 0), Color(1.0, .320, .110), Color(1.0, .520, .180), Color(1.0, .760, .420), Color(1.0, .860, .600)]
## Ánh trời toả đều: bóng râm ngả tím/lam, đêm ngả lam ngọc chứ không đen.
const AMBIENT: Array[Color] = [Color(.170, .300, .560), Color(.700, .560, .820), Color(.620, .500, .680), Color(.840, .690, .880), Color(.470, .490, .860), Color(.390, .460, .780)]
## Đèn phụ không bóng từ phía đối diện mặt trời; độ sáng nằm luôn trong màu.
const FILL: Array[Color] = [Color(.200, .340, .430), Color(1.15, .620, .820), Color(1.35, .760, .660), Color(1.30, .880, .620), Color(.200, .210, .460), Color(.150, .180, .400)]

const MOONLIGHT := Color(.420, .640, 1.0)
const AURORA_GREEN := Color(.10, .74, .62)
const AURORA_VIOLET := Color(.52, .28, .95)


static func sample(stops: Array[Color], height: float) -> Color:
	for i in range(1, HEIGHTS.size()):
		if height < HEIGHTS[i]:
			return stops[i - 1].lerp(stops[i], smoothstep(HEIGHTS[i - 1], HEIGHTS[i], height))
	return stops[-1]


## Quỹ đạo kiểu Bắc Âu: mọc đông bắc, qua phía nam, lặn tây bắc, gần bên Yggdrasil.
static func sun_direction(hour: float) -> Vector3:
	var a := (hour - 6.0) / 24.0 * TAU
	return Vector3(cos(a), sin(a) * 0.95, 0.48 * sin(a) - 0.62 * cos(a) * cos(a)).normalized()


## Trăng lên khi mặt trời lặn, đi thấp phía bắc để đứng trong tán cây thế giới lúc nửa đêm.
static func moon_direction(hour: float) -> Vector3:
	var a := (hour - 18.0) / 24.0 * TAU
	return Vector3(cos(a + 0.5), sin(a) * 0.62 + 0.10, -0.62).normalized()
