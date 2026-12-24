shader_type spatial;
// Cột sáng trên bệ rune. Trộn màu chứ không cộng sáng: cộng vào trời trưa thì mất hút, mà nó phải gọi được từ 200 m.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix, fog_disabled;

global uniform float night_amount;
uniform sampler2D noise_tex : filter_nearest_mipmap, repeat_enable;
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float strength = 1.0;

varying float away;

void vertex() {
	away = distance(CAMERA_POSITION_WORLD.xz, (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz);
	VERTEX.xz *= 1.0 + away * 0.012; // xa thì nở ra, kẻo mảnh hơn một điểm ảnh
}

void fragment() {
	float rim = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float h = 1.0 - UV.y;
	// Dải sáng xoắn quanh cột, trôi dần lên trời.
	float n = texture(noise_tex, vec2(UV.x * 2.0 + h * 1.5 + TIME * 0.03, h * 2.2 - TIME * 0.12)).r;
	float core = smoothstep(0.55, 1.0, rim);
	float body = smoothstep(0.05, 0.9, rim) * (0.45 + 0.55 * smoothstep(0.35, 0.7, n));
	float fade = pow(max(1.0 - h, 0.0), 0.9) * smoothstep(0.0, 0.02, h);
	float near = mix(0.13, 1.0, smoothstep(8.0, 48.0, away)); // đứng cạnh thì nhạt đi, không che lính gác
	ALBEDO = mix(tint.rgb, vec3(1.0), core * 0.45) * mix(1.25, 1.6, night_amount);
	ALPHA = clamp((body * 0.62 + core * 0.30) * fade * near * strength, 0.0, 0.92);
}
