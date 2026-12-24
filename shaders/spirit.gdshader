shader_type spatial;
// Linh ảnh völva: áo choàng trong mờ, viền sáng, chân tan thành sương, thân gợn như khói đứng gió.
render_mode unshaded, blend_mix, depth_draw_always, shadows_disabled, cull_back;

global uniform float night_amount;
uniform sampler2D noise_tex : filter_nearest_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.05, 0.22, 0.34);
uniform vec3 glow : source_color = vec3(0.36, 0.95, 0.88);
uniform float part = 0.0; // 0 áo, 1 bóng trong mũ trùm, 2 mắt và gậy
instance uniform float presence = 0.0;
instance uniform float speaking = 0.0;

varying vec3 at;

void vertex() {
	at = VERTEX;
	float loose = 1.0 - smoothstep(0.1, 1.5, VERTEX.y);
	VERTEX.x += sin(TIME * 1.3 + VERTEX.y * 3.0) * (0.012 + 0.055 * loose);
	VERTEX.z += cos(TIME * 1.1 + VERTEX.y * 2.4) * (0.010 + 0.045 * loose);
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.7);
	float n = texture(noise_tex, vec2(at.x + at.z, at.y) * 0.35 + vec2(0.0, -TIME * 0.05)).r;
	float fold = texture(noise_tex, vec2(atan(at.x, at.z) * 0.9, at.y * 0.08)).g;
	vec3 col = mix(deep, glow, clamp(rim * 1.1 + smoothstep(0.55, 0.75, n) * 0.22, 0.0, 1.0)) * (0.7 + 0.6 * fold);
	float a = 0.52 + 0.48 * rim;
	if (part > 1.5) {
		col = glow * (1.9 + 1.6 * speaking) + 0.25;
		a = 1.0;
	} else if (part > 0.5) {
		col = deep * 0.18;
		a = 0.94;
	}
	col *= mix(0.95, 1.25, night_amount) + 0.45 * speaking * rim;
	a *= smoothstep(0.02, 0.62, at.y + (n - 0.5) * 0.5) * smoothstep(0.0, 1.0, presence * 1.6 - n * 0.6);
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 0.97);
}
