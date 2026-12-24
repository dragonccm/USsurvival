class_name SpellFx
## Công thức hình ảnh cho từng phép, ghép từ kho Vfx. Không chạm luật chơi.
## Mỗi cú nổ xếp lớp: chớp lõi, hình chính, mảnh bay, dấu trên đất, dư âm.

const FIRE := Color(1.0, 0.42, 0.10)
const ICE := Color(0.45, 0.82, 1.0)
const DEEP_ICE := Color(0.10, 0.42, 0.95)
const VIOLET := Color(0.46, 0.26, 1.0)
const T := ParticleStyle.Tile

static var _spark := ParticleStyle.make(T.STREAK, Color(0.50, 0.78, 1.0), Vector2(0.05, 0.012), Vector2(0.18, 0.50),
		{"last": VIOLET, "stretch": 0.05, "gravity": -15.0, "drag": 2.0, "glow": 1.5})
static var _arc := ParticleStyle.make(T.ARC, Color(0.42, 0.72, 1.0), Vector2(0.55, 0.85), Vector2(0.07, 0.16),
		{"last": VIOLET, "frames": 4, "gravity": 0.0, "drag": 3.0, "glow": 1.6})
static var _arc_star := ParticleStyle.make(T.STAR, Color(0.42, 0.70, 1.0), Vector2(1.5, 0.3), Vector2(0.10, 0.15), {"gravity": 0.0, "glow": 1.6})
static var _arc_glow := ParticleStyle.make(T.GLOW, Color(0.16, 0.36, 1.0), Vector2(1.4, 2.6), Vector2(0.18, 0.26), {"gravity": 0.0, "glow": 1.0})
static var _ozone := ParticleStyle.make(T.SMOKE, Color(0.24, 0.26, 0.85), Vector2(0.22, 0.60), Vector2(0.35, 0.7),
		{"last": Color(0.20, 0.05, 0.45), "frames": 4, "gravity": 0.9, "drag": 3.0, "glow": 0.45, "wind": 1.0})
static var _ion := ParticleStyle.make(T.EMBER, Color(0.45, 0.70, 1.0), Vector2(0.055, 0.01), Vector2(0.25, 0.75),
		{"last": VIOLET, "gravity": 0.5, "drag": 2.5, "glow": 1.5, "wind": 0.6})
static var _tongue := ParticleStyle.make(T.FLAME, Color(1.0, 0.40, 0.06), Vector2(1.10, 1.70), Vector2(0.26, 0.58),
		{"last": Color(0.62, 0.03, 0.04), "frames": 4, "gravity": 3.0, "drag": 4.0, "glow": 1.1})
static var _ground_flame := ParticleStyle.make(T.FLAME, Color(1.0, 0.36, 0.05), Vector2(0.50, 0.20), Vector2(0.32, 0.60),
		{"last": Color(0.60, 0.03, 0.03), "frames": 4, "gravity": 1.6, "drag": 1.5, "glow": 1.1, "wind": 0.4})
static var _fire_glow := ParticleStyle.make(T.GLOW, Color(1.0, 0.34, 0.05), Vector2(2.0, 5.0), Vector2(0.20, 0.26), {"gravity": 0.0, "glow": 1.0})
static var _fire_star := ParticleStyle.make(T.STAR, Color(1.0, 0.62, 0.22), Vector2(2.6, 0.6), Vector2(0.12, 0.14), {"gravity": 0.0, "glow": 1.6})
static var _ember := ParticleStyle.make(T.EMBER, Color(1.0, 0.50, 0.10), Vector2(0.10, 0.015), Vector2(0.7, 2.0),
		{"last": Color(0.8, 0.05, 0.05), "gravity": -4.0, "drag": 1.6, "wind": 0.8, "glow": 1.4})
static var _spark_shower := ParticleStyle.make(T.STREAK, Color(1.0, 0.62, 0.20), Vector2(0.075, 0.015), Vector2(0.3, 0.7),
		{"last": Color(0.9, 0.12, 0.03), "stretch": 0.05, "gravity": -14.0, "drag": 1.5, "glow": 1.5})
static var _soot := ParticleStyle.make(T.SMOKE, Color(0.42, 0.15, 0.13), Vector2(0.55, 1.35), Vector2(0.7, 1.5),
		{"last": Color(0.16, 0.07, 0.20), "frames": 4, "gravity": 1.8, "drag": 2.6, "glow": 0.12, "wind": 1.0})
static var _cinder := ParticleStyle.make(T.DIRT, Color(1.0, 0.30, 0.05), Vector2(0.17, 0.08), Vector2(0.6, 1.2),
		{"last": Color(0.14, 0.06, 0.05), "gravity": -14.0, "drag": 0.6, "glow": 0.9})
static var _clod := ParticleStyle.make(T.DIRT, Color(0.30, 0.19, 0.11), Vector2(0.13, 0.08), Vector2(0.5, 1.0), {"gravity": -14.0, "drag": 0.7, "glow": 0.0})
static var _ice_chip := ParticleStyle.make(T.CHIP, Color(0.42, 0.80, 1.0), Vector2(0.19, 0.08), Vector2(0.45, 0.95),
		{"last": DEEP_ICE, "gravity": -9.0, "drag": 1.2, "glow": 0.7})
static var _snow := ParticleStyle.make(T.FLAKE, Color(0.55, 0.90, 1.0), Vector2(0.12, 0.05), Vector2(0.9, 2.0),
		{"last": VIOLET, "gravity": -0.7, "drag": 2.2, "glow": 1.0, "wind": 1.0})
static var _breath := ParticleStyle.make(T.SMOKE, Color(0.16, 0.56, 0.78), Vector2(0.35, 0.95), Vector2(0.6, 1.2),
		{"last": Color(0.16, 0.16, 0.62), "frames": 4, "gravity": 0.15, "drag": 3.2, "glow": 0.35, "wind": 0.7})
static var _wisp := ParticleStyle.make(T.WISP, Color(0.26, 0.86, 0.95), Vector2(0.75, 1.3), Vector2(0.45, 0.95),
		{"last": VIOLET, "frames": 4, "gravity": 1.8, "drag": 2.0, "glow": 0.9, "wind": 0.3})
static var _spirit_mote := ParticleStyle.make(T.EMBER, Color(0.35, 0.95, 0.95), Vector2(0.07, 0.01), Vector2(0.6, 1.3),
		{"last": VIOLET, "gravity": 0.9, "drag": 1.8, "glow": 1.4, "wind": 0.5})
static var _spirit_trail := ParticleStyle.make(T.WISP, Color(0.12, 0.62, 0.85), Vector2(0.50, 0.25), Vector2(0.4, 0.8),
		{"last": VIOLET, "frames": 4, "gravity": 0.8, "drag": 2.0, "glow": 0.8, "wind": 0.5})
static var _ward_rune := ParticleStyle.make(T.RUNE, Color(0.30, 0.74, 1.0), Vector2(0.34, 0.20), Vector2(0.7, 1.4),
		{"last": VIOLET, "frames": 8, "gravity": 1.2, "drag": 1.2, "glow": 1.3})


static func lightning(vfx: Vfx, from: Vector3, to: Vector3, color: Color, delay: float, into_world: bool) -> void:
	var span := from.distance_to(to)
	var wobble := clampf(span * 0.085, 0.14, 0.95)
	vfx.bolt(from, to, color, 0.20, wobble, delay, 0.32)
	vfx.bolt(from, to, VIOLET, 0.10, wobble * 1.8, delay + 0.03, 0.24)
	# Vài tia con phóng xuống quanh chỗ trúng.
	for i in 4:
		var a := randf() * TAU
		var foot := to + Vector3(cos(a), -0.6, sin(a)) * randf_range(0.8, 1.6)
		vfx.bolt(to, foot, color if i % 2 == 0 else VIOLET, 0.05, 0.24, delay + 0.02 + i * 0.05, 0.18)
	# Không khí dọc đường sét còn rắc hạt ion.
	for i in clampi(int(span * 0.9), 2, 14):
		vfx.burst(_ion, 1, from.lerp(to, randf()), Vector3.ZERO, 0.6, 0.35)
	vfx.burst(_arc_glow, 1, to)
	vfx.burst(_arc_star, 1, to)
	vfx.burst(_spark, 22, to, (from - to).normalized() * 1.5 + Vector3.UP * 2.0, 6.0)
	vfx.burst(_ozone, 3, to, Vector3.UP * 0.5, 0.7, 0.2)
	vfx.lights.flash(to, color, 7.0, 10.0, 0.30 + delay, VfxLights.Priority.BLAST)
	if delay <= 0.0:
		vfx.burst(_arc, 4, from, Vector3.ZERO, 1.0, 0.2)
		vfx.lights.flash(from, color, 4.0, 7.0, 0.22, VfxLights.Priority.CAST)
	# Điện còn bò trên chỗ trúng.
	vfx.linger(0.45, 0.05, func(_left: float) -> void:
		vfx.burst(_arc, 1, to, Vector3.ZERO, 0.4, 0.45))
	if into_world:
		vfx.burst(_clod, 8, to, Vector3.UP * 3.0, 2.2)
		vfx.shock(to, 1.7, color, 0.32)
		vfx.brand(&"storm", to, Vector3.UP, 1.5)
	else:
		vfx.brand(&"storm", to + Vector3.DOWN * 1.1, Vector3.UP, 1.3)


static func muzzle_fire(vfx: Vfx, at: Vector3, direction: Vector3) -> void:
	vfx.burst(_fire_star, 1, at)
	vfx.burst(_tongue, 4, at + direction * 0.3, direction * 4.0, 1.2)
	vfx.burst(_spark_shower, 14, at, direction * 6.0, 3.0)
	vfx.burst(_ember, 8, at, direction * 2.0, 1.6)


static func explosion(vfx: Vfx, space: World3D, at: Vector3, normal: Vector3, radius: float) -> void:
	var out := normal if normal != Vector3.ZERO else Vector3.UP
	vfx.burst(_fire_glow, 1, at)
	vfx.burst(_fire_star, 1, at)
	vfx.blast(at, radius * 0.52, 0.38)
	vfx.burst(_tongue, 20, at, out * 3.4, radius * 1.9, radius * 0.40)
	vfx.burst(_spark_shower, 30, at, out * 5.0, 10.0)
	vfx.burst(_ember, 30, at, out * 3.4, 5.5, 0.3)
	vfx.burst(_cinder, 9, at, out * 5.0, 5.0, 0.2)
	vfx.burst(_soot, 7, at + out * 0.4, out * 2.2, 2.4, radius * 0.35)
	vfx.lights.flash(at + out * 0.5, FIRE, 11.0, radius * 4.5, 0.65, VfxLights.Priority.BLAST)
	# Nổ gần mặt nào thì cháy xém mặt đó; nổ giữa không trung thì tìm đất ngay bên dưới.
	var query := PhysicsRayQueryParameters3D.create(at, at - out * radius * 0.7, Combat.WORLD_MASK)
	var ground := space.direct_space_state.intersect_ray(query)
	if not ground:
		return
	var foot: Vector3 = ground.position
	var up: Vector3 = ground.normal
	vfx.scorch(foot, up, radius * 0.85)
	Events.ground_scorched.emit(foot, radius * 0.85)
	vfx.burst(_clod, 12, foot + up * 0.1, up * 5.0, 3.0, 0.3)
	if up.y < 0.6:
		return
	vfx.shock(foot, radius * 1.25, FIRE, 0.42)
	vfx.crown(foot, radius * 0.72, radius * 0.75, Color(1.0, 0.30, 0.04), 0.46)
	# Đất còn cháy lách tách rồi mới tắt.
	vfx.linger(2.4, 0.07, func(left: float) -> void:
		var spot := Vector2.from_angle(randf() * TAU) * radius * 0.72 * sqrt(randf()) * lerpf(0.45, 1.0, left)
		vfx.burst(_ground_flame, 1, foot + Vector3(spot.x, 0.18, spot.y), Vector3.UP * 0.3, 0.15)
		if randf() < 0.35:
			vfx.burst(_ember, 1, foot + Vector3(spot.x, 0.2, spot.y), Vector3.UP * 2.6, 0.5))


static func steam(vfx: Vfx, at: Vector3) -> void:
	vfx.burst(_breath, 12, at, Vector3.UP * 2.4, 2.0, 0.4)
	vfx.shock(at, 2.6, ICE, 0.5)


static func ward_raised(vfx: Vfx, at: Vector3, color: Color) -> void:
	vfx.lights.flash(at + Vector3.UP, color, 4.5, 8.0, 0.6, VfxLights.Priority.CAST)
	vfx.shock(at, 2.6, color, 0.45)
	vfx.ground_circle(at, 1.7, color, 1.3)
	vfx.crown(at, 1.25, 1.5, DEEP_ICE, 0.45)
	for i in 10:
		var side := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 10.0)
		vfx.burst(_ward_rune, 1, at + side * 1.1 + Vector3.UP * 0.2, Vector3.UP * 1.6, 0.2)


static func ward_broken(vfx: Vfx, at: Vector3, color: Color) -> void:
	var chip := ParticleStyle.make(T.CHIP, color, Vector2(0.20, 0.05), Vector2(0.4, 0.95), {"last": VIOLET, "drag": 1.5, "glow": 1.2})
	vfx.burst(chip, 34, at, Vector3.UP * 1.5, 5.5, 0.7)
	vfx.burst(_ward_rune, 9, at, Vector3.UP * 0.6, 3.2, 0.7)
	vfx.burst(_arc_star, 1, at)
	vfx.shock(at + Vector3.DOWN * 0.9, 3.0, color, 0.4)
	vfx.lights.flash(at, color, 6.0, 9.0, 0.4, VfxLights.Priority.BLAST)


## Sói bước ra: sương cuộn dâng thành cột, băng nứt đất, hoa sương in lại.
static func frost_arrival(vfx: Vfx, at: Vector3, color: Color) -> void:
	vfx.frost(at, 2.4)
	vfx.brand(&"frost", at, Vector3.UP, 2.3)
	vfx.ground_circle(at, 2.0, color, 1.8)
	vfx.shock(at, 3.0, color, 0.5)
	vfx.crown(at, 1.15, 1.9, Color(0.12, 0.66, 0.95), 0.6)
	vfx.burst(_ice_chip, 24, at + Vector3.UP * 0.4, Vector3.UP * 4.2, 3.4, 0.4)
	vfx.burst(_snow, 26, at + Vector3.UP * 0.7, Vector3.UP * 1.0, 2.8, 0.7)
	vfx.burst(_breath, 7, at + Vector3.UP * 0.2, Vector3.ZERO, 3.2, 0.4)
	vfx.lights.flash(at + Vector3.UP * 0.8, color, 7.0, 9.0, 0.9, VfxLights.Priority.BLAST)
	vfx.linger(1.0, 0.035, func(left: float) -> void:
		var turn := left * TAU * 2.6
		for half: float in [0.0, PI]:
			var side := Vector3.RIGHT.rotated(Vector3.UP, turn + half)
			vfx.burst(_spirit_mote, 1, at + side * (0.45 + left) + Vector3.UP * (0.1 + (1.0 - left) * 1.5), side.cross(Vector3.UP) * 1.6 + Vector3.UP * 0.6, 0.2)
		if randf() < 0.45:
			vfx.burst(_wisp, 1, at + Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * 0.8 + Vector3.UP * 0.4, Vector3.UP * 1.2, 0.3))


## Linh hồn đi tới đâu rắc sương tới đó.
static func spirit_trail(vfx: Vfx, spirit: Callable) -> void:
	vfx.linger(1e9, 0.09, func(_left: float) -> void:
		var wolf: Node3D = spirit.call() if spirit.is_valid() else null
		if wolf == null:
			return
		var pace: Variant = wolf.get(&"velocity")
		var running := pace is Vector3 and (pace as Vector3).length() > 1.5
		if running or randf() < 0.25:
			vfx.burst(_spirit_trail, 1, wolf.global_position + Vector3.UP * 0.45, Vector3.UP * 0.2, 0.3, 0.35)
		if running or randf() < 0.4:
			vfx.burst(_spirit_mote, 1, wolf.global_position + Vector3.UP * 0.5, Vector3.UP * 0.3, 0.5, 0.5))


static func frost_fade(vfx: Vfx, at: Vector3) -> void:
	vfx.burst(_snow, 18, at, Vector3.UP * 0.6, 1.8, 0.5)
	vfx.burst(_wisp, 6, at, Vector3.UP * 0.6, 1.2, 0.4)
	vfx.burst(_spirit_mote, 14, at, Vector3.UP * 0.8, 1.4, 0.5)
	vfx.lights.flash(at, ICE, 2.0, 5.0, 0.4, VfxLights.Priority.TRAIL)
