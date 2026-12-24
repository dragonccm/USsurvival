shader_type spatial;
// Lưỡi lửa bếp: thẻ đứng quay quanh trục Y về camera, ảnh pixel sinh từ nhiễu cuộn, ngả theo gió.
// INSTANCE_CUSTOM: (hạt giống, bề ngang, bề cao, -).
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;
#include "vfx_common.gdshaderinc"

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform float heat = 1.0;   // 0 tắt, 1 cháy đều, >1 vừa thêm củi
uniform float shelter = 0.6; // phần gió bị chắn

varying flat float seed;

void vertex() {
	seed = INSTANCE_CUSTOM.x;
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 to = CAMERA_POSITION_WORLD - root;
	vec3 side = normalize(vec3(to.z, 0.0, -to.x) + vec3(1e-4, 0.0, 0.0));
	float beat = 0.9 + 0.1 * sin(clock * 9.0 + seed * 20.0) + 0.06 * sin(clock * 23.0 + seed * 7.0);
	float up = VERTEX.y * INSTANCE_CUSTOM.z * heat * beat;
	vec2 lean = wind_dir * wind_strength * (1.0 - shelter) * up * up * 0.9;
	vec3 world = root + side * VERTEX.x * INSTANCE_CUSTOM.y * mix(0.55, 1.0, min(heat, 1.0)) + vec3(lean.x, up, lean.y);
	POSITION = heat > 0.01 ? PROJECTION_MATRIX * (VIEW_MATRIX * vec4(world, 1.0)) : vec4(2.0, 2.0, 2.0, 1.0);
}

void fragment() {
	vec2 p = (floor(UV * vec2(26.0, 40.0)) + 0.5) / vec2(26.0, 40.0);
	float h = 1.0 - p.y; // 0 gốc, 1 ngọn
	float step_clock = floor(clock * 15.0) / 15.0; // nhịp 15 khung hình như hoạt hình vẽ tay
	float n = texture(noise_tex, vec2(p.x * 0.17 + seed, p.y * 0.22 + step_clock * 0.30 + seed * 3.0)).r;
	float n2 = texture(noise_tex, vec2(p.x * 0.42 - seed, p.y * 0.40 + step_clock * 0.62)).g;
	float x = (p.x - 0.5) + (n - 0.5) * 0.55 * h + sin(h * 6.0 - step_clock * 7.0 + seed * 11.0) * 0.07 * h;
	float width = 0.40 * pow(max(1.0 - h, 0.0), 0.75) * smoothstep(-0.12, 0.16, h);
	float body = 1.0 - abs(x) / max(width, 0.001);
	float v = body * 0.95 + (n2 - 0.5) * 1.1 * (0.35 + h) - h * 0.22;
	if (v < 0.08) {
		discard;
	}
	float q = floor(clamp(v * 1.25, 0.0, 0.999) * 5.0) / 4.0;
	vec3 col = mix(vec3(0.55, 0.020, 0.030), vec3(1.0, 0.20, 0.02), smoothstep(0.0, 0.4, q));
	col = mix(col, vec3(1.0, 0.46, 0.05), smoothstep(0.4, 0.75, q));
	col = mix(col, vec3(1.0, 0.76, 0.26), smoothstep(0.75, 1.0, q));
	ALBEDO = col * (0.6 + q * 0.65);
	PREMUL_ALPHA_FACTOR = 1.0;
	ALPHA = 0.5 + 0.45 * q;
}
