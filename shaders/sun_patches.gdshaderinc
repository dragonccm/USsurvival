// Bóng mây trôi trên đất: mảng nắng vàng xen mảng râm lam. Nhân vào albedo nên không tốn thêm đèn;
// đất, cỏ, cây tính cùng một công thức ở đỉnh nên luôn khớp nhau. Mưa và đêm thì tắt.
const vec3 PATCH_SUN = vec3(1.26, 1.12, 0.80);
const vec3 PATCH_SHADE = vec3(0.54, 0.66, 0.84);

vec3 sun_patch(vec2 at, float time, float wet, float night) {
	vec2 p = at + vec2(1.9, 1.1) * time;
	float a = sin(p.x * 0.047 + 1.9 * sin(p.y * 0.021 + 0.7)) + sin(p.y * 0.041 + 1.6 * sin(p.x * 0.026));
	float b = sin(p.x * 0.113 + p.y * 0.071 + a * 1.3);
	float lit = smoothstep(-0.75, -0.05, a + b * 0.35);
	return mix(vec3(1.0), mix(PATCH_SHADE, PATCH_SUN, lit), (1.0 - night) * smoothstep(0.30, 0.10, wet));
}
