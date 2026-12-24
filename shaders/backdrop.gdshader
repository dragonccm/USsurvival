shader_type spatial;
// Núi vịnh hẹp quanh đảo. Tự tính sáng và sương bằng đúng màu của shader trời, nên luôn tan vào chân trời
// phía sau ở mọi giờ. Đục hẳn để che shader trời vốn đắt; khi sương hoặc bão kéo tới thì rã dần theo điểm ảnh.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

global uniform vec3 aurora_glow;
global uniform float snow_cover;
global uniform float night_amount;

uniform vec3 zenith_color;
uniform vec3 horizon_color;
uniform vec3 glow_color;
uniform vec3 sun_dir;
uniform vec3 tree_light;     // nắng hoặc trăng
uniform vec3 tree_light_dir;
uniform vec3 tree_ambient;
uniform float haze = 0.0;    // 0 trời quang, 1 mù mịt
uniform sampler2D noise_tex : filter_nearest_mipmap, repeat_enable;

const vec3 FOREST = vec3(0.022, 0.075, 0.046);
const vec3 HEATH = vec3(0.085, 0.120, 0.040);
const vec3 ROCK = vec3(0.165, 0.160, 0.200);
const vec3 SNOW = vec3(0.56, 0.66, 0.84);

varying vec3 world_pos;
varying float slope;
varying float pine;  // 1 nếu là cây thông
varying vec3 light;
varying vec4 air;    // rgb = màu trời phía sau, a = lượng sương

// Giống hệt gradient() trong sky.gdshader.
vec3 sky_behind(vec3 d) {
	float h = max(d.y, 0.0);
	vec3 col = mix(horizon_color, zenith_color, 1.0 - pow(1.0 - h, 2.6));
	float toward = max(dot(d, sun_dir), 0.0);
	return col + glow_color * (pow(toward, 5.0) * 0.32 * exp(-h * 3.0) + pow(toward, 42.0) * 0.38);
}

// Pháp tuyến theo mặt phẳng nên sáng tính ở đỉnh là đủ.
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	slope = NORMAL.y;
	pine = COLOR.g;
	float lit = mix(max(dot(NORMAL, tree_light_dir), 0.0), 0.45, pine);
	light = tree_ambient * (0.45 + 0.40 * slope) + tree_light * lit * 1.2 + aurora_glow * 0.12;
	// Đêm có sương khối trên đảo, lớp gần phải mù hơn cả đồi trên đảo.
	float haze_here = mix(0.42 + 0.26 * night_amount, 0.58, COLOR.r) + 0.36 * exp(-max(world_pos.y, 0.0) / mix(16.0, 48.0, COLOR.r));
	air = vec4(sky_behind(normalize(world_pos - CAMERA_POSITION_WORLD)), mix(min(haze_here, 0.95), 1.0, haze * 0.75));
}

void fragment() {
	float gone = smoothstep(0.55, 1.0, haze);
	if (gone > fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))))) {
		discard;
	}
	vec4 coarse = texture(noise_tex, world_pos.xz * 0.0011);
	float rough = (coarse.r - 0.5) * 0.9 + (texture(noise_tex, world_pos.xz * 0.0043 + world_pos.y * 0.003).g - 0.5) * 0.7;
	float y = world_pos.y + rough * 70.0;
	vec3 col = mix(FOREST, HEATH, smoothstep(70.0, 125.0, y));
	col = mix(col, ROCK * (0.75 + 0.7 * coarse.b), max(smoothstep(115.0, 165.0, y), smoothstep(0.62, 0.48, slope) * smoothstep(25.0, 70.0, y)));
	// Tuyết nằm trên mặt thoải, vách dựng còn trơ đá nên núi có gân.
	float snow = smoothstep(150.0, 185.0, y + snow_cover * 110.0) * smoothstep(0.52, 0.70, slope + rough * 0.35);
	col = mix(col, SNOW, max(snow, smoothstep(280.0, 380.0, y) * 0.6));
	col = mix(col, FOREST * 0.8, pine);

	ALBEDO = mix(col * light, air.rgb, air.a);
}
