shader_type spatial;
// Vách băng quanh đấu trường: chân đặc, càng cao càng tan vào sương; chỗ người đứng gần thì sáng lên.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

global uniform float night_amount;
global uniform vec3 hero_at;
uniform sampler2D noise_tex : filter_nearest_mipmap, repeat_enable;
uniform float rise = 0.0; // 0 chìm, 1 đủ cao

varying vec3 world;

void vertex() {
	float n = textureLod(noise_tex, vec2(UV.x * 7.0, 0.37), 0.0).r;
	float h = 1.0 - UV.y;
	VERTEX.y = h * 7.5 * rise * (0.55 + 0.75 * n);
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float h = 1.0 - UV.y;
	// Cột băng dựng: vân kéo dài theo chiều đứng, ngọn tan thành sương.
	vec2 g = floor(vec2(UV.x * 128.0 * 20.0, world.y * 20.0)) / 20.0;
	float a = texture(noise_tex, g * vec2(0.090, 0.012)).r;
	float b = texture(noise_tex, g * vec2(0.020, 0.030) + vec2(0.0, -TIME * 0.03)).r;
	float vein = smoothstep(0.030, 0.0, abs(a - 0.5));
	float close = smoothstep(6.0, 1.0, distance(world, hero_at + vec3(0.0, 0.4, 0.0)));
	float thin = pow(clamp(1.0 - h * (0.75 + 0.6 * b), 0.0, 1.0), 1.7);
	float cover = (0.20 + 0.45 * a + 0.20 * b) * thin + vein * thin * 0.45 + close * 0.22 * thin;
	if (cover < 0.02) {
		discard;
	}
	vec3 day = mix(vec3(0.06, 0.32, 0.62), vec3(0.42, 0.82, 1.0), clamp(a * a * 1.3 + vein * 0.6, 0.0, 1.0));
	ALBEDO = day * mix(0.85, 0.42, night_amount) + vec3(0.10, 0.55, 0.85) * (vein * 0.8 + close * 0.5);
	PREMUL_ALPHA_FACTOR = min(cover, 1.0);
	ALPHA = min(cover, 0.85);
}
