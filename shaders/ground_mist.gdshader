shader_type fog;
// Sương là đà bám mặt đất, dồn vào chỗ trũng. Lấy độ cao từ bản đồ đáy của OceanWaves.
uniform sampler2D height_map : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float map_extent = 1024.0;
uniform float amount = 0.0;
uniform vec3 tint = vec3(1.0);
uniform vec3 glow = vec3(0.0);
uniform vec2 drift = vec2(0.0);

float ground(vec2 p) {
	return max(textureLod(height_map, p / map_extent + 0.5, 0.0).r, 0.0);
}

void fog() {
	vec2 p = WORLD_POSITION.xz;
	float h = ground(p);
	float above = max(WORLD_POSITION.y - h, 0.0);
	DENSITY = 0.0;
	if (above < 7.0) { // phần lớn ô sương nằm cao hơn: bỏ qua các lượt đọc texture còn lại
		float around = (ground(p + vec2(26.0, 0.0)) + ground(p - vec2(26.0, 0.0)) + ground(p + vec2(0.0, 26.0)) + ground(p - vec2(0.0, 26.0))) * 0.25;
		float hollow = 0.18 + 0.82 * smoothstep(-0.5, 2.5, around - h);
		float wisps = smoothstep(0.38, 0.68, textureLod(noise_tex, p * 0.013 + drift, 0.0).r * 0.65 + textureLod(noise_tex, p * 0.037 - drift * 2.0, 0.0).g * 0.35);
		DENSITY = amount * hollow * wisps * exp(-above * 0.75);
	}
	ALBEDO = tint;
	EMISSION = glow * DENSITY;
}
