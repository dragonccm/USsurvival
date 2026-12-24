shader_type spatial;
// Hạt bắn theo công thức đóng: CPU chỉ ghi lúc sinh, mọi chuyển động tính ở đây.
// MODEL_MATRIX: [0] vận tốc, [1] (trọng lực, cản, cỡ đầu), [2] (cỡ cuối, lúc sinh, tuổi thọ), [3] vị trí.
// COLOR: rgb màu, a độ phát sáng. CUSTOM: (ô đầu + 64 * (số dáng - 1), màu lúc tàn hoặc -1, kéo dài theo vận tốc, theo gió).
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;
#include "vfx_common.gdshaderinc"

uniform sampler2D atlas : filter_nearest; // R nóng/sáng, G thứ tự tan, A hình dạng
uniform bool looping = false; // khói bếp: hạt tự sinh lại, không cần CPU

varying flat vec4 tint;
varying flat float opacity;
varying flat float firelit; // khói vừa rời bếp được lửa hắt sáng từ dưới
varying flat float gone;

void vertex() {
	vec3 vel = MODEL_MATRIX[0].xyz;
	float gravity = MODEL_MATRIX[1].x;
	float drag = max(MODEL_MATRIX[1].y, 0.001);
	float born = MODEL_MATRIX[2].y;
	float life = max(MODEL_MATRIX[2].z, 0.001);
	float age = clock - born;
	float cycle = 0.0;
	if (looping) {
		cycle = floor(age / life);
		age = mod(age, life);
	}
	float k = age / life;
	float seed = hash1(born * 3.1 + float(INSTANCE_ID) * 0.37 + cycle * 1.7);
	bool alive = k >= 0.0 && k < 1.0;

	float slow = (1.0 - exp(-drag * age)) / drag;
	vec3 at = MODEL_MATRIX[3].xyz + vel * slow + vec3(0.0, 0.5 * gravity * age * age, 0.0);
	vec3 now = vel * exp(-drag * age) + vec3(0.0, gravity * age, 0.0);
	float blow = INSTANCE_CUSTOM.w * wind_strength;
	vec2 push = wind_dir * blow * (age * 0.35 + age * age * 0.5);
	at.xz += push;
	at.xz += vec2(sin(age * 2.1 + seed * 6.28), cos(age * 1.7 + seed * 9.0)) * 0.10 * INSTANCE_CUSTOM.w * age;

	float packed = floor(INSTANCE_CUSTOM.x + 0.5);
	float shapes = floor(packed / 64.0) + 1.0;
	float tile = mod(packed, 64.0);
	float size = mix(MODEL_MATRIX[1].z, MODEL_MATRIX[2].x, tile > 15.5 && tile < 17.5 ? 1.0 - (1.0 - k) * (1.0 - k) : k); // quầng và vòng nở nhanh rồi chậm
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 to_eye = normalize(eye - at);
	vec3 up;
	vec3 side;
	if (INSTANCE_CUSTOM.z > 0.0) {
		vec3 along = normalize(now + vec3(0.0, 1e-4, 0.0));
		side = normalize(cross(along, to_eye)) * size;
		up = along * (size + length(now) * INSTANCE_CUSTOM.z);
	} else {
		float turn = (seed - 0.5) * 5.0 + (seed - 0.5) * 3.0 * age;
		// Lửa, chữ rune và dải sương phải đứng thẳng, chỉ khói và mảnh vỡ mới xoay.
		turn *= step(3.5, tile) * (1.0 - step(23.5, tile) * step(tile, 35.5));
		vec3 r = INV_VIEW_MATRIX[0].xyz;
		vec3 u = INV_VIEW_MATRIX[1].xyz;
		side = (r * cos(turn) + u * sin(turn)) * size;
		up = (u * cos(turn) - r * sin(turn)) * size;
	}
	vec3 world = at + side * VERTEX.x + up * VERTEX.y;
	POSITION = alive ? PROJECTION_MATRIX * (VIEW_MATRIX * vec4(world, 1.0)) : vec4(2.0, 2.0, 2.0, 1.0);

	float cell = tile + floor(seed * 0.999 * shapes);
	UV = (vec2(mod(cell, 8.0), floor(cell / 8.0)) + clamp(UV, 0.01, 0.99)) / 8.0;
	tint = COLOR;
	if (INSTANCE_CUSTOM.y > -0.5) {
		float c = floor(INSTANCE_CUSTOM.y + 0.5);
		vec3 last = vec3(floor(c / 128.0) / 15.0, floor(mod(c, 128.0) / 8.0) / 15.0, mod(c, 8.0) / 7.0);
		tint.rgb = mix(tint.rgb, last, floor(k * 6.0) / 5.0);
	}
	// Hạt càng to càng phải tan sớm khi sát mắt, và hạt to chắn giữa mắt với nhân vật thì nhường chỗ cho nhân vật.
	float dist = distance(eye, at);
	float near = smoothstep(0.25 + size * 0.4, 1.1 + size, dist);
	vec3 sight = hero_at - eye;
	float along_sight = dot(at - eye, sight) / max(dot(sight, sight), 0.01);
	if (along_sight > 0.0 && along_sight < 1.02) {
		float veil = smoothstep(size * 0.25, size * 0.5 + 0.60, distance(at, eye + sight * along_sight));
		near *= mix(1.0, max(veil, 0.06), smoothstep(0.10, 0.45, size));
	}
	float fade = 1.0 - k * k;
	firelit = 0.0;
	if (looping) {
		firelit = pow(max(1.0 - k * 1.5, 0.0), 1.5);
		fade *= smoothstep(0.0, 0.12, k);
	}
	gone = k * k * 0.92;
	opacity = ceil(fade * near * 8.0 - 0.2) / 8.0; // mờ theo nấc cho hợp nét pixel
	if (opacity <= 0.0) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	}
}

void fragment() {
	vec4 s = texture(atlas, UV);
	if (s.a < 0.1 || s.g < gone) {
		discard;
	}
	float glow = tint.a;
	// Mép sắp tan ngả màu đậm: lửa có viền than, sương có viền xanh thẫm.
	float heat = s.r * mix(0.55, 1.0, smoothstep(0.0, 0.22, s.g - gone));
	// Phần nguội của hạt phát sáng ngả màu đậm hơn, nếu không tonemap sẽ làm mọi thứ thành be nhạt.
	vec3 deep = tint.rgb * tint.rgb;
	vec3 lit = mix(deep * 0.55, mix(deep, tint.rgb, 0.45) * 1.15, heat) + tint.rgb * step(0.93, heat) * 0.40;
	vec3 dull = mix(deep, tint.rgb, 0.35 + 0.65 * s.r) * (0.30 + 0.9 * s.r) * (ambient_tint() + vec3(0.95, 0.40, 0.14) * firelit);
	float cover = s.a * opacity;
	ALBEDO = mix(dull, lit * max(glow, 1.0), min(glow, 1.0));
	PREMUL_ALPHA_FACTOR = cover;
	ALPHA = cover * mix(0.95, day_cover(0.35), min(glow, 1.0));
}
