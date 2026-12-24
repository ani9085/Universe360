shader_type spatial;
// 꼬마 행성의 땅. 세계마다 다른 무늬(style)를 셈으로 칠한다. 텍스처 파일은 쓰지 않는다.
render_mode diffuse_lambert_wrap, specular_schlick_ggx, cull_back;
#include "res://scenes/common/shaders/noise.gdshaderinc"

uniform int style = 0;
uniform vec3 color_a : source_color = vec3(0.5);
uniform vec3 color_b : source_color = vec3(0.6);
uniform vec3 color_c : source_color = vec3(0.4);
uniform vec3 color_d : source_color = vec3(0.7);
uniform int trail_style = 0;
uniform vec3 trail_color : source_color = vec3(0.6);
uniform vec4 trails[6];            // xy 방향, z 길이(m), w 너비(m)
uniform float radius = 160.0;
uniform float level = -100.0;      // 물 높이
uniform vec3 sun_way = vec3(0.0, 1.0, 0.0);
uniform float wet_shine = 0.0;
varying vec3 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	vec3 p = normalize(place);
	float high = length(place) - radius;
	float theta = acos(clamp(p.y, -1.0, 1.0));
	vec2 around = length(p.xz) > 0.0001 ? normalize(p.xz) : vec2(1.0, 0.0);
	vec2 flat_place = around * theta * radius;
	float broad = fbm(p * 7.0);
	float fine = fbm(p * 34.0);
	vec3 base = mix(color_a, color_b, smoothstep(0.49, 0.53, broad));
	float grain = noise(p * 260.0);
	float shine = 0.0;
	float glow = 0.0;

	if (style == 0) {
		base = mix(base, color_c, smoothstep(0.60, 0.63, fine) * 0.5);
		base *= 0.95 + 0.1 * noise(p * vec3(420.0, 160.0, 420.0));
	} else if (style == 1) {
		vec2 big = craters(p, 7.0, 0.55);
		vec2 small = craters(p, 21.0, 0.5);
		base = mix(base, color_c, big.x * 0.7 + small.x * 0.45);
		base = mix(base, color_d, clamp(big.y * 0.85 + small.y * 0.55, 0.0, 1.0));
	} else if (style == 2) {
		float wave = sin((flat_place.y * 0.9 + flat_place.x * 0.25 + broad * 60.0) * 0.16);
		base = mix(base, color_c, smoothstep(0.55, 0.95, wave) * 0.42);
		base = mix(base, color_d, smoothstep(0.72, 0.98, -wave) * 0.4);
		base *= 0.96 + 0.08 * sin((flat_place.y + fine * 9.0) * 2.2);
	} else if (style == 3) {
		vec2 cell = plates(p * 13.0 + fine * 0.25);
		base = mix(base, color_d, smoothstep(0.6, 0.64, cell.y) * 0.55);
		base = mix(color_c, base, smoothstep(0.02, 0.055, cell.x));
	} else if (style == 4) {
		float spot = fbm(p * 5.0 + 4.0);
		base = mix(base, color_c, smoothstep(0.55, 0.58, spot) * 0.8);
		base = mix(base, color_d, smoothstep(0.63, 0.65, spot) * 0.75);
		float ring_ = smoothstep(0.525, 0.54, spot) * smoothstep(0.56, 0.545, spot);
		base = mix(base, vec3(1.0, 0.97, 0.82), ring_ * 0.75);
		base *= 0.95 + 0.1 * grain;
	} else if (style == 5) {
		float lines = 0.0;
		float pale = 0.0;
		for (int i = 0; i < 15; i++) {
			float s = float(i);
			vec3 n = normalize(vec3(hash(vec3(s, 1.0, 2.0)) - 0.5, hash(vec3(s, 4.0, 3.0)) - 0.5, hash(vec3(s, 9.0, 5.0)) - 0.5));
			float off = (hash(vec3(s, 2.0, 7.0)) - 0.5) * 1.1;
			float d = abs(dot(p, n) - off + (fbm(p * 5.0 + s) - 0.5) * 0.10) * radius;
			float w = 0.7 + 1.5 * hash(vec3(s, 8.0, 1.0));
			lines = max(lines, smoothstep(w, w * 0.45, d) * (0.45 + 0.55 * hash(vec3(s, 5.0, 5.0))));
			pale = max(pale, smoothstep(w * 2.6, w * 1.2, d) * 0.8);
		}
		vec2 cell = plates(p * 9.0);
		base = mix(base, color_b * 0.94, smoothstep(0.05, 0.02, cell.x) * 0.7);
		base = mix(base, color_d, pale * 0.6);
		base = mix(base, color_c, lines * 0.72);
		shine = 0.35;
	} else if (style == 6) {
		vec2 q = vec2(flat_place.x, -flat_place.y + 95.0) / 205.0;
		float h = heart(q) + (fine - 0.5) * 0.035;
		vec3 land = mix(color_a, color_c, smoothstep(0.52, 0.56, broad));
		land = mix(land, color_d, smoothstep(0.6, 0.63, fine) * 0.6);
		vec2 cell = plates(p * 11.0);
		vec3 ice = mix(color_b * 0.94, color_b, smoothstep(0.02, 0.06, cell.x));
		base = mix(ice, land, smoothstep(-0.006, 0.006, h));
		base = mix(base, color_d * 0.92, smoothstep(0.02, 0.0, abs(h)) * 0.55);
		shine = 0.2 * smoothstep(0.0, -0.05, h);
	} else if (style == 7) {
		float day = dot(p, sun_way) + (broad - 0.5) * 0.22;
		vec3 rock = mix(color_a, color_d, smoothstep(0.5, 0.54, fine));
		vec3 leaf = mix(color_b, color_b * 1.45, smoothstep(0.5, 0.54, fine));
		vec3 ice = mix(color_c, vec3(0.93, 0.97, 1.0), smoothstep(0.52, 0.56, fine));
		base = mix(leaf, rock, smoothstep(0.62, 0.66, day));
		base = mix(ice, base, smoothstep(-0.12, -0.08, day));
	} else if (style == 8) {
		float wave = sin(flat_place.x * 0.05 + 1.3) * 9.0 + sin(flat_place.x * 0.021) * 16.0;
		float staff = mod(flat_place.y + wave, 76.0);
		float line = 0.0;
		for (int i = 0; i < 5; i++) {
			line = max(line, smoothstep(0.55, 0.3, abs(staff - 20.0 - float(i) * 6.0)));
		}
		base = mix(base, color_c, smoothstep(0.60, 0.63, fine) * 0.5);
		base = mix(base, color_b * 1.18, line * 0.75);
		base = mix(base, color_d, smoothstep(0.68, 0.70, broad));
	} else if (style == 9) {
		float ringed = theta * radius;
		float plank = mod(ringed, 9.0);
		float turn = atan(p.z, p.x) * max(ringed, 6.0) / 26.0;
		float id = hash(vec3(floor(ringed / 9.0), floor(turn + hash(vec3(floor(ringed / 9.0), 2.0, 2.0)) * 3.0), 1.0));
		base = mix(color_a, color_b, id);
		base *= 0.96 + 0.07 * noise(vec3(turn * 9.0, ringed * 1.6, 1.0));
		base = mix(base, color_c, smoothstep(0.4, 0.15, min(plank, 9.0 - plank)) * 0.55);
	} else if (style == 10) {
		vec2 cell = plates(p * 16.0);
		base = mix(base, color_b * 1.15, smoothstep(0.7, 0.74, cell.y) * 0.5);
		base = mix(color_c, base, smoothstep(0.02, 0.07, cell.x));
		float seam = smoothstep(0.045, 0.0, cell.x) * smoothstep(0.56, 0.62, broad);
		glow = seam * 0.55;
	} else {
		float ruled = mod(flat_place.y + sin(flat_place.x * 0.03) * 2.0, 11.0);
		base = mix(color_a, color_b, smoothstep(0.44, 0.48, broad));
		base = mix(base, color_c, smoothstep(0.34, 0.16, abs(ruled - 5.5)) * 0.42);
		float edge = smoothstep(0.5, 0.25, abs(mod(flat_place.x + 20.0, 120.0) - 12.0));
		base = mix(base, vec3(0.72, 0.33, 0.24), edge * 0.45);
	}

	// 가파른 곳은 조금 어둡게, 물가에는 젖은 모래
	vec3 world_normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float slope = clamp((1.0 - dot(world_normal, p)) * 7.0, 0.0, 1.0);
	base = mix(base, color_c * 0.9, slope * 0.55);
	if (level > -50.0) {
		float shore = smoothstep(level + 2.4, level + 1.0, high + (fine - 0.5) * 1.6);
		base = mix(base, color_d, shore);
		base = mix(base, color_d * 0.72, smoothstep(level + 0.5, level - 0.4, high));
	}

	// 착륙장에서 집집으로 이어진 길
	float s = theta * radius;
	float path = 0.0;
	for (int i = 0; i < 6; i++) {
		if (trails[i].z <= 0.0 || dot(around, trails[i].xy) <= 0.0) {
			continue;
		}
		float lateral = asin(clamp(dot(p, vec3(-trails[i].y, 0.0, trails[i].x)), -1.0, 1.0)) * radius;
		lateral += sin(s * 0.09 + float(i) * 2.0) * 1.6 * smoothstep(8.0, 30.0, s) * smoothstep(trails[i].z, trails[i].z - 22.0, s);
		float w = trails[i].w;
		float on = smoothstep(trails[i].z, trails[i].z - 0.6, s) * smoothstep(9.0, 10.0, s);
		float mask = 0.0;
		if (trail_style == 1) {
			float step_ = 3.1;
			float n = floor(s / step_);
			float side = mod(n, 2.0) < 0.5 ? 1.0 : -1.0;
			vec2 q = vec2(lateral - side * 0.95, mod(s, step_) - step_ * 0.5);
			float sole = length(q / vec2(0.52, 0.92) - vec2(0.0, 0.25));
			float heel = length((q + vec2(0.0, 0.95)) / vec2(0.42, 0.42));
			mask = max(smoothstep(1.0, 0.85, sole), smoothstep(1.0, 0.8, heel));
			mask *= 0.82;
		} else if (trail_style == 2) {
			float n = floor(s / 4.6);
			vec2 q = vec2(lateral - (hash(vec3(n, float(i), 3.0)) - 0.5) * 1.6, mod(s, 4.6) - 2.3);
			mask = smoothstep(1.0, 0.92, length(q / vec2(1.9 + 0.5 * hash(vec3(n, 2.0, 1.0)), 1.6)));
		} else if (trail_style == 3) {
			for (int k = -2; k <= 2; k++) {
				mask = max(mask, smoothstep(0.26, 0.14, abs(lateral - float(k) * 1.05)));
			}
			vec2 q = vec2(lateral - (floor(hash(vec3(floor(s / 13.0), float(i), 4.0)) * 5.0) - 2.0) * 1.05, mod(s, 13.0) - 6.5);
			mask = max(mask, smoothstep(1.0, 0.9, length(q / vec2(0.62, 0.86))));
		} else if (trail_style == 4) {
			mask = smoothstep(0.75, 0.6, abs(lateral)) * smoothstep(0.0, 0.3, mod(s, 5.0) - 1.6) * smoothstep(0.0, 0.3, 5.0 - mod(s, 5.0));
		} else if (trail_style == 5) {
			mask = max(smoothstep(0.34, 0.2, abs(lateral - 1.3)), smoothstep(0.34, 0.2, abs(lateral + 1.3)));
		} else if (trail_style == 6) {
			mask = smoothstep(w, w * 0.94, abs(lateral)) * smoothstep(0.0, 0.2, mod(s, 2.2) - 0.3);
		} else {
			mask = smoothstep(w, w * 0.86, abs(lateral + (fine - 0.5) * 1.6));
		}
		path = max(path, mask * on);
	}
	base = mix(base, trail_color * (0.96 + 0.08 * grain), path * 0.92);

	base *= 0.965 + 0.07 * grain;
	ALBEDO = base;
	ROUGHNESS = mix(0.96, 0.42, shine);
	SPECULAR = mix(0.12, 0.45, shine);
	EMISSION = color_d * glow;
	// 점토를 눌러 편 듯한 아주 얕은 굴곡
	float near = 1.0 - smoothstep(60.0, 180.0, -VERTEX.z);
	if (near > 0.0) {
		vec3 q = place * 0.55;
		float e = 0.3;
		float n0 = noise(q);
		vec3 g = vec3(noise(q + vec3(e, 0, 0)) - n0, noise(q + vec3(0, e, 0)) - n0, noise(q + vec3(0, 0, e)) - n0) / e;
		NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(g, 0.0)).xyz * 0.12 * near);
	}
}
