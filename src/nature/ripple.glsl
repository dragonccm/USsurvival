#[compute]
#version 450
// Phương trình sóng trên lưới 256x256 đi theo người chơi. r = độ cao (m), g = vận tốc mỗi bước.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rg16f, set = 0, binding = 0) uniform restrict readonly image2D before;
layout(rg16f, set = 0, binding = 1) uniform restrict writeonly image2D after;
layout(set = 0, binding = 2, std430) restrict readonly buffer Splats { vec4 splats[32]; }; // xz trong cửa sổ (ô), bán kính (ô), lực
layout(push_constant, std430) uniform Push {
	ivec2 shift; // cửa sổ vừa trượt mấy ô
	ivec2 corner; // góc cửa sổ tính theo ô của thế giới
	int count;
	float rain;
	float seed;
	float dry;
} push;

const float SPEED = 0.045; // (tốc độ sóng * bước / cỡ ô)^2

vec2 state(ivec2 p) {
	p += push.shift;
	if (p.x < 0 || p.y < 0 || p.x > 255 || p.y > 255) {
		return vec2(0.0);
	}
	return imageLoad(before, p).rg;
}

vec3 hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

// Vết lõm có gờ quanh: tổng gần bằng 0 nên mặt nước không dâng dần.
float dent(float d2) {
	return (1.0 - d2) * exp(-d2);
}

void main() {
	ivec2 p = ivec2(gl_GlobalInvocationID.xy);
	vec2 s = state(p);
	float cross_sum = state(p + ivec2(1, 0)).r + state(p - ivec2(1, 0)).r + state(p + ivec2(0, 1)).r + state(p - ivec2(0, 1)).r;
	float diagonal = state(p + ivec2(1, 1)).r + state(p - ivec2(1, 1)).r + state(p + ivec2(1, -1)).r + state(p + ivec2(-1, 1)).r;
	float bend = (cross_sum * 4.0 + diagonal - 20.0 * s.r) / 6.0;
	float speed = (s.g + bend * SPEED) * 0.991;
	for (int i = 0; i < push.count; i++) {
		vec4 splat = splats[i];
		vec2 gap = (vec2(p) - splat.xy) / splat.z;
		float d2 = dot(gap, gap);
		if (d2 < 9.0) {
			speed -= splat.w * dent(d2);
		}
	}
	if (push.rain > 0.0) {
		ivec2 cell = ivec2(floor(vec2(p + push.corner) / 20.0));
		vec3 luck = hash3(vec3(cell, push.seed));
		if (luck.z < push.rain * 0.035) {
			vec2 at = (vec2(cell) + 0.25 + 0.5 * luck.xy) * 20.0 - vec2(push.corner);
			vec2 gap = (vec2(p) - at) / 1.5;
			speed -= 0.010 * dent(dot(gap, gap));
		}
	}
	float high = (s.r + speed) * 0.9995;
	vec2 rim = vec2(min(p, 255 - p)) / 20.0;
	float keep = clamp(min(rim.x, rim.y), 0.0, 1.0);
	keep = mix(0.88, 1.0, keep);
	imageStore(after, p, vec4(clamp(high, -0.5, 0.5) * keep, clamp(speed, -0.2, 0.2) * keep, 0.0, 0.0));
}
