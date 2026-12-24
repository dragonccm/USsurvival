shader_type spatial;
render_mode blend_add, depth_draw_opaque, cull_disabled, unshaded, fog_disabled;

uniform float speed = 0.0;
uniform float duration = 0.38;
uniform sampler2D Slash_Texture : source_color, repeat_disable, filter_linear;
uniform float intensity = 1.2;
uniform float emission_strength = 2.2;
uniform float flicker_speed = 9.0;
uniform float flicker_strength = 0.05;
uniform float fade_start = 0.62;
uniform float fade_end = 1.0;
uniform vec3 Bright_Color : source_color = vec3(0.72, 0.94, 1.0);
uniform vec3 Mid_Color : source_color = vec3(0.18, 0.62, 1.0);
uniform vec3 Dark_Color : source_color = vec3(0.015, 0.08, 0.2);
uniform float Gradient_Sharpness = 0.9;

void fragment() {
	float progress = clamp(speed / max(duration, 0.001), 0.0, 1.0);
	float fade = 1.0 - smoothstep(fade_start, fade_end, progress);
	float flicker = 1.0 + sin(TIME * flicker_speed) * flicker_strength;

	// The imported grayscale gradient masks the crescent across its width.
	float gradient_mask = texture(Slash_Texture, vec2(0.5, UV.y)).r;
	float radial_fade = smoothstep(0.0, 0.12, UV.y) * (1.0 - smoothstep(0.88, 1.0, UV.y));
	float tail_fade = smoothstep(0.0, 0.14, UV.x);
	float tip_fade = 1.0 - smoothstep(0.92, 1.0, UV.x);
	float mask = gradient_mask * radial_fade * tail_fade * tip_fade * fade;

	float color_progress = pow(UV.x, Gradient_Sharpness);
	vec3 slash_color = mix(
		mix(Bright_Color, Mid_Color, min(color_progress * 1.5, 1.0)),
		Dark_Color,
		smoothstep(0.5, 1.0, color_progress)
	);
	vec3 final_color = slash_color * intensity * flicker;
	ALBEDO = final_color;
	EMISSION = final_color * emission_strength;
	ALPHA = mask;
}
