shader_type spatial;
// Cột sáng trên tế đàn, thấy được từ xa; lại gần thì nhạt đi để không che tầm nhìn.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add, fog_disabled;

global uniform float night_amount;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
instance uniform vec4 tint = vec4(0.35, 0.85, 1.0, 1.0);
instance uniform float strength = 1.0;

varying float away;

void vertex() {
	away = distance(CAMERA_POSITION_WORLD.xz, (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz);
	// Xa thì nở ra một chút, kẻo mảnh hơn một điểm ảnh.
	VERTEX.xz *= 1.0 + away * 0.010;
}

void fragment() {
	float rim = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float h = 1.0 - UV.y;
	float n = texture(noise_tex, vec2(UV.x * 2.0 + TIME * 0.02, h * 1.6 - TIME * 0.10)).r;
	float light = rim * rim * rim * (0.35 + 0.65 * n) * pow(max(1.0 - h, 0.0), 1.4) * smoothstep(0.0, 0.02, h);
	light *= mix(0.42, 0.85, night_amount) * mix(0.30, 1.0, smoothstep(8.0, 45.0, away)) * strength;
	ALBEDO = tint.rgb * light;
}
