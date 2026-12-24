// Vỏ cây, đá, tàn tích: đặc, có normal map, rêu mặt trên, sẫm khi ướt, rune phát sáng về đêm.
#include "res://shaders/scatter_common.gdshaderinc"
#include "res://shaders/sun_patches.gdshaderinc"
#include "res://shaders/nature_bend.gdshaderinc"
#ifdef DISSOLVE
#include "res://shaders/dissolve.gdshaderinc"
#endif
global uniform float night_amount;

uniform sampler2D albedo_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_nearest_mipmap, repeat_enable;
uniform sampler2D emission_tex : source_color, hint_default_black, filter_nearest_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_nearest_mipmap, repeat_enable;
uniform float moss = 0.0;
uniform vec3 moss_color : source_color = vec3(0.17, 0.27, 0.10);
global uniform float snow_cover;
uniform float open_sky = 1.0; // 0 = đồ trong nhà, không bám tuyết
uniform float emission_energy = 0.0;

varying vec3 world_pos;
varying vec3 world_normal;
varying vec3 sun_tone;
varying float burnt; // cháy sém, xem nature_bend

void vertex() {
#ifdef DISSOLVE
	model_pos = VERTEX;
	fate = INSTANCE_CUSTOM.xy;
#endif
	float s = instance_scale(MODEL_MATRIX, MAIN_CAM_INV_VIEW_MATRIX);
	VERTEX = VERTEX * s + wind_offset(MODEL_MATRIX, VERTEX, 0.0, TIME) * s;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	sun_tone = sun_patch(world_pos.xz, TIME, wetness, night_amount);
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	burnt = nature_char(nature_marks(world_pos.xz), world_pos.y - MODEL_MATRIX[3].y) * open_sky;
}

void fragment() {
	vec3 col = texture(albedo_tex, UV).rgb;
	float rough = texture(orm_tex, UV).g;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	if (moss > 0.0) {
		vec2 p = world_pos.xz + world_pos.y * 0.7;
		float n = texture(noise_tex, p * 0.13).r * 0.6 + texture(noise_tex, p * 0.31).g * 0.4;
		float m = step(1.0 - moss, smoothstep(0.0, 0.9, world_normal.y) * 0.55 + n * 0.55);
		col = mix(col, moss_color * (0.55 + n), m * 0.85);
		rough = mix(rough, 0.95, m);
	}
	col *= sun_tone * vec3(1.08, 1.0, 0.88); // ấm hơn một chút, kẻo đá trong râm xanh như mực
	col = nature_sooty(col, burnt);
	float snow = step(1.0 - snow_cover * 0.8, smoothstep(0.1, 0.8, world_normal.y));
	snow *= step(0.02, snow_cover) * open_sky;
	col = mix(col, vec3(0.60, 0.66, 0.74), snow * 0.92);
	float wet = (1.0 - snow) * wetness * (0.5 + 0.5 * clamp(world_normal.y, 0.0, 1.0));
	ALBEDO = col * mix(1.0, 0.58, wet);
	ROUGHNESS = mix(rough, 0.28, wet);
	SPECULAR = 0.4;
	float pulse = 0.78 + 0.22 * sin(TIME * 1.1 + world_pos.x + world_pos.y * 1.6);
	EMISSION = texture(emission_tex, UV).rgb * emission_energy * pulse * mix(0.35, 1.0, night_amount);
#ifdef DISSOLVE
	if (model_pos.y < fate.y || dissolved(model_pos, fate.x)) {
		discard;
	}
	EMISSION += dissolve_rim(model_pos, fate.x);
#endif
}
