// Đất vừa đào và đất cháy, trộn vào shader địa hình. Số liệu từ nature_map, xem nature_bend.gdshaderinc.
#include "res://shaders/nature_bend.gdshaderinc"

// 0..1: chỗ này là đất đã đào hoặc đắp, mép rã theo texel.
float nature_dug(vec4 marks, float edge) {
	return smoothstep(0.13, 0.20, marks.r + edge * 0.10 * step(0.02, marks.r));
}

// Ba tầng đất theo độ sâu: mùn sẫm, sét vàng cam, sỏi lam. soil là texel lớp đất trống (a = độ cao vân).
vec3 nature_soil(vec4 marks, vec4 soil, vec3 mid, float up, float dither) {
	float deep = max(marks.r - 0.35, 0.0) / 0.65 * 3.0 + (mid.r - 0.5) * 0.45 + dither * 0.10;
	float grain = 0.55 + 0.9 * dot(soil.rgb, vec3(1.0));
	vec3 humus = vec3(0.105, 0.054, 0.030);
	vec3 clay = vec3(0.265, 0.115, 0.042);
	vec3 gravel = vec3(0.115, 0.110, 0.150);
	vec3 col = mix(humus, clay, smoothstep(0.45, 0.80, deep));
	col = mix(col, gravel, smoothstep(1.75, 2.15, deep));
	// Sỏi và rễ lốm đốm.
	col = mix(col, vec3(0.30, 0.27, 0.26), step(0.80, soil.a * 0.75 + mid.g * 0.35) * 0.55);
	return col * grain * mix(0.50, 1.0, smoothstep(0.62, 0.97, up));
}

// Đất cháy: than đen loang theo mảng, tro lam tím. Trả về độ che.
float nature_scorch(vec4 marks, vec3 mid, float edge, inout vec3 col) {
	float burnt = smoothstep(0.22, 0.42, marks.g + edge * 0.22 * step(0.02, marks.g));
	vec3 coal = mix(vec3(0.016, 0.011, 0.016), vec3(0.075, 0.062, 0.082), smoothstep(0.48, 0.66, mid.g + edge * 0.10));
	col = mix(col, coal + col * 0.10, burnt * 0.94);
	return burnt;
}

// Tàn lửa còn đỏ trong kẽ than, nhấp nháy theo từng ô nhỏ.
vec3 nature_embers(vec4 marks, vec2 cell_noise, vec3 mid, float clock) {
	if (marks.b < 0.01) {
		return vec3(0.0);
	}
	float beat = 0.55 + 0.45 * sin(clock * (1.4 + cell_noise.y * 2.6) + cell_noise.x * 40.0);
	float vein = smoothstep(0.46, 0.60, mid.g * 0.6 + mid.r * 0.4 + (cell_noise.x - 0.5) * 0.42);
	return mix(vec3(0.95, 0.055, 0.010), vec3(1.6, 0.42, 0.05), vein * beat) * vein * (0.35 + beat) * marks.b * marks.b * 2.2;
}
