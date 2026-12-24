#include "res://shaders/scatter_common.gdshaderinc"
#include "res://shaders/aurora_ground.gdshaderinc"
#include "res://shaders/sun_patches.gdshaderinc"
#include "res://shaders/nature_bend.gdshaderinc"
#ifdef DISSOLVE
#include "res://shaders/dissolve.gdshaderinc"
#endif
global uniform float night_amount;
global uniform vec3 hero_at;

uniform sampler2D albedo_tex : source_color, filter_nearest_mipmap, repeat_disable;
uniform float ground_tint : hint_range(0.0, 1.0) = 0.0; // hoà màu gốc cỏ với đất
uniform float up_normal : hint_range(0.0, 1.0) = 0.3;
uniform float translucency = 0.52;
uniform vec3 color_gain = vec3(1.0);
uniform sampler2D emission_tex : source_color, hint_default_black, filter_nearest_mipmap, repeat_disable;
uniform float emission_energy = 0.0; // hoa phát sáng; mạnh lên về đêm

global uniform float snow_cover;

varying vec4 tint;
varying vec3 sun_tone;
varying float eye_gap;
varying vec3 spot;
varying flat vec3 eye;
varying float sway;
varying float burnt; // cháy sém, xem nature_bend
varying vec3 aurora; // tính theo khóm, không theo điểm ảnh: cỏ chồng lớp nhiều

void vertex() {
	sway = COLOR.r;
	tint = INSTANCE_CUSTOM;
#ifdef DISSOLVE
	model_pos = VERTEX;
	fate = INSTANCE_CUSTOM.xy;
#endif
	float s = instance_scale(MODEL_MATRIX, MAIN_CAM_INV_VIEW_MATRIX);
	vec4 marks = nature_marks(MODEL_MATRIX[3].xz);
	burnt = nature_char(marks, VERTEX.y * length(MODEL_MATRIX[1].xyz));
	s *= nature_size(marks, ground_tint > 0.5);
	VERTEX = VERTEX * s + (wind_offset(MODEL_MATRIX, VERTEX, sway, TIME) + nature_lean(MODEL_MATRIX, VERTEX, sway)) * s;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), up_normal));
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	spot = at;
	eye = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	eye_gap = distance(at, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	sun_tone = sun_patch(at.xz, TIME, wetness, night_amount);
	aurora = aurora_on_ground(vec3(0.4 + 0.6 * up_normal), MODEL_MATRIX[3].xz, TIME);
}

void fragment() {
	// Lá sát máy ảnh rã dần để không che kín nhân vật; bóng của nó vẫn còn.
	float veil = mix(4.8, 2.6, smoothstep(0.12, 0.42, length(VERTEX.xy) / max(-VERTEX.z, 0.01))); // giữa màn hình là chỗ nhân vật đứng
	float keep = smoothstep(veil * 0.55, veil, eye_gap);
	if (eye_gap < 9.0) { // xa hơn camera lùi hết cỡ thì khỏi tính
		// Lá nằm giữa mắt và nhân vật, hoặc trùm lên người, cũng rã.
		vec3 sight = hero_at - eye;
		float along = clamp(dot(spot - eye, sight) / max(dot(sight, sight), 0.01), 0.0, 1.0);
		float low = ground_tint > 0.5 ? smoothstep(0.35, 0.6, hero_at.y - spot.y) : 0.0; // cỏ dưới chân thì giữ
		keep = min(keep, low + 0.10 + smoothstep(0.55, 1.15, distance(spot, eye + sight * along)));
	}
	if (!IN_SHADOW_PASS && keep < fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))))) {
		discard;
	}
#ifdef DISSOLVE
	if (dissolved(model_pos, fate.x)) {
		discard;
	}
#endif
	vec4 tex = texture(albedo_tex, UV);
	// Mip làm loãng alpha; bù lại để tán cây xa không bị trọc.
	float lod = max(textureQueryLod(albedo_tex, UV).y, 0.0);
	ALPHA = tex.a * (1.0 + lod * 0.28);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	vec3 col = tex.rgb * color_gain;
	float lum = dot(col, vec3(0.3, 0.59, 0.11));
	vec3 grounded = tint.rgb * (lum * 3.3 + 0.12);
	col = mix(col * (0.80 + 0.40 * tint.a), grounded * (0.85 + 0.3 * tint.a), ground_tint);
	// Gốc tối hơn ngọn: thay cho AO giữa các khóm.
	// Tán cây: trong tối ngoài sáng, mép lá ngả vàng.
	col *= mix(mix(vec3(0.52, 0.68, 0.80), vec3(1.12, 1.08, 0.94), sway), vec3(0.40 + 0.80 * sway), ground_tint) * sun_tone;
	// Tuyết bám đầu lá.
	col = mix(col, vec3(0.62, 0.68, 0.76), snow_cover * smoothstep(0.05, 0.6, sway * 0.7 + lum) * 0.85);
	col = nature_sooty(col, burnt);
	ALBEDO = col * mix(1.0, 0.72, wetness);
	BACKLIGHT = col * translucency * vec3(1.05, 1.0, 0.42); // nắng xuyên lá ngả vàng
	EMISSION = ALBEDO * aurora;
	if (emission_energy > 0.0) {
		float pulse = 0.75 + 0.25 * sin(TIME * 0.9 + tint.a * 40.0);
		EMISSION += texture(emission_tex, UV).rgb * emission_energy * pulse * mix(0.12, 1.0, night_amount);
	}
	ROUGHNESS = mix(0.9, 0.45, wetness);
	SPECULAR = 0.25 * (1.0 - 0.7 * wetness);
	// Engine đã lật pháp tuyến mặt sau; với cỏ ta muốn cả hai mặt cùng hứng sáng từ trên.
	NORMAL = FRONT_FACING ? NORMAL : normalize(mix(NORMAL, -NORMAL, 0.5 + 0.5 * up_normal));
#ifdef DISSOLVE
	EMISSION += dissolve_rim(model_pos, fate.x);
#endif
}
