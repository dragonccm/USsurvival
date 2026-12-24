shader_type spatial;
// Vệt lưỡi rìu: dải nối các chỗ lưỡi vừa đi qua. UV.x: 0 ngay lưỡi, 1 đuôi vệt; UV.y: 0 phía cán, 1 mép ngoài.
// UV2.x: mét đầu rìu đã quét, để sợi bám theo quãng đường chứ không trượt theo đuôi.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;
#include "vfx_common.gdshaderinc"

uniform sampler2D field : filter_linear, repeat_enable;
uniform vec3 tint = vec3(0.25, 0.75, 1.0);
uniform float weight = 0.0; // 1 = nhát kết

void fragment() {
	float x = floor(UV2.x * 30.0) / 30.0;
	float y = (floor(UV.y * 22.0) + 0.5) / 22.0;
	float strand = texture(field, vec2(x * 0.14, y * 0.75)).b;
	float lump = texture(field, vec2(x * 0.20 + 0.4, y * 0.35)).r;
	float tail = 1.0 - UV.x;
	float body = pow(y, 1.6) * (0.55 + 0.35 * weight) + (strand - 0.40) * 0.75 + (lump - 0.5) * 0.25;
	float light = body * smoothstep(0.0, 0.75, tail) - UV.x * 0.30;
	float edge = step(0.86 + 0.09 * UV.x, y) * step(UV.x * 0.9, strand + 0.45);
	light = max(light, edge * (0.35 + 0.75 * tail)) * step(y, 0.985);
	if (light < 0.10) {
		discard;
	}
	float cut = floor(clamp(light, 0.0, 0.999) * 6.0) / 5.0;
	vec3 col = mix(tint * tint * 0.8, tint * 1.35, smoothstep(0.1, 0.6, cut));
	col = mix(col, tint * 1.3 + 0.28, edge * tail);
	float cover = (0.30 + 0.70 * cut) * (0.55 + 0.45 * tail);
	ALBEDO = col;
	PREMUL_ALPHA_FACTOR = cover;
	ALPHA = cover * day_cover(0.40);
}
