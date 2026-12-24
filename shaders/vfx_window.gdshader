shader_type spatial;
// Ánh bếp hắt ra ngoài nhà ban đêm: ô cửa sổ rực, quầng quanh ô, vệt sáng đổ xuống đất.
// INSTANCE_CUSTOM: (0 ô cửa / 1 quầng / 2 vệt đất, hạt giống, độ sáng, 1 = khung cửa ra vào).
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never, blend_premul_alpha;

global uniform float night_amount;
uniform sampler2D noise_tex : filter_linear, repeat_enable;

varying flat vec4 info;

void vertex() {
	info = INSTANCE_CUSTOM;
	// Tắt hoặc ban ngày thì gom về một điểm, khỏi tốn pixel nào.
	if (info.z * night_amount < 0.01) {
		VERTEX = vec3(0.0);
	} else if (info.x > 0.5 && info.x < 1.5) {
		// Càng xa quầng càng nở ra và nhích về phía mắt: nhìn từ đồi bên kia vẫn thấy đốm ấm.
		vec3 to = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
		float far = clamp(length(to) / 60.0, 0.0, 1.0);
		VERTEX.xy *= 1.0 + far * 1.3;
		VERTEX.z += far * 0.5;
	}
}

float glow_step(float v, vec2 cell) {
	float grain = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5);
	return floor(v * 9.0 + grain * 0.8) / 9.0;
}

void fragment() {
	// Bếp chập chờn: nhịp chậm lẫn nhịp nhanh, cả nhà cùng một nhịp.
	float slow = textureLod(noise_tex, vec2(TIME * 0.11, info.y), 0.0).r;
	float fast = textureLod(noise_tex, vec2(TIME * 0.43, info.y + 0.4), 0.0).r;
	float beat = 0.62 + 0.52 * slow + 0.28 * fast;
	float power = info.z * smoothstep(0.15, 0.75, night_amount) * beat;
	float light;
	vec3 col;
	float hide = 0.0;
	if (info.x < 0.5) {
		vec2 g = floor(UV * vec2(24.0, 20.0));
		vec2 p = (g + 0.5) / vec2(24.0, 20.0);
		float lick = texture(noise_tex, vec2(p.x * 0.35 + info.y, p.y * 0.25 + TIME * 0.09)).r;
		light = 0.60 + 0.55 * p.y + (lick - 0.5) * 0.9;
		light = floor(light * 6.0) / 6.0;
		col = mix(vec3(0.90, 0.20, 0.03), vec3(1.0, 0.56, 0.14), smoothstep(0.45, 1.0, light)) * 1.35;
		light = mix(0.86, 0.30, info.w);
		hide = light * mix(0.7, 0.15, info.w);
	} else if (info.x < 1.5) {
		vec2 g = floor(UV * 30.0);
		float d = length((g + 0.5) / 30.0 - 0.5) * 2.0;
		light = glow_step(pow(max(1.0 - d, 0.0), 2.0) * 0.58, g);
		col = vec3(1.0, 0.34, 0.07);
	} else {
		// UV.y: 0 sát vách, 1 ngoài xa; vệt loe dần.
		vec2 g = floor(UV * vec2(34.0, 40.0));
		vec2 p = (g + 0.5) / vec2(34.0, 40.0);
		float half_width = mix(0.20, 0.46, p.y);
		float side = 1.0 - smoothstep(half_width * 0.45, half_width, abs(p.x - 0.5));
		float bar = info.w > 0.5 ? 1.0 : mix(1.0, smoothstep(0.02, 0.07, abs(p.x - 0.5)), 0.5 * (1.0 - p.y)); // bóng thanh giữa
		light = glow_step(side * bar * pow(1.0 - p.y, 1.3) * smoothstep(0.0, 0.10, p.y) * 0.62, g);
		col = vec3(1.0, 0.40, 0.09) * 1.15;
	}
	light *= power;
	if (light < 0.012) {
		discard;
	}
	ALBEDO = col;
	PREMUL_ALPHA_FACTOR = min(light, 1.0);
	ALPHA = min(hide * power, 0.9);
}
