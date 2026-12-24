shader_type spatial;
// Vòng chữ rune bay quanh trụ: lúc niệm phép và quanh Khiên Cổ Ngữ.
// UV: góc trong ô chữ; UV2.x: số thứ tự ô (0..1 quanh vòng); CUSTOM0.x: chữ.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;
#include "vfx_common.gdshaderinc"

uniform sampler2D runes : filter_nearest;
instance uniform vec4 tint = vec4(1.0);
instance uniform vec4 band = vec4(0.8, 0.9, 0.22, 0.6); // bán kính, cao độ, cỡ chữ, vòng/giây
instance uniform float reveal = 1.0;
instance uniform float burst = 0.0;

varying float shown;

void vertex() {
	float a = UV2.x * TAU + clock * band.w * TAU;
	vec3 out_dir = vec3(sin(a), 0.0, cos(a));
	vec3 side = vec3(cos(a), 0.0, -sin(a));
	float bob = sin(clock * 2.3 + UV2.x * 19.0) * 0.07;
	vec3 at = out_dir * (band.x + burst * 1.4) + vec3(0.0, band.y + bob + burst * 0.4, 0.0);
	VERTEX = at + (side * VERTEX.x + vec3(0.0, VERTEX.y * 2.0, 0.0)) * band.z;
	shown = step(hash1(UV2.x * 57.0), reveal) * (1.0 - burst);
	float glyph = mod(CUSTOM0.x, 24.0);
	UV = (vec2(mod(glyph, 8.0), floor(glyph / 8.0)) + UV) * vec2(16.0, 32.0) / 128.0;
}

void fragment() {
	vec4 s = texture(runes, UV);
	float cover = step(0.5, s.a) * shown * tint.a;
	if (cover <= 0.01) {
		discard;
	}
	ALBEDO = mix(tint.rgb * tint.rgb, tint.rgb, s.r) * (0.45 + 0.75 * s.r);
	PREMUL_ALPHA_FACTOR = cover;
	ALPHA = cover * day_cover(0.45);
}
