shader_type spatial;
// Luồng hơi băng: ống dọc trục -Z dài 1 đơn vị (node phóng theo chiều dài), lõi trắng, vỏ xoắn.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha, fog_disabled;

global uniform float night_amount;
uniform sampler2D noise_tex : filter_nearest_mipmap, repeat_enable;
instance uniform float power = 0.0;
instance uniform float span = 16.0;
instance uniform float core = 0.0; // 1 = lõi

void vertex() {
	float t = 1.0 - UV.y;
	float n = textureLod(noise_tex, vec2(UV.x * 2.0 + TIME * 0.7, t * span * 0.06 - TIME * 1.9), 0.0).r;
	float wide = mix(0.30, 1.0, smoothstep(0.0, 0.25, t)) * mix(1.0 + (n - 0.5) * 0.7, 1.0, core);
	VERTEX.xy *= wide * power;
}

void fragment() {
	float t = 1.0 - UV.y;
	float rim = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float n = texture(noise_tex, floor(vec2(UV.x * 2.0 + t * 1.5 + TIME * 0.6, t * span * 0.12 - TIME * 2.6) * 32.0) / 32.0).r;
	float light = mix(step(0.42, n) * 0.65 + 0.18, 1.0, core) * mix(rim, 1.0, core * 0.4) * smoothstep(1.0, 0.9, t);
	light *= smoothstep(0.0, 0.3, power);
	if (light < 0.03) {
		discard;
	}
	ALBEDO = mix(mix(vec3(0.10, 0.50, 1.0), vec3(0.50, 0.95, 1.0), n) * 1.5, vec3(0.75, 1.35, 1.9), core);
	PREMUL_ALPHA_FACTOR = light;
	ALPHA = light * mix(mix(0.60, 0.30, night_amount), 0.85, core);
}
