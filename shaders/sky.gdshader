shader_type sky;
// Bầu trời: gradient, sao, trăng, cực quang, mây và Yggdrasil (đã vẽ sẵn vào texture).
// Lượt cubemap phản chiếu chỉ dùng gradient nên cập nhật mỗi khung vẫn rẻ.

uniform vec3 zenith_color;
uniform vec3 horizon_color;
uniform vec3 glow_color;      // quầng quanh mặt trời, rực lúc bình minh/hoàng hôn
uniform vec3 sun_dir;
uniform vec3 sun_color;
uniform vec3 moon_dir;
uniform vec3 moon_color;
uniform vec3 cloud_light;
uniform vec3 cloud_dark;
uniform float night;
uniform float cloud_cover;
uniform float murk;           // 0 trong, 1 đặc sương: trời tan vào màu chân trời
uniform float aurora;
uniform float aurora_shift;   // 0 lục, 1 tím: đổi chậm, đồng bộ với ánh hắt xuống đất
uniform float crown = 0.0;    // 0 ngủ, 1 tán cây đã thức sau saga
uniform float flash;
uniform vec4 bolt;            // xyz hướng, w cường độ
uniform float sky_time;
uniform vec2 cloud_drift; // cuộn trong [0,1): chỉ nhân với số nguyên, nếu không mây sẽ nhảy lúc cuộn
uniform vec3 tree_forward;
uniform vec3 tree_light;      // màu nắng/trăng chiếu lên cây
uniform vec3 tree_light_dir;
uniform vec3 tree_ambient;
uniform vec3 rune_color : source_color = vec3(0.30, 0.85, 1.0);
uniform sampler2D noise_tex : filter_nearest_mipmap, repeat_enable;
uniform sampler2D smooth_noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D tree_a : filter_nearest_mipmap, repeat_disable; // rg pháp tuyến, b sáng tối, a phủ
uniform sampler2D tree_b : filter_nearest_mipmap, repeat_disable; // r lá, g độ gần, a rune

// Khớp với gen_yggdrasil.py
const float TREE_LEFT = 95.0;
const float TREE_DOWN = 42.0;
const float TREE_UP = 95.0;
const float TREE_ELEVATION = 0.6981317;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

vec3 gradient(vec3 d) {
	float h = max(d.y, 0.0);
	vec3 col = mix(horizon_color, zenith_color, 1.0 - pow(1.0 - h, 2.6));
	float toward = max(dot(d, sun_dir), 0.0);
	// Quầng nắng dẹt theo chân trời.
	col += glow_color * (pow(toward, 5.0) * 0.32 * exp(-h * 3.0) + pow(toward, 42.0) * 0.38);
	return col;
}

vec3 stars(vec3 d) {
	// Lưới trên mặt cầu lập phương: sao là chấm pixel, không méo ở thiên đỉnh.
	vec3 a = abs(d);
	vec2 p = a.x > a.y && a.x > a.z ? d.yz / a.x : (a.y > a.z ? d.xz / a.y : d.xy / a.z);
	float face = a.x > a.y && a.x > a.z ? 1.0 : (a.y > a.z ? 2.0 : 3.0);
	vec3 col = vec3(0.0);
	for (int i = 0; i < 2; i++) {
		float cells = i == 0 ? 70.0 : 150.0;
		vec2 g = p * cells + face * 37.0;
		vec2 id = floor(g);
		float r = hash21(id + float(i) * 91.0);
		if (r > 0.86) {
			vec2 c = vec2(hash21(id + 3.1), hash21(id + 7.7)) * 0.6 + 0.2;
			vec2 q = abs(fract(g) - c);
			float size = (i == 0 ? 0.045 : 0.07) * (0.6 + 1.2 * hash21(id + 5.0));
			float blink = 0.7 + 0.3 * sin(sky_time * (1.0 + r * 3.0) + r * 90.0);
			float mag = pow((r - 0.86) / 0.14, 5.0) * 5.0 + 0.35;
			col += step(max(q.x, q.y), size) * mag * blink * mix(vec3(0.7, 0.85, 1.0), vec3(1.0, 0.86, 0.7), hash21(id + 9.0));
		}
	}
	// Dải Ngân Hà mờ.
	float band = exp(-pow(dot(d, normalize(vec3(0.62, 0.35, -0.55))) * 3.2, 2.0));
	float dust = texture(smooth_noise, d.xz * 0.35 + d.y * 0.2).r;
	col += vec3(0.10, 0.12, 0.20) * band * dust * dust * 0.8;
	return col;
}

vec3 moon(vec3 d, inout float cover) {
	float c = dot(d, moon_dir);
	vec3 col = moon_color * (pow(max(c, 0.0), 700.0) * 0.40 + pow(max(c, 0.0), 40.0) * 0.07);
	const float R = 0.042;
	if (c > 0.99) {
		vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), moon_dir));
		vec2 p = vec2(dot(d, right), dot(d, cross(moon_dir, right))) / R;
		if (dot(p, p) < 1.0) {
			vec2 px = floor(p * 24.0 + 0.5) / 24.0;
			float sea = texture(noise_tex, px * 0.055 + 0.31).r;
			float pit = texture(noise_tex, px * 0.16 + 0.7).a;
			vec3 n = vec3(px, sqrt(max(1.0 - dot(px, px), 0.0)));
			float lit = smoothstep(-0.05, 0.45, dot(n, normalize(vec3(-0.45, 0.25, 0.85))));
			col += moon_color * lit * (0.55 + 0.75 * smoothstep(0.3, 0.6, sea)) * (0.80 + 0.25 * pit) * 2.6;
			cover = 1.0;
		}
	}
	return col;
}

vec3 aurora_light(vec3 d, vec2 frag) {
	if (d.y < 0.03) {
		return vec3(0.0);
	}
	vec3 col = vec3(0.0);
	float start = hash21(floor(frag));
	for (int i = 0; i < 15; i++) {
		float t = (float(i) + start) / 15.0;
		vec2 p = d.xz / (d.y + 0.16) * (1.0 + t * 0.42);
		float bend = texture(smooth_noise, p * 0.021 + vec2(sky_time * 0.0011, 0.0)).r;
		float line = texture(smooth_noise, vec2(p.x * 0.030 + bend * 0.55, p.y * 0.055 + bend * 0.9 - sky_time * 0.0016)).r;
		float curtain = pow(clamp(1.0 - abs(line - 0.52) * 9.0, 0.0, 1.0), 2.0);
		float ray = 0.55 + 0.45 * texture(smooth_noise, vec2(p.x * 0.33 + bend * 2.0, sky_time * 0.004)).g;
		vec3 tone = mix(mix(vec3(0.10, 0.90, 0.45), vec3(0.14, 0.62, 0.85), aurora_shift), mix(vec3(0.34, 0.20, 0.85), vec3(0.85, 0.20, 0.70), aurora_shift), smoothstep(0.10, 0.85, t));
		col += tone * curtain * ray * exp(-t * 2.2) * smoothstep(0.0, 0.12, t);
	}
	return col * 0.26 * smoothstep(0.04, 0.30, d.y);
}

// Mật độ mây: nhiễu lấy mẫu nearest rồi chia nấc nên mép mây có khối pixel.
float cloud_field(vec2 p) {
	float base = texture(smooth_noise, p * 0.050 + cloud_drift).r * 0.68;
	base += texture(smooth_noise, p * 0.17 + cloud_drift * 2.0).r * 0.22;
	base += texture(noise_tex, p * 0.55 + cloud_drift * 4.0).g * 0.10;
	return base;
}

vec4 clouds(vec3 d) {
	if (d.y < 0.005) {
		return vec4(0.0);
	}
	vec2 p = d.xz / (d.y + 0.10) * 1.35;
	float lo = mix(0.70, 0.17, cloud_cover);
	float f = cloud_field(p);
	float a = smoothstep(lo, lo + 0.17, f);
	if (a <= 0.0) {
		return vec4(0.0);
	}
	a = floor(a * 6.0 + 0.5) / 6.0;
	vec2 to_sun = tree_light_dir.xz / (abs(tree_light_dir.y) + 0.35);
	float shade = clamp((cloud_field(p + to_sun * 0.42) - f) * 3.0 + 0.5, 0.0, 1.0);
	float thick = smoothstep(lo + 0.08, lo + 0.42, f);
	float lit = clamp(1.0 - shade * 0.75 - thick * 0.45, 0.0, 1.0);
	lit = floor(lit * 7.0 + 0.5) / 7.0;
	vec3 col = mix(cloud_dark, cloud_light, lit);
	float toward = max(dot(d, sun_dir), 0.0);
	col += sun_color * pow(toward, 14.0) * (1.0 - thick) * 0.35; // viền bạc
	return vec4(col, a * smoothstep(0.01, 0.16, d.y) * mix(0.88, 0.97, cloud_cover));
}

// Trả về màu cây và độ hiện (đã tính sương xa).
vec4 yggdrasil(vec3 d, vec3 air) {
	vec3 right = vec3(-tree_forward.z, 0.0, tree_forward.x);
	float ce = cos(TREE_ELEVATION);
	float se = sin(TREE_ELEVATION);
	vec3 axis = tree_forward * ce + vec3(0.0, se, 0.0);
	vec3 up = -tree_forward * se + vec3(0.0, ce, 0.0);
	vec3 q = vec3(dot(d, right), dot(d, up), dot(d, axis));
	float ang = degrees(acos(clamp(q.z, -1.0, 1.0)));
	vec2 e = q.xy / max(length(q.xy), 1e-5) * ang;
	vec2 uv = vec2((TREE_LEFT + e.x) / (TREE_LEFT * 2.0), (TREE_UP - e.y) / (TREE_UP + TREE_DOWN));
	if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
		return vec4(0.0);
	}
	// Kích thước mip lấy từ góc nhìn: uv gãy ở rìa nên không dùng đạo hàm tự động.
	vec2 px = fwidth(e) * 16.2;
	float lod = clamp(log2(max(max(px.x, px.y), 1.0)), 0.0, 5.0);
	vec4 a = textureLod(tree_a, uv, lod);
	if (a.a < 0.02) {
		return vec4(0.0);
	}
	vec4 b = textureLod(tree_b, uv, lod);
	vec2 n2 = a.rg * 2.0 - 1.0;
	vec3 n = normalize(right * n2.x + up * n2.y - axis * sqrt(max(1.0 - dot(n2, n2), 0.04)));

	float leaf = b.r;
	vec3 base = mix(vec3(0.27, 0.185, 0.130), vec3(0.125, 0.285, 0.022), leaf) * (0.25 + a.b * 1.25);
	float ndl = dot(n, tree_light_dir);
	float direct = mix(max(ndl, 0.0), clamp(ndl * 0.6 + 0.4, 0.0, 1.0), leaf);
	// Ngược sáng: lá trong mờ và viền thân bắt nắng.
	float back = pow(max(dot(d, tree_light_dir), 0.0), 6.0);
	vec3 col = base * (tree_ambient * (0.75 + 0.35 * n.y) + tree_light * direct);
	col += tree_light * vec3(0.75, 0.62, 0.12) * leaf * a.b * (0.12 + back * 0.40);
	col += tree_light * (1.0 - leaf) * smoothstep(0.55, 0.95, length(n2)) * back * 0.10;

	// Khí quyển: thân ở chân trời chìm hẳn vào không khí, cành trên đầu rõ dần.
	float near = b.g;
	float air_path = mix(0.34, 0.05, smoothstep(0.0, 0.85, near));
	air_path *= 1.0 - 0.45 * leaf;
	col += vec3(0.125, 0.15, 0.0) * leaf * a.b * (1.0 - night) * dot(tree_light, vec3(0.30)); // tán lá ngậm nắng vàng
	air_path = mix(air_path, 0.97, exp(-max(d.y, 0.0) * 13.0));
	col = mix(col, air, air_path);

	float flow = 0.55 + 0.45 * sin(d.y * 26.0 - sky_time * 0.55 + near * 9.0);
	float vein = b.a * mix(0.80, 1.0, night * night) * (0.35 + 0.65 * flow) * mix(1.0, 0.15, exp(-max(d.y, 0.0) * 13.0));
	// Ban ngày nhựa cây ánh vàng, về đêm thành lam ngọc; lá lấp lánh từng đốm nhỏ.
	vec3 sap = mix(vec3(1.0, 0.80, 0.36), rune_color, night);
	vec2 cell = floor(uv * vec2(760.0, 548.0));
	float r = hash21(cell);
	float twinkle = step(0.90, r) * pow(0.5 + 0.5 * sin(sky_time * (0.5 + r) + r * 170.0), 3.0);
	col += mix(vec3(0.95, 0.85, 0.30), vec3(0.25, 0.95, 0.75), night) * twinkle * leaf * a.a * (0.15 + a.b) * 0.5 * (1.0 - air_path) * (1.0 - 0.8 * smoothstep(0.5, 1.0, cloud_cover));
	col += sap * vein * (1.0 + crown * 1.5) * (1.0 - smoothstep(0.5, 1.0, cloud_cover) * 0.6);
	if (crown > 0.0) {
		// Từng chùm lá lần lượt rực lên như than được thổi, ngày vàng, đêm ngả ngọc.
		float breath = 0.55 + 0.45 * sin(sky_time * 0.35 + uv.x * 21.0 + uv.y * 13.0);
		vec3 bloom = mix(vec3(1.0, 0.78, 0.26), mix(vec3(1.0, 0.70, 0.28), vec3(0.25, 1.0, 0.72), smoothstep(0.25, 0.75, uv.y + 0.25 * sin(uv.x * 17.0))), night);
		col += bloom * leaf * a.a * (0.10 + a.b * a.b * 1.1) * breath * crown * mix(0.30, 0.42, night) * (1.0 - air_path);
		col += bloom * step(0.965, r) * leaf * a.a * (0.6 + 0.4 * sin(sky_time * 2.0 + r * 900.0)) * crown * 0.9;
	}
	return vec4(col, a.a);
}

// Mây thấp vắt ngang thân cây, cho mắt biết cây to cỡ nào.
float trunk_mist(vec3 d) {
	float az = atan(dot(d, vec3(-tree_forward.z, 0.0, tree_forward.x)), dot(d, tree_forward));
	vec2 p = vec2(az * 0.55, d.y * 2.6);
	float n = texture(noise_tex, p * vec2(0.32, 0.9) + vec2(sky_time * 0.0007, 0.0)).r * 0.7
			+ texture(noise_tex, p * vec2(1.1, 2.9) + vec2(sky_time * 0.0013, 0.2)).r * 0.3;
	float band = exp(-pow((d.y - 0.15) * 11.0, 2.0)) * 0.9 + exp(-pow((d.y - 0.36) * 9.0, 2.0)) * 0.22 + exp(-max(d.y, 0.0) * 16.0);
	float a = smoothstep(0.44, 0.68, n) * band;
	return floor(a * 6.0 + 0.5) / 6.0 * exp(-az * az * 0.5);
}

float lightning_bolt(vec3 d) {
	vec3 right = normalize(cross(bolt.xyz, vec3(0.0, 1.0, 0.0)));
	if (dot(d, bolt.xyz) < 0.5 || d.y < 0.0) {
		return 0.0;
	}
	float x = dot(d, right);
	float path = (texture(noise_tex, vec2(d.y * 0.45, bolt.x)).r - 0.5) * 0.30 + (texture(noise_tex, vec2(d.y * 1.9, bolt.z)).r - 0.5) * 0.06;
	float w = abs(x - path * (0.6 - d.y));
	return (smoothstep(0.0035, 0.0010, w) + exp(-w * 60.0) * 0.18) * smoothstep(0.55, 0.40, d.y);
}

void sky() {
	vec3 d = EYEDIR;
	vec3 air = gradient(d);
	if (AT_CUBEMAP_PASS) {
		vec3 ground = horizon_color * 0.35;
		vec3 c = mix(air, mix(cloud_dark, cloud_light, 0.55), cloud_cover * 0.75 * smoothstep(0.0, 0.3, d.y));
		COLOR = mix(ground, c, smoothstep(-0.55, -0.06, d.y)) + cloud_light * flash * 1.5;
	} else {
		vec3 col = air;
		float clear_sky = (1.0 - murk) * (1.0 - smoothstep(0.65, 1.0, cloud_cover));
		vec4 tree = yggdrasil(d, air);
		// Mây dày và sương nuốt bớt cây nhưng luôn chừa lại bóng của nó.
		tree.a *= 1.0 - smoothstep(0.5, 1.0, cloud_cover) * 0.40 - murk * 0.35;
		// Chỗ cây che kín thì khỏi tính cực quang, sao và mây phía sau (cây chiếm gần nửa bầu trời).
		bool hidden = tree.a > 0.97;
		float moon_cover = 0.0;
		if (!hidden && night > 0.01 && d.y > -0.02) {
			vec3 m = moon(d, moon_cover);
			vec3 st = stars(d) * smoothstep(0.0, 0.25, d.y) * night;
			col += st * (1.0 - moon_cover) * clear_sky;
			if (aurora > 0.01) {
				col += aurora_light(d, FRAGCOORD.xy) * aurora * night;
			}
			col += m * clear_sky;
		}
		float s = dot(d, sun_dir);
		col += sun_color * (smoothstep(0.99955, 0.99975, s) * 14.0 + pow(max(s, 0.0), 1400.0) * 1.2) * clear_sky;

		vec4 c = hidden ? vec4(0.0) : clouds(d);
		col = mix(col, c.rgb, c.a);

		if (crown > 0.0) { // quầng sáng sau tán cây
			float halo = max(dot(d, normalize(tree_forward * 0.62 + vec3(0.0, 0.78, 0.0))), 0.0);
			col += mix(vec3(1.0, 0.80, 0.42), vec3(0.35, 0.95, 0.75), night * 0.75) * (pow(halo, 5.0) * 0.16 + pow(halo, 26.0) * 0.14) * crown * mix(0.55, 1.0, night) * clear_sky;
		}
		col = mix(col, tree.rgb, clamp(tree.a, 0.0, 1.0));
		vec3 mist = mix(cloud_dark, cloud_light, 0.72);
		col = mix(col, mix(mist, air, 0.45), clamp(trunk_mist(d) * 0.75, 0.0, 0.9));

		float haze = murk * mix(0.55, 1.0, exp(-max(d.y, 0.0) * 3.0));
		col = mix(col, horizon_color, haze);
		col = mix(col, horizon_color, exp(-max(d.y, 0.0) * 42.0) * 0.8);
		col += (cloud_light + 0.05) * flash * (0.5 + c.a) + vec3(0.75, 0.85, 1.0) * lightning_bolt(d) * bolt.w * 9.0;
		COLOR = col;
	}
}
