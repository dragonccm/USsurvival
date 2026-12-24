shader_type spatial;
// Biển Gerstner. Toàn bộ tham số sóng do OceanWaves (CPU) đưa vào để va chạm bơi khớp hình.
render_mode cull_disabled, depth_draw_always, specular_schlick_ggx;

uniform vec4 waves[4];
uniform sampler2D depth_map : filter_linear, repeat_disable;
uniform sampler2D ripple_tex : filter_nearest_mipmap, repeat_enable; // rg normal, b bọt
uniform float map_extent;
uniform float full_depth;
uniform float shore_swell;
uniform float steepness;
uniform float ripple_time;
uniform vec3 deep_color : source_color = vec3(0.012, 0.055, 0.075);
uniform vec3 shallow_color : source_color = vec3(0.07, 0.24, 0.23);
uniform vec3 foam_color : source_color = vec3(0.78, 0.84, 0.85);

// Gợn nước quanh người chơi: mô phỏng trong src/nature/gpu_field.gd. ripple_at: xy góc cửa sổ, z = 1 / bề rộng (0 = tắt).
global uniform sampler2D ripple_map : filter_linear, repeat_disable;
global uniform vec4 ripple_at;
#include "nature_bend.gdshaderinc"

varying vec2 rest_pos;
varying vec3 wave_pos;

float floor_height(vec2 p) {
	return textureLod(depth_map, p / map_extent + 0.5, 0.0).r;
}

vec3 wave_offset(vec2 p) {
	float shelter = mix(shore_swell, 1.0, smoothstep(0.0, full_depth, -floor_height(p)));
	vec3 o = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		vec4 w = waves[i];
		float phase = dot(w.xy, p) - w.w;
		o += vec3(w.xy * cos(phase) * w.z * steepness / length(w.xy), sin(phase) * w.z).xzy * shelter;
	}
	return o;
}

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	rest_pos = world.xz;
	// Lưới ở xa thưa hơn bước sóng nên tắt dần dịch chuyển để không răng cưa.
	float keep = 1.0 - smoothstep(140.0, 420.0, length(VERTEX.xz));
	VERTEX += wave_offset(rest_pos) * keep;
	wave_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	float dist = length(VERTEX);
	float bed = floor_height(wave_pos.xz);
	float depth = wave_pos.y - bed;
	// Hố đào sâu dưới mặt biển: bản đồ đáy quá thưa để biết, nên hỏi nature_map.
	float pit = nature_marks(wave_pos.xz).a * 3.0;
	depth = pit > 0.03 ? max(depth, pit + wave_pos.y) : depth;
	float shelter = mix(shore_swell, 1.0, smoothstep(0.0, full_depth, -bed));

	vec2 slope = vec2(0.0);
	float crest = 0.0;
	for (int i = 0; i < 4; i++) {
		vec4 w = waves[i];
		float phase = dot(w.xy, rest_pos) - w.w;
		// Bước sóng nhỏ hơn vài pixel thì bỏ, tránh nhiễu moire.
		float seen = 1.0 - smoothstep(120.0, 900.0, dist * length(w.xy) * 2.0);
		slope += w.xy * cos(phase) * w.z * shelter * seen;
		crest += sin(phase) * w.z * shelter;
	}
	vec2 uv = rest_pos * 0.11;
	vec2 r1 = texture(ripple_tex, uv + vec2(0.021, 0.013) * ripple_time).rg - 0.5;
	vec2 r2 = texture(ripple_tex, uv * vec2(-0.43, 0.43) + vec2(-0.011, 0.017) * ripple_time).rg - 0.5;
	float energy = clamp(waves[0].z * 0.95, 0.12, 1.0);
	float calm = mix(1.0, 0.25, smoothstep(60.0, 700.0, dist));
	slope += (r1 + r2) * (0.22 + 0.26 * energy) * calm;
	float ring = 0.0;
	vec2 ruv = (wave_pos.xz - ripple_at.xy) * ripple_at.z;
	if (ripple_at.z > 0.0 && ruv.x > 0.0 && ruv.y > 0.0 && ruv.x < 1.0 && ruv.y < 1.0) {
		vec2 e = vec2(1.0 / 256.0, 0.0);
		float mid = textureLod(ripple_map, ruv, 0.0).r;
		float l = textureLod(ripple_map, ruv - e.xy, 0.0).r;
		float r = textureLod(ripple_map, ruv + e.xy, 0.0).r;
		float b = textureLod(ripple_map, ruv - e.yx, 0.0).r;
		float t = textureLod(ripple_map, ruv + e.yx, 0.0).r;
		slope += clamp(vec2(r - l, t - b) / (512.0 * e.x * ripple_at.w), -0.9, 0.9);
		// Đỉnh gợn nhọn thì loé một vệt bọt mảnh.
		ring = smoothstep(0.006, 0.030, mid * 4.0 - l - r - b - t);
	}
	vec3 n = normalize(vec3(-slope.x, 1.0, -slope.y));

	// Bọt: mép nước dồn vào theo nhịp sóng, và đầu sóng khi gió lớn.
	float foam_tex = texture(ripple_tex, rest_pos * 0.23 + r1 * 0.2 + vec2(0.01) * ripple_time).b;
	float foam_big = texture(ripple_tex, rest_pos * 0.037 - vec2(0.006) * ripple_time).b;
	float swash = 0.5 + 0.5 * sin(ripple_time * 0.9 + foam_big * 5.0 - depth * 2.6);
	float shore = (1.0 - smoothstep(0.05, 1.1, depth)) * (0.45 + 0.55 * swash);
	shore = max(shore, 1.0 - smoothstep(0.0, 0.22, depth));
	float cap = smoothstep(0.7, 1.7, crest) * energy;
	float foam = step(1.0 - max(shore, cap * 0.8) * 0.85, foam_tex * 0.72 + foam_big * 0.35);
	foam = max(foam, step(0.62, ring * 0.75 + foam_tex * 0.45) * step(0.05, ring));
	foam *= 1.0 - smoothstep(150.0, 500.0, dist);

	float clear = exp(-max(depth, 0.0) * 0.55);
	vec3 water = mix(deep_color, shallow_color, clamp(clear * 1.25, 0.0, 1.0));
	water += shallow_color * smoothstep(0.1, 1.5, crest) * 0.5; // ánh xuyên qua đầu sóng
	ALBEDO = mix(water, foam_color, foam);
	ALPHA = clamp(max(1.0 - clear * 0.92, foam * 0.9) * smoothstep(-0.02, 0.10, depth), 0.0, 1.0);
	ROUGHNESS = mix(mix(0.07, 0.22, smoothstep(40.0, 600.0, dist)), 0.9, foam);
	SPECULAR = mix(0.6, 0.1, foam);
	METALLIC = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
