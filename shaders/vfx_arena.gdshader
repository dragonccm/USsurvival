shader_type spatial;
// Mặt băng của đấu trường: băng hà xanh thẳm, vết nứt chìm nhiều tầng trượt theo góc nhìn, ba vòng khắc cổ và hàng rune sáng dần theo wake; mép tan loang lổ vào đất.
render_mode cull_back, depth_prepass_alpha;

global uniform float night_amount;
uniform sampler2D noise_tex : filter_nearest_mipmap, repeat_enable;
uniform sampler2D smooth_tex : filter_linear_mipmap, repeat_enable; // vết nứt mảnh cần nhiễu mịn, kẻo vỡ thành ô vuông
uniform sampler2D runes : filter_nearest;
uniform float wake = 0.0;   // 0 ngủ, 1 đang giao chiến
uniform float rage = 0.0;   // 1 = giai đoạn cuối, mạch tím
uniform float radius = 23.0;

varying vec2 flat_at;
varying vec3 sight; // từ mắt tới mặt băng
const float TURN = 6.28318530718;

float ring_at(float r, float at, float half_width) {
	return step(abs(r - at), half_width);
}

// Đường nứt mảnh là đường mức của nhiễu mịn.
float crack_at(vec2 p, float wide) {
	return smoothstep(wide, wide * 0.2, abs(texture(smooth_tex, p).r - 0.5));
}

void vertex() {
	flat_at = VERTEX.xz;
	sight = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD;
}

void fragment() {
	vec2 g = floor(flat_at * 28.0) / 28.0;
	float r = length(g);
	float n = texture(noise_tex, g * 0.045).r;
	float fine = texture(noise_tex, g * 0.21 + 0.3).r;
	if (r > radius - 0.4 - n * 5.5) {
		discard;
	}
	float a = atan(g.x, -g.y);
	float crack = smoothstep(0.011, 0.002, abs(texture(smooth_tex, g * 0.028 + 0.17).r - 0.5));
	float hair = smoothstep(0.012, 0.0, abs(texture(smooth_tex, g * 0.075 + 0.61).r - 0.52)) * 0.45;
	// Nhìn xuyên xuống: mỗi tầng lệch theo góc nhìn, càng sâu càng mờ và xanh.
	vec2 slide = sight.xz / max(-sight.y, 0.35 * length(sight.xz) + 0.1);
	vec2 d1 = floor((flat_at + slide * 0.35) * 24.0) / 24.0;
	vec2 d2 = floor((flat_at + slide * 1.10) * 18.0) / 18.0;
	float deep = texture(smooth_tex, d2 * 0.017 + 0.4).r;
	float cloud = texture(smooth_tex, d1 * 0.040 + 0.2).r;
	vec3 col = mix(vec3(0.002, 0.030, 0.075), vec3(0.008, 0.150, 0.215), smoothstep(0.36, 0.64, deep));
	col = mix(col, vec3(0.020, 0.260, 0.300), smoothstep(0.52, 0.72, cloud) * 0.65);
	col += vec3(0.010, 0.170, 0.260) * crack_at(d2 * 0.030 + 0.37, 0.022) * 0.55; // nứt tầng đáy
	col += vec3(0.030, 0.300, 0.380) * crack_at(d1 * 0.036 + 0.71, 0.015) * 0.65; // nứt tầng giữa
	float bubble = step(0.80, texture(noise_tex, d1 * 0.33 + 0.1).r) * step(0.5, cloud);
	col += vec3(0.03, 0.22, 0.28) * bubble * 0.5;
	col *= 0.80 + 0.30 * fine;
	col *= mix(0.30, 1.0, max(night_amount, wake)); // nắng trưa rọi thẳng: hạ nền để màu băng còn thẫm
	float drift = texture(smooth_tex, vec2(g.x * 0.16 + g.y * 0.05, g.y * 0.035)).r;
	float snow = step(0.94, drift * 0.55 + fine * 0.30 + smoothstep(18.0, 23.5, r) * 0.5 - 0.09);
	col = mix(col, vec3(0.20, 0.40, 0.52) * mix(0.6, 1.0, max(night_amount, wake)), snow * 0.8);
	float carve = ring_at(r, 18.6, 0.08) + ring_at(r, 16.9, 0.08) + ring_at(r, 7.4, 0.07) + ring_at(r, 3.3, 0.06);
	// Tám nan hoa nối hai vòng trong, như bánh xe mặt trời.
	float spoke = step(abs(fract(a / TURN * 8.0 + 0.5) - 0.5) * r * TURN / 8.0, 0.05) * step(3.3, r) * step(r, 7.4);
	carve = min(carve + spoke, 1.0);
	// Hàng rune giữa hai vòng ngoài.
	float turn = (a / TURN + 0.5) * 72.0;
	vec2 cell = vec2(fract(turn), (18.45 - r) / 1.4);
	float id = mod(floor(turn) * 7.0, 24.0);
	float glyph = 0.0;
	if (cell.y > 0.0 && cell.y < 1.0) {
		vec2 px = (floor(cell * vec2(16.0, 32.0)) + 0.5 + vec2(mod(id, 8.0), floor(id / 8.0)) * vec2(16.0, 32.0)) / 128.0;
		glyph = textureLod(runes, px, 0.0).a;
	}
	float ink = max(carve, glyph);
	col = mix(col, vec3(0.16, 0.52, 0.62) * mix(0.45, 1.0, max(night_amount, wake)), (crack + hair) * 0.55); // mép nứt trên mặt bắt sáng
	col = mix(col, vec3(0.004, 0.022, 0.050), ink * 0.85);
	ALBEDO = col;
	ROUGHNESS = mix(0.42, 0.90, snow);
	SPECULAR = mix(0.18, 0.08, snow); // bóng quá thì trời trưa phủ trắng cả mặt băng
	NORMAL_MAP = vec3(0.5 + (fine - 0.5) * 0.35, 0.5 + (n - 0.5) * 0.35, 1.0);
	vec3 cold = vec3(0.12, 0.62, 1.0);
	vec3 hot = vec3(0.62, 0.22, 1.0);
	float sweep = smoothstep(0.0, 1.0, wake * 24.0 - r); // sáng lan từ tâm ra
	float beat = 0.75 + 0.25 * sin(TIME * mix(1.4, 4.2, rage) - r * 0.35);
	float glow = ink * mix(0.55 + 0.10 * night_amount, 1.7 * sweep + 0.1, step(0.001, wake)) + crack * (0.22 + 1.1 * sweep * step(0.001, wake));
	EMISSION = mix(cold, hot, rage * smoothstep(0.35, 0.6, deep)) * glow * beat * 1.3;
}
