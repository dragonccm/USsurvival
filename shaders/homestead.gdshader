shader_type spatial;
// Mảnh nhà: mọi chất liệu nằm trong một mảng texture, lớp ghi ở COLOR.a, che khuất ở COLOR.r.
// INSTANCE_CUSTOM: (độ vững 0..1, sáng lên khi vừa đặt hoặc đang ngắm gỡ, mặt -Z ngoài trời, mặt +Z ngoài trời).
#include "sun_patches.gdshaderinc"
#include "nature_bend.gdshaderinc"
global uniform float wetness;
global uniform float snow_cover;
global uniform float night_amount;

uniform sampler2DArray albedo_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2DArray normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray orm_tex : filter_nearest_mipmap, repeat_enable;
uniform vec3 rune_color : source_color = vec3(0.30, 0.86, 1.0);
uniform float show_support = 0.0; // 1 khi đang xây

varying flat float layer;
varying flat vec4 info;
varying float outdoors; // 0 trong nhà, 1 ngoài trời
varying vec3 world_normal;
varying vec3 world_pos;
varying vec3 sun_tone;
varying float burnt; // lửa đồng cỏ táp vào chân vách

void vertex() {
	layer = round(COLOR.a * 255.0);
	info = INSTANCE_CUSTOM;
	outdoors = mix(info.z, info.w, smoothstep(-0.05, 0.05, VERTEX.z));
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	sun_tone = mix(vec3(1.0), sun_patch(world_pos.xz, TIME, wetness, night_amount), outdoors);
	burnt = nature_char(nature_marks(world_pos.xz + world_normal.xz * 0.9), world_pos.y - MODEL_MATRIX[3].y) * outdoors * 0.85;
}

// Lục vững chãi, vàng lưng chừng, đỏ sắp đổ.
vec3 support_tint(float s) {
	return mix(mix(vec3(0.95, 0.10, 0.05), vec3(1.0, 0.72, 0.10), smoothstep(0.04, 0.38, s)), vec3(0.20, 0.85, 0.42), smoothstep(0.40, 0.80, s));
}

void fragment() {
	vec3 at = vec3(UV, layer);
	vec4 texel = texture(albedo_tex, at);
	vec3 orm = texture(orm_tex, at).rgb;
	NORMAL_MAP = texture(normal_tex, at).rgb;
	vec3 col = texel.rgb * sun_tone * vec3(1.08, 1.0, 0.90) * COLOR.r;
	col = mix(mix(vec3(dot(col, vec3(0.3, 0.55, 0.15))) * vec3(0.92, 1.0, 1.12), col, 0.42) * 0.72, col, outdoors * step(-0.3, world_normal.y)); // trong nhà và mặt dưới mái gỗ ngả tro, kẻo lửa bếp nhuộm cam cả vách
	col = nature_sooty(col, burnt * smoothstep(0.1, 0.7, burnt + texel.g * 0.5));
	float up = world_normal.y;
	float snow = step(1.0 - snow_cover * 0.8, smoothstep(0.1, 0.8, up)) * step(0.02, snow_cover) * outdoors;
	col = mix(col, vec3(0.60, 0.66, 0.74), snow * 0.92);
	float wet = (1.0 - snow) * wetness * outdoors * (0.5 + 0.5 * clamp(up, 0.0, 1.0));
	vec3 tint = support_tint(info.x);
	ALBEDO = mix(col * mix(1.0, 0.62, wet), tint * (0.25 + dot(col, vec3(0.5))), show_support * 0.24);
	ROUGHNESS = mix(orm.g, 0.30, wet);
	METALLIC = orm.b * 0.6;
	SPECULAR = 0.35;
	float pulse = 0.75 + 0.25 * sin(TIME * 1.2 + world_pos.x * 1.3 + world_pos.y * 2.0 + world_pos.z);
	EMISSION = rune_color * (1.0 - texel.a) * pulse * mix(0.22, 1.9, night_amount) + tint * show_support * 0.035;
	EMISSION += vec3(1.0, 0.66, 0.26) * info.y * (0.25 + texel.rgb);
}
