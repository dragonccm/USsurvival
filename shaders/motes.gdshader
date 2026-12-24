shader_type spatial;
// Đốm sáng trong không khí: phấn hoa, đom đóm, tàn rune (chấm + quầng) và lá Yggdrasil rơi.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;

uniform vec3 glow = vec3(1.0);
uniform float halo : hint_range(0.0, 1.0) = 0.4; // độ rực của quầng quanh chấm
uniform float blink = 0.0;                       // 0 sáng đều, 1 chớp tắt như đom đóm
uniform float leaf = 0.0;                        // 1 = hình lá, tự xoay khi rơi

varying float light;

void vertex() {
	float r = fract(float(INSTANCE_ID) * 0.61803);
	float size = length(MODEL_MATRIX[0].xyz);
	mat4 cam = INV_VIEW_MATRIX;
	vec3 right = cam[0].xyz;
	vec3 up = cam[1].xyz;
	if (leaf > 0.5) {
		float roll = TIME * (0.8 + r) + r * 40.0;
		vec3 x = right * cos(roll) + up * sin(roll);
		up = up * cos(roll) - right * sin(roll);
		right = x * (0.25 + 0.75 * abs(sin(TIME * (1.3 + r) + r * 17.0))); // lật mặt
	}
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right * size, 0.0), vec4(up * size, 0.0), vec4(cam[2].xyz * size, 0.0), MODEL_MATRIX[3]);
	float wink = pow(0.5 + 0.5 * sin(TIME * (1.1 + 1.6 * r) + r * 60.0), 2.0);
	light = COLOR.a * mix(1.0, wink, blink);
}

void fragment() {
	vec2 p = (floor(UV * 24.0) + 0.5) / 24.0 * 2.0 - 1.0; // giữ khối pixel
	float shape;
	if (leaf > 0.5) {
		float edge = 0.42 * (1.0 - p.y * p.y);
		shape = step(abs(p.x), edge) * (0.55 + 0.45 * step(0.09, abs(p.x)));
	} else {
		float d = length(p);
		shape = step(d, 0.17) + pow(max(1.0 - d, 0.0), 2.5) * halo;
	}
	ALBEDO = glow * shape * light * smoothstep(1.0, 4.5, -VERTEX.z);
}
