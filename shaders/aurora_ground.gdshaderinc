// Ánh cực quang hắt xuống đất: dải sáng rộng trôi chậm, cùng màu với trời (World ghi aurora_glow).
global uniform vec3 aurora_glow;

vec3 aurora_on_ground(vec3 albedo, vec2 at, float time) {
	float curl = sin(at.y * 0.031 + time * 0.09) * 2.0;
	float band = sin(at.x * 0.055 + at.y * 0.024 + curl + time * 0.13) * 0.5 + 0.5;
	return albedo * aurora_glow * (0.10 + 0.75 * band * band);
}
