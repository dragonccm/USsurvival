shader_type spatial;
// Gai băng của Hrímnir: lòng xanh thẫm, cạnh rực; mọc bật lên rồi vỡ. CUSTOM0: gốc mảnh (xyz) và độ trễ (w), như vfx_frost.
render_mode cull_back, depth_prepass_alpha;

uniform sampler2D noise_tex : filter_nearest_mipmap, repeat_enable;
instance uniform float progress = 0.0; // 0..1 cả vòng đời

varying vec3 local;

void vertex() {
	float grow = clamp((progress - CUSTOM0.w * 0.12) / 0.07, 0.0, 1.0);
	grow = 1.0 - pow(1.0 - grow, 3.0);
	grow *= 1.0 + 0.18 * sin(grow * 3.14159); // vọt quá đà rồi lún lại
	local = VERTEX;
	VERTEX = CUSTOM0.xyz + (VERTEX - CUSTOM0.xyz) * vec3(mix(0.4, 1.0, grow), grow, mix(0.4, 1.0, grow));
	VERTEX.y -= smoothstep(0.75, 1.0, progress) * 0.45;
}

void fragment() {
	float n = texture(noise_tex, floor((local.xy + local.zz) * 26.0) / 26.0 * 0.6).r;
	if (n < (progress - 0.6) * 2.6) {
		discard;
	}
	float rim = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float up = clamp(local.y, 0.0, 1.0);
	float vein = step(0.60, n);
	ALBEDO = mix(mix(vec3(0.02, 0.12, 0.30), vec3(0.14, 0.46, 0.68), up), vec3(0.50, 0.82, 0.95), vein * 0.25);
	ROUGHNESS = 0.18;
	SPECULAR = 0.7;
	float flash = exp(-progress * 8.0);
	EMISSION = vec3(0.10, 0.48, 0.95) * (floor(rim * 5.0) / 5.0 * 0.45 + vein * 0.12 + up * 0.10 + flash * 0.5);
}
