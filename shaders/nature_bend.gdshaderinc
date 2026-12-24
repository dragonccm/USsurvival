// Dấu vết của người chơi và lửa lên cây cỏ. Nature (src/nature) ghi các biến toàn cục này; chưa có Nature thì mọi thứ bằng 0.
// nature_map: 1 m một điểm, cuộn vòng 256 m. r đất đã đào đắp, g cháy sém, b còn đỏ lửa, a hố sâu dưới mặt biển (/3 m).
global uniform sampler2D nature_map : filter_linear, repeat_enable;
global uniform vec4 nature_at; // xy tâm vùng còn đúng, z đồng hồ (giây)
// trample_map: cỏ bị đè. rg = hướng và độ rạp.
global uniform sampler2D trample_map : filter_linear, repeat_disable;
global uniform vec4 trample_at; // xy góc cửa sổ, z = 1 / bề rộng (0 = tắt)

vec4 nature_marks(vec2 p) {
	vec2 gap = abs(p - nature_at.xy);
	return textureLod(nature_map, (p + 0.5) / 256.0, 0.0) * (1.0 - smoothstep(112.0, 126.0, max(gap.x, gap.y)));
}

// Cỡ còn lại của một khóm: biến mất trên đất đào, cháy trụi còn gốc rạ; sẹo cháy liền dần thì cỏ cao dần lên.
float nature_size(vec4 marks, bool grass) {
	if (!grass) {
		return 1.0;
	}
	return (1.0 - step(0.12, marks.r)) * mix(1.0, 0.16, smoothstep(0.10, 0.85, marks.g));
}

// Cháy đen phần gần đất: cỏ và bụi đen cả khóm, cây to chỉ sém gốc. high: m trên gốc.
float nature_char(vec4 marks, float high) {
	return smoothstep(0.15, 0.8, marks.g) * (1.0 - smoothstep(1.8, 5.0, high));
}

// Cỏ, bụi thấp ngả khỏi chân người và thú; trả về độ lệch trong không gian model.
vec3 nature_lean(mat4 model, vec3 v, float sway) {
	vec2 uv = (model[3].xz - trample_at.xy) * trample_at.z;
	if (trample_at.z == 0.0 || uv.x <= 0.0 || uv.y <= 0.0 || uv.x >= 1.0 || uv.y >= 1.0) {
		return vec3(0.0);
	}
	vec2 push = textureLod(trample_map, uv, 0.0).rg;
	float amount = min(length(push), 1.0);
	if (amount < 0.02) {
		return vec3(0.0);
	}
	mat3 m = mat3(model);
	float tall = max(v.y, 0.0) * length(m[1]);
	float low = 1.0 - smoothstep(1.4, 2.6, tall); // cây cao không ngả theo bước chân
	vec3 world = vec3(push.x, -0.62 * amount * amount, push.y) * vec3(0.75, 1.0, 0.75) * min(tall, 1.1) * (0.35 + 0.65 * sway) * low;
	return (transpose(m) * world) / max(dot(m[1], m[1]), 1e-4);
}

vec3 nature_sooty(vec3 col, float burnt) {
	return mix(col, vec3(0.020, 0.014, 0.020) + col * 0.10, burnt);
}
