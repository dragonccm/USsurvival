shader_type spatial;
// Gungnir: ngọn giáo bằng ánh sáng vàng ròng, thân chạy vân rune, viền rực; và cột sáng quanh nó (halo = 1).
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha, fog_disabled;

global uniform float night_amount;
uniform sampler2D noise_tex : filter_nearest_mipmap, repeat_enable;
uniform sampler2D field : filter_linear, repeat_enable;
instance uniform vec4 tint = vec4(1.0, 0.66, 0.20, 1.0);
instance uniform float fade = 0.0;
instance uniform float halo = 0.0; // 1 = lớp vỏ quầng sáng

varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float light;
	vec3 col;
	if (halo > 0.5) {
		// Màn sáng: sợi dọc lao xuống, mép ngoài xanh trời, lòng vàng.
		float a = atan(local.x, local.z) / TAU;
		float h = clamp(local.y / 46.0 + 0.5, 0.0, 1.0);
		vec2 g = floor(vec2(a * 64.0, local.y * 3.0)) / vec2(64.0, 3.0);
		float strand = texture(field, vec2(g.x * 3.0, g.y * 0.035 + TIME * 1.1)).b;
		float broad = texture(field, vec2(g.x * 1.0, g.y * 0.010 + TIME * 0.5)).r;
		float face = 1.0 - rim;
		light = face * (0.20 + 0.75 * smoothstep(0.35, 0.85, strand) + 0.30 * smoothstep(0.6, 0.9, broad)) * mix(1.0, 0.25, h);
		light = floor(light * (1.0 - fade) * 8.0 + 0.4) / 8.0;
		col = mix(vec3(0.12, 0.30, 0.95), tint.rgb * tint.rgb * 1.5, smoothstep(0.15, 0.6, face * (0.5 + strand)));
	} else {
		float n = texture(noise_tex, floor(vec2(local.x + local.z, local.y * 0.35 - TIME * 1.4) * 20.0) / 20.0 * 0.6).r;
		if (n < fade * 1.1) {
			discard;
		}
		float vein = step(0.56, n);
		light = 1.0;
		col = mix(tint.rgb * tint.rgb * 1.5, tint.rgb * 1.7, vein) + vec3(0.9, 0.62, 0.25) * pow(max(1.0 - rim, 0.0), 3.0) * 0.45;
		col = mix(col, vec3(0.35, 0.60, 1.0) * 1.4, smoothstep(0.75, 1.0, rim) * 0.6);
		col += vec3(1.0, 0.5, 0.1) * smoothstep(0.25, 0.0, n - fade * 1.1) * step(0.01, fade); // mép tan rực lên
	}
	if (light < 0.05) {
		discard;
	}
	ALBEDO = col;
	PREMUL_ALPHA_FACTOR = light * tint.a;
	ALPHA = mix(0.85, light * mix(0.85, 0.35, night_amount), halo) * tint.a;
}
