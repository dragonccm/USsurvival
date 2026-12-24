#[compute]
#version 450
// Cỏ bị đè quanh người và thú: rg = hướng ngả nhân độ rạp, bật dậy dần.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rg16f, set = 0, binding = 0) uniform restrict readonly image2D before;
layout(rg16f, set = 0, binding = 1) uniform restrict writeonly image2D after;
layout(set = 0, binding = 2, std430) restrict readonly buffer Splats { vec4 splats[32]; }; // xz trong cửa sổ (ô), bán kính (ô), lực
layout(push_constant, std430) uniform Push {
	ivec2 shift;
	ivec2 corner;
	int count;
	float rain;
	float seed;
	float keep; // phần còn lại sau bước này
} push;

void main() {
	ivec2 p = ivec2(gl_GlobalInvocationID.xy);
	ivec2 q = p + push.shift;
	vec2 lean = vec2(0.0);
	if (q.x >= 0 && q.y >= 0 && q.x < 256 && q.y < 256) {
		lean = imageLoad(before, q).rg * push.keep;
	}
	for (int i = 0; i < push.count; i++) {
		vec4 splat = splats[i];
		vec2 gap = vec2(p) - splat.xy;
		float d = length(gap) / splat.z;
		if (d < 1.0) {
			float press = (1.0 - d * d) * splat.w;
			vec2 want = gap / max(length(gap), 0.35) * press;
			lean = length(want) > length(lean) ? mix(lean, want, 0.55) : lean;
		}
	}
	imageStore(after, p, vec4(length(lean) < 0.004 ? vec2(0.0) : lean, 0.0, 0.0));
}
