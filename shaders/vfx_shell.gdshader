shader_type spatial;
// Vỏ Khiên Cổ Ngữ: chỉ hiện viền và gợn sóng nơi trúng đòn để không che tầm nhìn; vỡ thành mảnh khi cạn.
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never, blend_premul_alpha;
#include "vfx_common.gdshaderinc"

uniform sampler2D runes : filter_nearest;
instance uniform vec4 tint = vec4(0.35, 0.75, 1.0, 1.0);
instance uniform float strength = 1.0;  // phần khiên còn lại 0..1
instance uniform float shatter = 0.0;   // 0 nguyên, 1 tan hết
instance uniform vec4 ripple = vec4(0.0, 0.0, 1.0, 10.0); // hướng trúng đòn (cục bộ), số giây đã qua

varying vec3 local;
varying flat vec3 center;
varying vec3 facing;

void vertex() {
	center = CUSTOM0.xyz;
	local = VERTEX;
	vec3 n = normalize(center);
	float r = hash2(center.xy * 9.0 + center.z);
	float wave = acos(clamp(dot(normalize(VERTEX), normalize(ripple.xyz)), -1.0, 1.0));
	float ring = exp(-pow((wave - ripple.w * 5.0) * 4.0, 2.0)) * exp(-ripple.w * 3.0);
	VERTEX -= NORMAL * ring * 0.10;
	if (shatter > 0.0) {
		float a = shatter * (r - 0.5) * 9.0;
		vec3 d = VERTEX - center;
		vec3 axis = normalize(cross(n, vec3(0.31, 0.8, 0.52)));
		d = d * cos(a) + cross(axis, d) * sin(a) + axis * dot(axis, d) * (1.0 - cos(a));
		VERTEX = center + d * (1.0 - shatter * 0.7) + n * shatter * (0.5 + r * 0.9) - vec3(0.0, shatter * shatter * 0.9, 0.0);
	}
}

void fragment() {
	vec3 v = normalize(VIEW);
	float rim = 1.0 - abs(dot(normalize(NORMAL), v));
	vec3 dir = normalize(local * vec3(1.0, 0.8, 1.0));
	// Lưới pixel trên mặt khiên theo góc phương vị và độ cao.
	vec2 grid = vec2(atan(dir.x, dir.z) / TAU * 18.0 + clock * 0.03, -dir.y * 4.5);
	vec2 cell = floor(grid);
	vec2 px = floor(fract(grid) * vec2(16.0, 32.0));
	float id = floor(hash2(cell) * 24.0);
	vec2 uv = (vec2(mod(id, 8.0), floor(id / 8.0)) * vec2(16.0, 32.0) + px + 0.5) / 128.0;
	float glyph = textureLod(runes, uv, 0.0).a;
	float pick = step(0.45, hash2(cell + floor(clock * 0.7)));

	float wave = acos(clamp(dot(dir, normalize(ripple.xyz)), -1.0, 1.0));
	float ring = exp(-pow((wave - ripple.w * 5.0) * 3.5, 2.0)) * exp(-ripple.w * 2.6);
	float hurt = exp(-wave * wave * 3.5) * exp(-ripple.w * 3.2);

	float light = pow(rim, 5.0) * 0.38 * (0.45 + 0.55 * strength);
	light += glyph * pick * pow(rim, 2.2) * 0.42;
	light += ring * 0.30 + hurt * (0.10 + glyph * 0.8);
	light = floor(light * 14.0 + hash2(px + cell * 40.0) * 0.3) / 14.0;
	if (shatter > 0.0) {
		light = (0.5 + 0.3 * hash2(center.yz * 7.0) + glyph * 0.5) * step(shatter, 0.35 + 0.65 * hash2(center.xz * 13.0 + center.y));
	}
	light *= tint.a;
	if (light <= 0.01) {
		discard;
	}
	ALBEDO = tint.rgb * tint.rgb * 1.8 + vec3(0.7) * smoothstep(0.7, 1.4, light);
	PREMUL_ALPHA_FACTOR = min(light, 1.2);
	ALPHA = clamp(light * 0.30, 0.0, 0.4);
}
