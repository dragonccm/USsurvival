shader_type spatial;
// Dấu báo đòn trên mặt đất: viền sáng cố định, phần ruột đầy dần tới lúc trúng. Màu ấm để nổi trên nền băng.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha, fog_disabled;

uniform sampler2D noise_tex : filter_nearest_mipmap, repeat_enable;
instance uniform vec4 tint = vec4(1.0, 0.36, 0.16, 1.0);
instance uniform float progress = 0.0;      // 0..1 tới lúc trúng
instance uniform float fade = 0.0;          // 1 = tan hết
instance uniform vec4 shape = vec4(0.0);    // x: 0 tròn, 1 quạt, 2 vệt | y: nửa góc quạt (rad) | z: dài / rộng của vệt

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float edge; // khoảng cách tới mép, 0 ở mép, 1 ở giữa
	float fill;
	float spin;
	if (shape.x < 1.5) {
		float r = length(p);
		edge = 1.0 - r;
		fill = r;
		spin = atan(p.x, -p.y);
		if (shape.x > 0.5) {
			edge = min(edge, (shape.y - abs(spin)) * r);
			edge = min(edge, (r - 0.16) * 0.8);
		}
	} else {
		edge = min((1.0 - abs(p.x)), (1.0 - abs(p.y)) * shape.z);
		fill = (1.0 - p.y) * 0.5;
		spin = p.y * shape.z;
	}
	if (edge < 0.0) {
		discard;
	}
	float rim = step(edge, 0.055) + step(abs(edge - 0.13), 0.012) * 0.7;
	float teeth = step(edge, 0.13) * step(0.055, edge) * step(0.72, fract(spin * 6.0 + TIME * 0.35));
	float n = texture(noise_tex, floor(p * 34.0) / 34.0 * 0.45 + TIME * 0.03).r;
	float body = step(fill, progress) * (0.16 + 0.30 * step(0.55, n)) + smoothstep(0.10, 0.0, abs(fill - progress)) * 0.55;
	float light = max(max(rim, teeth * 0.8), body) * smoothstep(0.0, 0.10, progress) * (1.0 - fade);
	light *= 0.80 + 0.20 * sin(TIME * mix(9.0, 30.0, progress)) + progress * 0.35;
	light *= tint.a;
	if (light < 0.01) {
		discard;
	}
	ALBEDO = mix(tint.rgb * tint.rgb * 1.5, vec3(1.0, 0.80, 0.42) * 1.6, clamp(rim * progress * 0.7, 0.0, 1.0));
	PREMUL_ALPHA_FACTOR = min(light, 1.0) * 0.9;
	ALPHA = clamp(light * 1.1, 0.0, 0.92); // che bớt nền: ban ngày băng sáng nuốt mất màu cộng
}
