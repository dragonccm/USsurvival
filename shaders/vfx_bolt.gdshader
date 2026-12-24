shader_type spatial;
// Tia sét gãy khúc có nhánh, quay mặt về camera, đổi dáng 20 lần mỗi giây.
// MODEL_MATRIX: [0] điểm đầu, [1] điểm cuối, [2] (lúc sinh, tuổi thọ, hạt giống), [3] (bề rộng, biên độ, -).
// UV.x: vị trí dọc nhánh 0..1 ; UV2.x: số nhánh (0 = thân) ; UV2.y: gốc nhánh trên thân.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;
#include "vfx_common.gdshaderinc"

const float KNOTS = 18.0;
const float BRANCH_KNOTS = 5.0;

varying flat vec3 tint;
varying float across;
varying float along_px;
varying flat float life_k;
varying flat float seed_now;

vec3 jag(float knot, float seed, vec3 x, vec3 y) {
	float a = hash1(knot * 1.37 + seed) - 0.5;
	float b = hash1(knot * 2.11 + seed + 5.3) - 0.5;
	return x * a + y * b;
}

vec3 trunk(float knot, vec3 a, vec3 b, float amp, float seed, vec3 x, vec3 y) {
	float t = clamp(knot / KNOTS, 0.0, 1.0);
	float free = sin(t * PI);
	// Gấp khúc lớn trước, răng cưa nhỏ sau: nhìn ra tia sét chứ không phải dây rung.
	float coarse = floor(knot / 4.0);
	vec3 big = mix(jag(coarse * 7.0, seed, x, y), jag((coarse + 1.0) * 7.0, seed, x, y), fract(knot / 4.0));
	return mix(a, b, t) + (big * 1.5 + jag(knot, seed, x, y) * 0.75) * amp * free;
}

void vertex() {
	vec3 a = MODEL_MATRIX[0].xyz;
	vec3 b = MODEL_MATRIX[1].xyz;
	float born = MODEL_MATRIX[2].x;
	float life = max(MODEL_MATRIX[2].y, 0.001);
	float k = (clock - born) / life;
	float seed = MODEL_MATRIX[2].z + floor(max(clock - born, 0.0) * 20.0) * 3.7;
	float width = MODEL_MATRIX[3].x;
	float amp = MODEL_MATRIX[3].y;
	vec3 dir = normalize(b - a + vec3(0.0, 1e-4, 0.0));
	vec3 x = normalize(cross(dir, abs(dir.y) > 0.9 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0)));
	vec3 y = cross(dir, x);

	vec3 at;
	vec3 next;
	float taper = 1.0;
	if (UV2.x < 0.5) {
		float knot = UV.x * KNOTS;
		at = trunk(knot, a, b, amp, seed, x, y);
		next = trunk(knot + 1.0, a, b, amp, seed, x, y) + dir * 0.01;
		taper = mix(1.0, 0.65, UV.x);
	} else {
		float root = UV2.y * KNOTS;
		float knot = UV.x * BRANCH_KNOTS;
		float reach = amp * (1.6 + 2.2 * hash1(UV2.x + seed));
		float turn = hash1(UV2.x * 3.3 + seed) * TAU;
		vec3 out_dir = normalize(dir * 0.9 + x * cos(turn) + y * sin(turn)) * reach;
		vec3 from = trunk(root, a, b, amp, seed, x, y);
		at = from + out_dir * UV.x + jag(knot + UV2.x * 31.0, seed, x, y) * amp * 0.6 * step(0.01, UV.x);
		next = from + out_dir * (UV.x + 0.2) + jag(knot + 1.0 + UV2.x * 31.0, seed, x, y) * amp * 0.6;
		taper = mix(0.55, 0.12, UV.x);
	}
	vec3 side = normalize(cross(next - at, CAMERA_POSITION_WORLD - at));
	// Bề rộng tối thiểu theo khoảng cách để tia ở xa không đứt thành chấm.
	float dist = distance(CAMERA_POSITION_WORLD, at);
	float w = max(width, dist * 0.006) * taper * (1.0 - k * 0.6);
	vec3 world = at + side * VERTEX.x * w;
	bool alive = k >= 0.0 && k < 1.0;
	POSITION = alive ? PROJECTION_MATRIX * (VIEW_MATRIX * vec4(world, 1.0)) : vec4(2.0, 2.0, 2.0, 1.0);
	tint = COLOR.rgb;
	across = VERTEX.x;
	along_px = floor(UV.x * 90.0) + UV2.x * 100.0;
	life_k = k;
	seed_now = seed;
}

void fragment() {
	float u = abs(across);
	float bite = hash2(vec2(floor(along_px), seed_now)) * 0.22;
	float core = step(u, 0.13);
	float mid = step(u + bite, 0.46);
	float edge = step(u + bite * 2.0, 0.95);
	float gone = step(hash2(vec2(along_px, 3.0)), (life_k - 0.45) * 1.8);
	float cover = max(core, max(mid * 0.8, edge * 0.2)) * (1.0 - gone);
	if (cover <= 0.0) {
		discard;
	}
	ALBEDO = mix(tint * tint * 2.6, vec3(1.1, 1.6, 2.4), core);
	PREMUL_ALPHA_FACTOR = cover;
	ALPHA = max(core * 0.9, cover * (day_cover(0.0) - 0.1));
}
