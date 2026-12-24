shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled, shadows_disabled;
// Bướm chập chờn quanh chỗ của mình. INSTANCE_CUSTOM: x = pha, y = nhịp, z = tầm bay.

uniform float presence = 1.0;
uniform float glow = 0.28;   // tự sáng nhẹ cho cánh rực lên trong nắng

varying vec3 tint;

void vertex() {
	vec4 k = INSTANCE_CUSTOM;
	float t = TIME * mix(0.5, 0.9, k.y) + k.x * 90.0;
	vec3 drift = vec3(sin(t) + 0.5 * sin(t * 2.3 + 1.0), 0.35 * sin(t * 1.7) + 0.16 * sin(t * 7.0), cos(t * 0.8) + 0.5 * cos(t * 1.9)) * mix(0.6, 1.7, k.z);
	vec3 speed = vec3(cos(t) + 1.15 * cos(t * 2.3 + 1.0), 0.0, -0.8 * sin(t * 0.8) - 0.95 * sin(t * 1.9));
	vec3 ahead = normalize(speed + vec3(0.001, 0.0, 0.0));
	vec3 right = normalize(cross(ahead, vec3(0.0, 1.0, 0.0)));
	float beat = 0.25 + 0.95 * sin(TIME * mix(11.0, 17.0, k.y) + k.x * 60.0);
	float span = abs(VERTEX.x);
	vec3 v = vec3(VERTEX.x * cos(beat), VERTEX.y + span * sin(beat), VERTEX.z);
	// Hiện dần theo khoảng cách nên không bao giờ thấy chúng bật ra.
	vec3 home = MODEL_MATRIX[3].xyz + drift;
	float near = 1.0 - smoothstep(15.0, 20.0, distance(home, CAMERA_POSITION_WORLD));
	v *= presence * near;
	VERTEX = drift + right * v.x + vec3(0.0, v.y, 0.0) - ahead * v.z;
	NORMAL = vec3(0.0, 1.0, 0.0);
	tint = COLOR.rgb;
}

void fragment() {
	ALBEDO = tint;
	EMISSION = tint * glow;
	ROUGHNESS = 0.7;
}
