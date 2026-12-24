shader_type spatial;
// Vòng sóng băng chạy ra trên mặt đất: hàng gai dựng đứng ở đầu sóng. Lưới là vành đai bán kính 1; phóng theo reach.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha, fog_disabled;

global uniform float night_amount;
uniform sampler2D noise_tex : filter_nearest_mipmap, repeat_enable;
instance uniform vec4 tint = vec4(0.35, 0.85, 1.0, 1.0);
instance uniform float reach = 1.0;
instance uniform float fade = 0.0;
instance uniform float height = 1.0;

varying float up;

void vertex() {
	// UV.x quanh vòng, UV.y: 0 chân trước, 1 đỉnh.
	float n = textureLod(noise_tex, vec2(UV.x * 5.0, reach * 0.03), 0.0).r;
	float spike = abs(fract(UV.x * 48.0) - 0.5) * 2.0;
	float tall = height * (0.55 + 0.9 * n) * mix(0.55, 1.0, spike);
	VERTEX.xz *= reach + UV.y * 0.22;
	VERTEX.y = UV.y * tall * (1.0 - fade * 0.8);
	up = UV.y;
}

void fragment() {
	float n = texture(noise_tex, floor(vec2(UV.x * 26.0, up * 1.2 - TIME * 0.7) * 24.0) / 24.0).r;
	float light = (1.0 - up * 0.75) * step(up * 0.8, n + 0.12) + smoothstep(0.14, 0.0, up) * 0.9;
	light *= (1.0 - fade) * tint.a;
	if (light < 0.02) {
		discard;
	}
	ALBEDO = mix(tint.rgb * tint.rgb * 1.4, tint.rgb * 0.9 + vec3(0.15, 0.28, 0.30), smoothstep(0.7, 1.5, light));
	PREMUL_ALPHA_FACTOR = min(light, 1.0) * 0.9;
	ALPHA = clamp(light * mix(0.75, 0.40, night_amount), 0.0, 0.85);
}
