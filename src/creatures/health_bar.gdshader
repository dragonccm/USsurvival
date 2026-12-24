shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// Thanh máu trên đầu: khung sắt viền vàng cũ như HUD, thoi choáng ở giữa phía dưới.

uniform vec3 iron : source_color;
uniform vec3 gold : source_color;
uniform vec3 gold_dark : source_color;
uniform vec3 bone : source_color;
uniform vec3 blood : source_color;
instance uniform float health = 1.0;
instance uniform float lag = 1.0;
instance uniform float stagger = 0.0;
instance uniform float opacity = 0.0;

const vec2 SIZE = vec2(100.0, 24.0);

void vertex() {
	// Quay về camera; càng xa càng phóng nhẹ để vẫn đọc được.
	vec3 center = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float grow = clamp(length(center) / 7.0, 0.75, 2.2);
	POSITION = PROJECTION_MATRIX * vec4(center + vec3(VERTEX.xy * grow, 0.0), 1.0);
}

float box(vec2 p, vec2 half_size) {
	vec2 d = abs(p) - half_size;
	return max(d.x, d.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * SIZE;
	vec2 b = p + vec2(0.0, 5.0);
	float bar = box(b, vec2(46.0, 4.5));
	vec4 col = vec4(iron * 0.4, 0.0);
	if (bar < 0.0) {
		col = vec4(bar > -1.4 ? gold_dark : iron, 0.92);
		float along = (b.x + 44.6) / 89.2;
		if (bar < -1.4) {
			if (along < health) {
				col.rgb = blood * mix(1.35, 0.75, (b.y + 3.1) / 6.2);
			} else if (along < lag) {
				col.rgb = bone * 0.75;
			}
		}
	}
	vec2 q = p - vec2(0.0, 4.0);
	float pip = abs(q.x) + abs(q.y);
	if (pip < 7.0) {
		bool full = stagger >= 1.0;
		col = vec4(pip > 5.2 ? gold : iron * 0.7, 0.95);
		if (pip <= 5.2 && (5.2 - q.y) / 10.4 < stagger) {
			col.rgb = full ? mix(gold, bone, 0.5 + 0.5 * sin(TIME * 14.0)) : gold;
		}
	}
	ALBEDO = col.rgb;
	ALPHA = col.a * opacity;
}
