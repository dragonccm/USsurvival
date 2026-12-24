// Dùng chung cho hiệu ứng: đồng hồ riêng (dừng cùng game), nhiễu bậc thang và ánh nền ngày đêm.
global uniform float night_amount;
global uniform vec2 wind_dir;
global uniform float wind_strength;
global uniform vec3 hero_at;

uniform float clock = 0.0;

float hash1(float n) {
	return fract(sin(n * 127.1 + 11.7) * 43758.5453);
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Ánh sáng cộng thêm mất hút trên nền trưa: ban ngày phải che bớt nền thì màu mới đậm.
float day_cover(float night_share) {
	return mix(0.82, night_share, night_amount);
}

// Màu hiệu ứng không nhận đèn nên phải tự tối đi về đêm, nếu không khói sẽ phát sáng.
vec3 ambient_tint() {
	return mix(vec3(0.60, 0.61, 0.62), vec3(0.055, 0.075, 0.12), night_amount);
}
