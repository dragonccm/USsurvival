shader_type spatial;
// Vòng nghi lễ trên mặt đất: nét rune hiện dần theo góc rồi mòn đi.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;
#include "vfx_common.gdshaderinc"

uniform sampler2D circle : filter_nearest;
instance uniform vec4 tint = vec4(1.0);
instance uniform float reveal = 1.0;
instance uniform float fade = 0.0;

void fragment() {
	vec4 s = texture(circle, UV);
	vec2 p = UV - 0.5;
	float turn = atan(p.x, -p.y) / TAU + 0.5;
	float ink = s.r * step(fract(turn * 3.0), reveal * 1.02) * step(fade, s.g * 0.9 + 0.05);
	// Quầng nhạt quanh nét, theo nấc: đọc được giữa cỏ mà không thành đốm sáng mờ.
	float r = length(p) * 2.0;
	float wash = step(r, 0.98) * 0.07 * step(0.42, s.g) * reveal * (1.0 - fade);
	float cover = max(ink, wash) * tint.a;
	if (cover <= 0.004) {
		discard;
	}
	float head = 1.0 - smoothstep(0.0, 0.12, abs(fract(turn * 3.0) - reveal));
	ALBEDO = tint.rgb * tint.rgb * (1.5 + head * 2.0 * (1.0 - step(0.999, reveal)));
	PREMUL_ALPHA_FACTOR = cover;
	ALPHA = ink * day_cover(0.35) * tint.a;
}
