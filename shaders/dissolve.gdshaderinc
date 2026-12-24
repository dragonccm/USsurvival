// Rã thành ô vuông: từng khối nhỏ tắt dần theo thứ tự ngẫu nhiên, khối sắp tắt rực lên màu nắng rừng.
varying vec3 model_pos;
varying flat vec2 fate; // x: 0 nguyên .. 1 tan hết; y: cắt bỏ phần thân thấp hơn mức này (đã thành gốc)
const float DISSOLVE_CELLS = 7.0; // ô mỗi mét

float dissolve_order(vec3 p) {
	vec3 c = floor(p * DISSOLVE_CELLS);
	return fract(sin(dot(c, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

bool dissolved(vec3 p, float amount) {
	return amount > 0.0 && dissolve_order(p) < amount;
}

vec3 dissolve_rim(vec3 p, float amount) {
	float near = 1.0 - smoothstep(0.0, 0.28, dissolve_order(p) - amount);
	return vec3(1.0, 0.62, 0.14) * near * smoothstep(0.0, 0.12, amount) * 0.85;
}
