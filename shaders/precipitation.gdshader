shader_type spatial;
// Hạt mưa (vệt dọc theo vận tốc) và bông tuyết (chấm vuông quay mặt về camera).
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform float flake = 0.0;
uniform vec3 light = vec3(0.6);

void vertex() {
	mat4 cam = INV_VIEW_MATRIX;
	vec3 at = MODEL_MATRIX[3].xyz;
	if (flake > 0.5) {
		float s = length(MODEL_MATRIX[0].xyz);
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(cam[0].xyz * s, 0.0), vec4(cam[1].xyz * s, 0.0), vec4(cam[2].xyz * s, 0.0), vec4(at, 1.0));
	} else {
		vec3 along = normalize(MODEL_MATRIX[1].xyz);
		vec3 side = normalize(cross(along, cam[3].xyz - at));
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(side, 0.0), vec4(along, 0.0), vec4(cross(side, along), 0.0), vec4(at, 1.0));
	}
}

void fragment() {
	float near = smoothstep(0.6, 2.5, -VERTEX.z);
	ALBEDO = light;
	float streak = sin(UV.y * PI) * 0.34;
	ALPHA = (flake > 0.5 ? step(abs(UV.x - 0.5) + abs(UV.y - 0.5), 0.45) * 0.85 : streak) * near;
}
