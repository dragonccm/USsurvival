shader_type spatial;
// Sóng xung kích và vành lửa toé: dải lưới quanh trục Y, xé thành sợi rồi thủng dần. UV.x quanh vòng, UV.y từ chân ra mép.
// flat_out = 0: vành dựng như miệng núi lửa; 1: vòng nằm chạy trên đất, sáng nhất ở đầu sóng.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;
#include "vfx_common.gdshaderinc"

uniform sampler2D field : filter_linear, repeat_enable;
instance uniform vec4 tint = vec4(1.0, 0.4, 0.1, 1.0);
instance uniform float progress = 0.0;
instance uniform float flat_out = 0.0;
instance uniform float seed = 0.0;

varying flat vec2 cells; // ô pixel chừng 8 cm dù vòng to hay nhỏ

void vertex() {
	float reach = length(MODEL_MATRIX[0].xyz);
	cells = vec2(ceil(TAU * reach * 16.0), ceil(mix(length(MODEL_MATRIX[1].xyz), reach * 0.6, flat_out) * 16.0) + 4.0);
	if (flat_out < 0.5) {
		// Miệng vành nhấp nhô thành ngọn.
		float n = textureLod(field, vec2(UV.x * 2.0 + seed, 0.3 + seed), 0.0).b;
		VERTEX.y *= mix(1.0, 0.55 + 0.9 * n, UV.y);
	}
}

void fragment() {
	vec2 g = (floor(UV * cells) + 0.5) / cells;
	float v = g.y;
	float strand = texture(field, vec2(g.x * 5.0 + seed, v * 0.30 - progress * 0.55 + seed)).b;
	float lump = texture(field, vec2(g.x * 2.0 - seed, v * 0.25 - progress * 0.30)).a;
	float body;
	if (flat_out > 0.5) {
		float front = 0.80 + 0.18 * lump; // đầu sóng lồi lõm, không phải vòng compa
		body = smoothstep(0.0, front, v) * step(v, front + 0.04);
		body = pow(body, 1.5) * 0.95 + smoothstep(front - 0.16, front, v) * 0.30;
	} else {
		body = (1.0 - v) * (0.55 + 0.45 * smoothstep(0.0, 0.18, v)) + 0.10;
	}
	float light = body + (strand - 0.45) * 0.85 + (lump - 0.5) * 0.45 - progress * progress * 1.35 - progress * 0.25;
	float cut = floor(clamp(light, 0.0, 0.999) * 6.0) / 5.0;
	if (light < 0.12) {
		discard;
	}
	vec3 deep = tint.rgb * tint.rgb;
	vec3 col = mix(deep * 0.75, tint.rgb * 1.35, smoothstep(0.15, 0.75, cut));
	col = mix(col, tint.rgb * 1.4 + 0.16, smoothstep(0.78, 1.0, cut) * (1.0 - progress));
	// Sát ống kính thì mỏng đi, kẻo thành mảng ô vuông choán màn hình.
	float cover = (0.40 + 0.50 * cut) * tint.a * mix(0.12, 1.0, smoothstep(2.0, 7.0, -VERTEX.z));
	ALBEDO = col;
	PREMUL_ALPHA_FACTOR = cover;
	ALPHA = cover * day_cover(0.50);
}
