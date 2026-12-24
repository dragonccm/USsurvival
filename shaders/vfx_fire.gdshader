shader_type spatial;
// Quả cầu lửa và vụ nổ: vỏ nham thạch nứt, màu chia nấc, tan bằng cách thủng lỗ chứ không mờ dần.
render_mode unshaded, cull_disabled, shadows_disabled;
#include "vfx_common.gdshaderinc"

uniform sampler2D noise_tex : filter_nearest_mipmap, repeat_enable;
uniform sampler2D broad_tex : filter_linear, repeat_enable;
uniform vec3 hot : source_color = vec3(1.0, 0.56, 0.14);
uniform vec3 mid : source_color = vec3(1.0, 0.27, 0.04);
uniform vec3 crust : source_color = vec3(0.24, 0.035, 0.02);
instance uniform float blast = 0.0;  // 0 = quả cầu đang bay, >0 = tiến độ nổ
instance uniform float tail = 1.0;

varying vec3 local;

void vertex() {
	local = VERTEX;
	float n = hash2(floor(VERTEX.xy * 7.0) + floor(VERTEX.z * 7.0) + floor(clock * 14.0));
	VERTEX *= 0.86 + n * 0.3;
	if (blast > 0.0) {
		vec3 lump = floor(local * 2.3 + 0.5);
		VERTEX *= 0.8 + 0.45 * hash2(lump.xy + lump.z * 3.1);
	} else {
		// Đuôi kéo về phía sau (+Z): quả cầu bay theo -Z.
		float back = smoothstep(-0.1, 1.0, local.z);
		VERTEX.z += back * tail * (1.0 + n * 0.7);
		VERTEX.xy *= 1.0 - back * 0.55;
	}
}

void fragment() {
	vec3 d = normalize(local);
	vec2 uv = vec2(atan(d.x, d.z) / TAU * 2.0, d.y * 0.7);
	uv = floor(uv * vec2(96.0, 60.0)) / vec2(96.0, 60.0);
	float n = texture(noise_tex, uv * 0.5 + vec2(clock * 0.13, -clock * 0.5)).r;
	n = n * 0.65 + texture(noise_tex, uv * 1.1 + vec2(-clock * 0.2, clock * 0.31)).g * 0.35;
	float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float heat = 0.95 - rim * 0.55 + (n - 0.5) * 2.4;
	if (blast > 0.0) {
		// Nhiễu mảng lớn, lọc mềm: vỏ rách thành mảng lửa chứ không thành ô vuông.
		n = texture(broad_tex, uv * vec2(0.22, 0.30) + vec2(0.0, -clock * 0.25)).r * 0.7 + n * 0.3;
		heat = 0.98 - blast * 1.45 + (n - 0.5) * 2.2 - rim * 0.35;
		if (n < blast * 1.15 - 0.12 + rim * rim * 0.45) {
			discard;
		}
	} else if (local.z > 0.35 && n < (local.z - 0.35) * 0.9) {
		discard;
	}
	heat = floor(clamp(heat, 0.0, 0.999) * 5.0) / 4.0;
	vec3 col = mix(crust, mid, smoothstep(0.1, 0.55, heat));
	col = mix(col, hot, smoothstep(0.6, 1.0, heat));
	ALBEDO = col * (0.50 + heat * 0.95);
}
