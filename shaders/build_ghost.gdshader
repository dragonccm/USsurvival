shader_type spatial;
// Bóng mờ của mảnh sắp đặt: viền sáng, vân ngang trôi lên. Màu nói đặt được không và vững tới đâu.
render_mode unshaded, blend_mix, depth_draw_always, shadows_disabled;

uniform vec3 tint : source_color = vec3(0.3, 0.9, 0.5);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	float shade = 0.45 + 0.55 * clamp((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y * 0.5 + 0.5, 0.0, 1.0);
	float line = step(0.82, fract(world_pos.y * 5.0 - TIME * 0.8));
	ALBEDO = tint * (shade + rim * 0.9 + line * 0.35);
	ALPHA = clamp(0.40 + rim * 0.45 + line * 0.14, 0.0, 0.92);
}
