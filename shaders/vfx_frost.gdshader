shader_type spatial;
// Chùm băng mọc từ đất khi Sói Băng hiện hình, rồi vỡ vụn. CUSTOM0: gốc mảnh (xyz) và độ trễ (w).
render_mode cull_back, depth_prepass_alpha;
#include "vfx_common.gdshaderinc"

uniform sampler2D noise_tex : filter_nearest_mipmap, repeat_enable;
instance uniform float progress = 0.0; // 0..1 cả vòng đời

varying vec3 local;

void vertex() {
	float delay = CUSTOM0.w;
	float grow = clamp((progress - delay * 0.12) / 0.09, 0.0, 1.0);
	grow = 1.0 - pow(1.0 - grow, 3.0);
	local = VERTEX;
	VERTEX = CUSTOM0.xyz + (VERTEX - CUSTOM0.xyz) * vec3(mix(0.4, 1.0, grow), grow, mix(0.4, 1.0, grow));
	VERTEX.y -= smoothstep(0.7, 1.0, progress) * 0.35;
}

void fragment() {
	float n = texture(noise_tex, floor((local.xy + local.zz) * 26.0) / 26.0 * 0.6).r;
	if (n < (progress - 0.55) * 2.4) {
		discard;
	}
	float rim = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float vein = step(0.62, n);
	ALBEDO = mix(vec3(0.30, 0.52, 0.66), vec3(0.80, 0.92, 0.98), vein * 0.6 + clamp(local.y, 0.0, 1.0) * 0.4);
	ROUGHNESS = 0.22;
	SPECULAR = 0.7;
	float flash = exp(-progress * 9.0);
	EMISSION = vec3(0.16, 0.50, 0.75) * (floor(rim * 4.0) / 4.0 * 0.6 + vein * 0.25 + flash * 1.6);
}
