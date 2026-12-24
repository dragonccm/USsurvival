shader_type spatial;
// Rèm cực quang treo trên đấu trường: sóng lượn, sọc dọc, xanh ngọc sang tím. Thấy được cả ban ngày.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add, fog_disabled;

global uniform float night_amount;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
instance uniform float strength = 0.0;
instance uniform float seed = 0.0;

void vertex() {
	float x = UV.x * 6.0 + seed;
	VERTEX += vec3(0.0, sin(x * 1.3 + TIME * 0.23) * 2.0, sin(x + TIME * 0.35) * 5.0 + sin(x * 2.3 - TIME * 0.22) * 2.6);
}

void fragment() {
	float h = 1.0 - UV.y;
	float ray = texture(noise_tex, vec2(UV.x * 3.1 + seed + TIME * 0.012, h * 0.06 + TIME * 0.01)).r;
	float ripple = texture(noise_tex, vec2(UV.x * 0.9 - TIME * 0.02 + seed, 0.3)).r;
	float foot = smoothstep(0.0, 0.10 + 0.12 * ripple, h - ripple * 0.18);
	float light = foot * pow(max(1.0 - h, 0.0), 1.6) * smoothstep(0.30, 0.75, ray * 0.7 + ripple * 0.5);
	light *= smoothstep(0.0, 0.14, UV.x) * smoothstep(1.0, 0.86, UV.x);
	vec3 col = mix(vec3(0.10, 1.0, 0.58), vec3(0.18, 0.62, 1.0), smoothstep(0.05, 0.40, h));
	col = mix(col, vec3(0.72, 0.22, 1.0), smoothstep(0.35, 0.85, h));
	ALBEDO = col * light * strength * mix(0.75, 1.0, night_amount) * 1.3;
}
