shader_type spatial;
// Đất: 5 lớp texture 128 px, 32 texel/m. Mỗi texel chọn hẳn một lớp nên ranh giới rã theo pixel.
render_mode specular_schlick_ggx;
#include "aurora_ground.gdshaderinc"
#include "sun_patches.gdshaderinc"
#include "nature_ground.gdshaderinc"

global uniform float wetness;
global uniform float night_amount;

uniform sampler2DArray albedo_array : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2DArray normal_array : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 rock_color : source_color = vec3(0.36, 0.36, 0.38);
uniform vec3 shore_color : source_color = vec3(0.55, 0.50, 0.38);
uniform vec4 ruin = vec4(0.0); // xz tâm, bán kính nền đất trống
global uniform float snow_cover;
uniform float clip_radius = 0.0; // > 0: đảo thô ở xa nhường chỗ cho chunk trong bán kính này
uniform vec2 clip_center = vec2(0.0);

const float TILE = 0.4;      // 128 px trên 2.5 m
const float TEXELS = 51.2;   // texel mỗi mét
const float GRASS = 0.0;
const float FOREST = 1.0;
const float DIRT = 2.0;
const float SAND = 3.0;
const float ROCK = 4.0;

varying vec3 world_pos;
varying vec3 world_normal;
varying vec4 tint;
varying vec3 sun_tone;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = NORMAL; // chunk không xoay, không co giãn
	tint = COLOR;
	sun_tone = sun_patch(world_pos.xz, TIME, wetness, night_amount);
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	if (clip_radius > 0.0 && distance(world_pos.xz, clip_center) < clip_radius) {
		discard;
	}
	vec3 n = normalize(world_normal);
	vec2 uv = world_pos.xz * TILE;
	float texel_px = max(length(dFdx(world_pos.xz)), length(dFdy(world_pos.xz))) * TEXELS;
	float far = smoothstep(0.5, 2.5, texel_px);

	// Nhiễu ranh giới: mảng lớn + rã từng texel; ở xa bỏ phần từng texel để không nhấp nháy.
	vec4 broad = texture(noise_tex, world_pos.xz * 0.011);
	vec4 mid = texture(noise_tex, world_pos.xz * 0.071);
	vec2 cell = floor(world_pos.xz * TEXELS);
	float dither = mix(hash(cell) - 0.5, 0.0, far);
	float edge = (mid.r - 0.5) * 0.9 + (mid.g - 0.5) * 0.5 + dither * 0.55;

	float slope = 1.0 - n.y;
	float w_rock = smoothstep(0.26, 0.38, slope + edge * 0.12);
	float w_sand = 1.0 - smoothstep(1.5, 2.1, world_pos.y + edge * 1.5);
	float w_forest = smoothstep(0.42, 0.58, tint.a + edge * 0.6);
	float w_dirt = smoothstep(0.55, 0.65, broad.g * 0.35 + mid.g * 0.55 + slope * 0.55 + dither * 0.15);
	// Lối mòn: đường đồng mức của nhiễu lớn, uốn lượn qua chỗ bằng.
	float trail = smoothstep(0.022, 0.010, abs(broad.r - 0.52) + max(slope - 0.06, 0.0) + abs(edge) * 0.02);
	w_dirt = max(w_dirt, trail * 0.9);
	float ruin_d = distance(world_pos.xz, ruin.xy) / max(ruin.z, 1.0);
	w_dirt = max(w_dirt, smoothstep(0.4, 0.6, 1.25 - ruin_d + edge * 0.9));

	vec4 marks = nature_marks(world_pos.xz); // đào và cháy, xem nature_ground
	float dug = nature_dug(marks, edge);
	w_rock *= 1.0 - dug;

	float layer = GRASS;
	float sharp = 0.5;
	if (w_forest > sharp) layer = FOREST;
	if (w_dirt > sharp) layer = DIRT;
	if (w_sand > sharp) layer = SAND;

	vec4 ground = texture(albedo_array, vec3(uv, layer));
	vec4 ground_n = texture(normal_array, vec3(uv, layer));
	// Lặp gạch bị phá bằng cách trộn thêm mẫu phóng to 5.3 lần khi nhìn xa.
	vec3 wide = texture(albedo_array, vec3(uv * 0.19, layer)).rgb;
	vec3 col = mix(ground.rgb, wide, 0.25 + 0.35 * far);
	if (layer == GRASS) {
		col = col / vec3(0.27, 0.32, 0.13) * tint.rgb;
		// Rêu ngọc ở chỗ trũng nhiễu, cỏ cháy vàng ở chỗ cao.
		float dry = smoothstep(0.34, 0.68, mid.r * 0.45 + broad.g * 0.55);
		col *= mix(vec3(0.62, 0.80, 0.84), vec3(1.18, 1.05, 0.85), dry);
	} else if (layer == FOREST) {
		// Lá mục nâu đỏ sẫm, thảm rêu xanh thẫm loang lên trên.
		col *= mix(vec3(0.52, 0.46, 0.36), vec3(0.88, 0.66, 0.40), broad.g);
		float mossy = step(0.52, mid.r * 0.55 + broad.g * 0.35 + dither * 0.16 + 0.08);
		col = mix(col, tint.rgb * vec3(0.64, 0.92, 0.58) * (0.30 + 1.3 * ground.a), mossy * 0.85);
	} else if (layer == DIRT) {
		col *= vec3(0.52, 0.46, 0.40);
	} else if (layer == SAND) {
		col = col / vec3(0.55, 0.49, 0.37) * shore_color;
		// Cát sát mép nước luôn ướt.
		col *= mix(0.55, 1.0, smoothstep(0.15, 0.9, world_pos.y + (mid.r - 0.5) * 0.5));
	}
	float rough = ground_n.b;
	vec2 bump = ground_n.rg * 2.0 - 1.0;
	vec3 relief = vec3(bump.x, 0.0, -bump.y) * 0.8; // độ lệch cộng vào pháp tuyến hình học

	if (w_rock > 0.0) {
		// Hai mặt phẳng đứng là đủ: mặt ngang chỉ hiện ở chỗ dốc ít, nơi đất đã che.
		bool along_x = abs(n.x) > abs(n.z);
		vec2 side_uv = (along_x ? world_pos.zy : world_pos.xy) * TILE * vec2(0.8, -0.8);
		vec4 rk = texture(albedo_array, vec3(side_uv, ROCK));
		vec4 rk_n = texture(normal_array, vec3(side_uv, ROCK));
		vec3 rk_wide = texture(albedo_array, vec3(side_uv * 0.23, ROCK)).rgb;
		vec3 rc = mix(rk.rgb, rk_wide, 0.60 + 0.25 * far) / 0.37 * rock_color;
		// Đá trầm tích: từng tầng một màu, dưới mỗi gờ là khe tối, trên gờ hứng sáng và có rêu.
		float bed = world_pos.y * 0.62 + (broad.r - 0.5) * 2.0 + (mid.g - 0.5) * 0.30 + (rk.a - 0.5) * 0.22;
		float tier = fract(bed);
		float tone = hash(vec2(floor(bed), 7.0));
		rc *= mix(vec3(0.80, 0.84, 0.98), vec3(1.16, 1.04, 0.90), tone) * (0.80 + 0.45 * rk.a);
		rc *= mix(0.42, 1.0, smoothstep(0.0, 0.16, tier)) * (1.0 + 0.35 * smoothstep(0.80, 0.96, tier));
		float ledge = smoothstep(0.72, 0.95, tier) * 0.34 + mid.r * 0.55 + n.y * 0.35 + rk.a * 0.20;
		rc = mix(rc, tint.rgb * vec3(0.34, 0.46, 0.34) * (0.5 + rk.a), step(0.87, ledge) * 0.85);
		float pick = mix(step(0.5, w_rock + (rk.a - 0.5) * 0.5), w_rock, far);
		vec2 rb = rk_n.rg * 2.0 - 1.0;
		vec3 rock_relief = (along_x ? vec3(0.0, rb.y, rb.x) : vec3(rb.x, rb.y, 0.0)) * 0.75;
		col = mix(col, rc, pick);
		rough = mix(rough, rk_n.b, pick);
		relief = mix(relief, rock_relief, pick);
	}

	float burnt = 0.0;
	if (dug > 0.0) {
		vec4 soil = texture(albedo_array, vec3(uv, DIRT));
		col = mix(col, nature_soil(marks, soil, mid.rgb, n.y, dither), step(0.5, dug + dither * 0.4));
	}
	if (marks.g > 0.02) {
		burnt = nature_scorch(marks, mid.rgb, edge, col);
		rough = mix(rough, 0.95, burnt);
	}

	// Biến thiên màu diện rộng: phá lặp và cho cảm giác nắng loang.
	col *= (0.80 + 0.36 * broad.r) * sun_tone;
	// Dưới nước tối và ngả lam.
	col *= mix(vec3(1.0), vec3(0.45, 0.62, 0.62), smoothstep(0.0, -5.0, world_pos.y));

	// Tuyết phủ dần theo mặt ngửa, mép rã theo texel.
	float snow = step(1.0 - snow_cover * 1.15, smoothstep(0.55, 0.95, n.y) * 0.75 + edge * 0.45 + 0.12) * step(0.02, snow_cover);
	snow *= smoothstep(0.4, 1.2, world_pos.y);
	col = mix(col, vec3(0.60, 0.66, 0.74) * (0.85 + 0.3 * ground.a), snow);
	float puddle = wetness * 0.8 * smoothstep(0.72, 0.86, mid.r + n.y * 0.1) * smoothstep(0.96, 0.995, n.y);
	ALBEDO = col * mix(1.0, 0.55, wetness * 0.85 * (1.0 - snow));
	ROUGHNESS = mix(mix(rough, 0.55, wetness), 0.08, puddle);
	SPECULAR = mix(0.25, 0.32, wetness);
	EMISSION = aurora_on_ground(ALBEDO, world_pos.xz, TIME) + nature_embers(marks, vec2(hash(floor(world_pos.xz * 12.8)), hash(floor(world_pos.zx * 12.8) + 3.0)), mid.rgb, TIME);
	vec3 wn = normalize(n + relief * mix(1.0, 0.35, far) * (1.0 - puddle));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
