// Dùng chung cho mọi vật rải bằng MultiMesh: chọn LOD theo từng cây và gió.
global uniform vec2 wind_dir;
global uniform float wind_strength;
global uniform float wetness;


uniform float lod_min = 0.0;      // gần hơn mức này thì LOD khác đang vẽ
uniform float lod_max = 1000.0;
uniform float shrink_from = 1000.0; // từ đây thu nhỏ dần tới lod_max để không "bật" ra
uniform float bend = 0.0;         // độ nghiêng cả thân theo gió
uniform float flutter = 0.0;      // rung của lá theo vertex color R

float instance_scale(mat4 model, mat4 main_cam) {
	float dist = distance(model[3].xyz, main_cam[3].xyz);
	if (dist < lod_min || dist >= lod_max) {
		return 0.0;
	}
	return 1.0 - smoothstep(shrink_from, lod_max, dist);
}

// Độ lệch theo gió trong không gian model.
vec3 wind_offset(mat4 model, vec3 v, float sway, float time) {
	vec3 root = model[3].xyz;
	float gust = sin(dot(root.xz, wind_dir) * 0.09 - time * 1.4) * 0.5 + sin(dot(root.zx, vec2(0.031, 0.047)) - time * 0.6) * 0.5;
	float push = wind_strength * (0.55 + 0.45 * gust);
	float phase = dot(root, vec3(1.7, 0.0, 2.3)) + v.x * 1.3 + v.z * 1.7;
	float shake = sin(time * (3.0 + 4.0 * wind_strength) + phase) * (0.25 + wind_strength);
	vec2 h = wind_dir * push * (bend * v.y * v.y + flutter * sway) + vec2(shake, cos(time * 2.7 + phase)) * flutter * sway * 0.22;
	vec3 world = vec3(h.x, -dot(h, h) * 0.35, h.y);
	mat3 m = mat3(model);
	return (transpose(m) * world) / max(dot(m[1], m[1]), 1e-4);
}
