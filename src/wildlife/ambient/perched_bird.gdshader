shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// Chim nhỏ dưới đất: INSTANCE_CUSTOM.x = độ xoè cánh (0 xếp lại), y = pha.

uniform float beat = 26.0;

varying vec3 tint;

void vertex() {
	float open = INSTANCE_CUSTOM.x;
	float reach = UV.x;
	float span = abs(VERTEX.x);
	VERTEX.y += span * open * 0.95 * sin(TIME * beat + INSTANCE_CUSTOM.y * TAU);
	// Xếp cánh: ép sát thân và kéo về phía đuôi.
	float fold = (1.0 - open) * reach;
	VERTEX.z += span * fold * 0.75;
	VERTEX.x *= 1.0 - fold * 0.86;
	VERTEX.y -= span * fold * 0.05;
	tint = COLOR.rgb;
}

void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 0.8;
}
