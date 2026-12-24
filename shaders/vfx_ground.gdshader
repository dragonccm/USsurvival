shader_type spatial;
// Nền trại: đất nện, tro quanh bếp, mép thủng lỗ theo nhiễu để hoà vào cỏ. UV = vị trí / bán kính.
render_mode cull_back;
global uniform float wetness;
uniform sampler2D noise_tex : filter_nearest_mipmap, repeat_enable;
uniform vec3 earth : source_color = vec3(0.21, 0.155, 0.105);
uniform vec3 straw : source_color = vec3(0.36, 0.28, 0.16);

void fragment() {
	vec2 p = UV * 5.2;
	float n = texture(noise_tex, p * 0.21).r;
	float fine = texture(noise_tex, p * 0.63 + 0.4).g;
	if (length(UV) > 0.70 + (n - 0.5) * 0.75 + (fine - 0.5) * 0.2) {
		discard;
	}
	vec3 col = earth * (0.65 + n * 0.8);
	col = mix(col, straw * (0.7 + fine * 0.5), step(0.66, fine) * 0.55);
	float ash = 1.0 - smoothstep(0.55, 1.5, distance(p, vec2(0.0, -0.9)) + (n - 0.5) * 0.7);
	col = mix(col, vec3(0.075, 0.068, 0.064) * (0.7 + fine * 0.8), ash * 0.85);
	ALBEDO = col * mix(1.0, 0.6, wetness);
	ROUGHNESS = mix(0.96, 0.5, wetness);
	SPECULAR = 0.25;
}
