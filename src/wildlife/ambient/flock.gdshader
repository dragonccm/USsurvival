shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// Đàn chim lượn vòng, tính trọn trong vertex shader.
// INSTANCE_CUSTOM: x = pha, y = bán kính, z = độ cao, w = nhịp riêng (đều 0..1).

uniform float turn = 0.0;      // góc đã bay, CPU cộng dồn để đổi tốc độ không giật
uniform float scatter = 0.0;   // 0 lượn yên, 1 tán loạn
uniform float presence = 1.0;  // 0 thì thu nhỏ biến mất
uniform vec2 radius = vec2(7.0, 19.0);
uniform float height = 9.0;
uniform float beat = 9.0;      // nhịp vỗ, rad/s
uniform float glide = 0.75;    // phần thời gian dang cánh lướt

varying vec3 tint;

void vertex() {
	vec4 k = INSTANCE_CUSTOM;
	float way = k.w > 0.82 ? -1.0 : 1.0;
	float pace = mix(0.75, 1.3, fract(k.w * 7.3));
	float a = k.x * TAU + turn * pace * way;
	float r = mix(radius.x, radius.y, k.y) * (1.0 + scatter * (0.7 + 1.6 * fract(k.w * 3.7)));
	r *= 1.0 + 0.16 * sin(turn * 0.7 + k.x * 40.0);
	float lift = k.z * height + sin(turn * 0.9 * pace + k.y * 20.0) * 1.3 + scatter * (4.0 + 9.0 * k.z);
	vec3 at = vec3(cos(a) * r, lift, sin(a) * r);
	vec3 ahead = normalize(vec3(-sin(a), 0.07 * cos(turn + k.y * 20.0), cos(a))) * way;
	vec3 inward = vec3(-cos(a), 0.0, -sin(a));
	vec3 up = normalize(vec3(0.0, 1.0, 0.0) + inward * (0.35 + 0.25 * k.w));
	vec3 right = normalize(cross(ahead, up));
	up = cross(right, ahead);

	float calm = smoothstep(glide - 0.2, glide + 0.05, 0.5 + 0.5 * sin(TIME * (0.5 + k.w * 0.5) + k.x * 31.0));
	float power = mix(calm, 1.0, scatter);
	float phase = TIME * beat * mix(0.85, 1.2, k.w) * (1.0 + 0.5 * scatter) + k.x * 50.0;
	float reach = UV.x;
	float span = abs(VERTEX.x);
	vec3 v = VERTEX;
	v.y += span * (0.10 + 0.75 * power * sin(phase - reach * 1.1));
	v.x *= 1.0 - 0.18 * power * reach * (0.5 + 0.5 * cos(phase));
	v *= presence;
	VERTEX = at + right * v.x + up * v.y - ahead * v.z;
	NORMAL = normalize(right * NORMAL.x + up * NORMAL.y - ahead * NORMAL.z);
	tint = COLOR.rgb;
}

void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 0.8;
}
