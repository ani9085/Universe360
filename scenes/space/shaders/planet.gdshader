// 절차 생성 행성 표면. 텍스처 파일 없이 잡음 함수만으로 그린다(자체 제작).
// 조명은 태양 위치(sun_position)에서 오는 빛을 직접 계산한다.
shader_type spatial;
render_mode unshaded;
#include "res://scenes/common/shaders/noise.gdshaderinc"

uniform int style = 0; // 0 암석, 1 지구형, 2 가스 띠, 3 얼음 거대행성, 4 두꺼운 구름, 5 얼음 줄무늬, 6 유황, 7 하트, 8 낮밤 고리, 9 반쪽
uniform vec3 color_a : source_color = vec3(0.5);
uniform vec3 color_b : source_color = vec3(0.7);
uniform vec3 color_c : source_color = vec3(0.3);
uniform float seed = 0.0;
uniform float band_count = 9.0;
uniform float spin = 0.02;
uniform vec3 sun_position = vec3(0.0);
uniform float ambient = 0.14;
uniform float toon = 0.3; // 1 에 가까울수록 만화처럼 밝기를 계단식으로 나눈다
uniform float craters_amount = 0.0;
uniform float polar_ice = 0.0;               // 극에 얹힌 얼음의 넓이(화성). 0 이면 없음
uniform vec3 spot_way = vec3(0.0);           // 큰 점(대적점)의 방향. 0 이면 없음
uniform vec3 spot_color : source_color = vec3(0.75, 0.32, 0.2);
uniform vec3 face = vec3(0.0, 0.0, 1.0);     // 하트가 있는 쪽
uniform float haze = 0.0;                    // 두꺼운 공기 너머로 보일 때
uniform vec3 haze_color : source_color = vec3(0.8, 0.6, 0.4);
uniform float atmosphere = 0.0;
uniform vec3 atmosphere_color : source_color = vec3(0.4, 0.6, 1.0);
uniform float flat_light = 0.0; // 1 이면 조명을 무시하고 고르게 밝힌다(항성 지도 표식용)

varying vec3 local_position;
varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	local_position = VERTEX;
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 p = normalize(local_position);
	float angle = TIME * spin;
	p = vec3(p.x * cos(angle) - p.z * sin(angle), p.y, p.x * sin(angle) + p.z * cos(angle));
	vec3 base;
	if (style == 0) {
		float terrain = fbm(p * 2.6 + seed);
		float detail = fbm(p * 9.0 + seed * 1.7);
		base = mix(color_a, color_b, smoothstep(0.38, 0.62, terrain));
		base = mix(base, color_c, smoothstep(0.52, 0.72, detail) * 0.55);
		if (craters_amount > 0.0) {
			vec2 big = craters(p + seed, 3.2, 0.5);
			vec2 small = craters(p - seed, 8.5, 0.55);
			base = mix(base, color_c, (big.x * 0.5 + small.x * 0.35) * craters_amount);
			base = mix(base, color_b * 1.12, (big.y * 0.7 + small.y * 0.5) * craters_amount);
		} else {
			float pits = smoothstep(0.62, 0.66, noise(p * 14.0 + seed * 3.1));
			base *= 1.0 - pits * 0.16;
		}
		if (polar_ice > 0.0) {
			base = mix(base, vec3(0.95, 0.95, 0.96), smoothstep(1.0 - polar_ice, 1.0 - polar_ice * 0.72, abs(p.y) + (terrain - 0.5) * 0.04));
		}
	} else if (style == 1) {
		float continents = fbm(p * 2.1 + seed);
		float land = smoothstep(0.5, 0.55, continents);
		vec3 ocean = mix(color_a * 0.55, color_a, fbm(p * 6.0 + 2.0));
		vec3 ground = mix(color_b, color_c, fbm(p * 5.0 + 9.0));
		base = mix(ocean, ground, land);
		float ice = smoothstep(0.935, 0.965, max(p.y, -p.y + 0.03) + (continents - 0.5) * 0.05);      // 북극 바다 얼음은 위도 70~75도, 남극은 조금 더 넓게
		base = mix(base, vec3(0.93, 0.96, 1.0), ice);
		float clouds = smoothstep(0.52, 0.72, fbm(p * 3.6 + vec3(TIME * 0.006, 0.0, seed * 0.5)));
		base = mix(base, vec3(1.0), clouds * 0.75);
	} else if (style == 2) {
		float warp = fbm(p * vec3(2.2, 7.0, 2.2) + seed);
		float bands = sin((p.y + warp * 0.13) * band_count * 3.14159) * 0.5 + 0.5;
		base = mix(color_a, color_b, smoothstep(0.25, 0.75, bands));
		float storms = smoothstep(0.58, 0.82, fbm(p * vec3(3.0, 15.0, 3.0) + seed * 2.0));
		base = mix(base, color_c, storms * 0.5);
		if (length(spot_way) > 0.5) {
			vec3 way = normalize(spot_way);
			vec3 east = normalize(cross(vec3(0.0, 1.0, 0.0), way));
			vec3 north = cross(way, east);
			vec2 q = vec2(dot(p, east) / 0.24, dot(p, north) / 0.135);
			float inside = dot(p, way) > 0.0 ? smoothstep(1.0, 0.82, length(q)) : 0.0;
			float rim = dot(p, way) > 0.0 ? smoothstep(1.35, 1.1, length(q)) : 0.0;
			base = mix(base, color_c, rim * 0.8);
			base = mix(base, spot_color * (0.92 + 0.12 * sin(length(q) * 16.0 + atan(q.y, q.x))), inside);
		}
	} else if (style == 3) {
		float bands = sin(p.y * band_count * 3.14159 + fbm(p * 2.5 + seed) * 1.4) * 0.5 + 0.5;
		base = mix(color_a, color_b, bands * 0.45);
		base = mix(base, color_c, smoothstep(0.65, 1.0, abs(p.y)) * 0.35);
	} else if (style == 5) {
		float broad = fbm(p * 3.0 + seed);
		base = mix(color_a, color_b, smoothstep(0.42, 0.58, broad));
		float lines = 0.0;
		for (int i = 0; i < 13; i++) {
			float s = float(i) + seed * 3.0;
			vec3 n = normalize(vec3(hash(vec3(s, 1.0, 2.0)) - 0.5, hash(vec3(s, 4.0, 3.0)) - 0.5, hash(vec3(s, 9.0, 5.0)) - 0.5));
			float off = (hash(vec3(s, 2.0, 7.0)) - 0.5) * 1.2;
			float d = abs(dot(p, n) - off + (fbm(p * 4.0 + s) - 0.5) * 0.12);
			float w = 0.008 + 0.018 * hash(vec3(s, 8.0, 1.0));
			lines = max(lines, smoothstep(w, w * 0.4, d) * (0.4 + 0.6 * hash(vec3(s, 5.0, 5.0))));
		}
		base = mix(base, color_c, lines * 0.8);
	} else if (style == 6) {
		float broad = fbm(p * 2.4 + seed);
		base = mix(color_a, color_b, smoothstep(0.42, 0.6, broad));
		vec2 pots = craters(p + seed, 4.0, 0.62);
		base = mix(base, color_c, pots.y * 0.75);
		base = mix(base, color_c * 0.28, pots.x * smoothstep(0.35, 0.6, pots.x) * 0.9);
		base = mix(base, color_c, smoothstep(0.58, 0.66, fbm(p * 5.0 + 9.0)) * 0.45);
	} else if (style == 7) {
		float broad = fbm(p * 2.6 + seed);
		base = mix(color_a, color_c, smoothstep(0.50, 0.58, broad) * (1.0 - smoothstep(0.35, 0.8, abs(p.y))));
		base = mix(base, color_b * 0.92, smoothstep(0.62, 0.95, p.y));
		vec3 way = normalize(face);
		vec3 east = normalize(cross(vec3(0.0, 1.0, 0.0), way));
		vec3 north = cross(way, east);
		vec2 q = vec2(dot(p, east), dot(p, north) + 0.42) / 0.86;
		float h = dot(p, way) > 0.0 ? heart(q) + (fbm(p * 7.0) - 0.5) * 0.05 : 1.0;
		base = mix(base, color_b, smoothstep(0.012, -0.012, h));
	} else if (style == 8) {
		vec3 star = normalize(sun_position - (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
		float day = dot(normalize(world_normal), star) + (fbm(p * 3.5 + seed) - 0.5) * 0.36;
		base = mix(color_b, color_a, smoothstep(0.42, 0.5, day));
		base = mix(color_c, base, smoothstep(-0.14, -0.06, day));
		base *= 0.93 + 0.14 * fbm(p * 9.0);
	} else if (style == 9) {
		float broad = p.x + (fbm(p * 4.0 + seed) - 0.5) * 0.5;
		base = mix(color_a, color_c, smoothstep(-0.03, 0.05, broad));
		vec2 pits = craters(p + seed, 6.0, 0.55);
		base *= 1.0 - pits.x * 0.16;
	} else {
		float swirl = fbm(p * vec3(2.4, 5.5, 2.4) + vec3(seed, p.y * 1.8, TIME * 0.004));
		base = mix(color_a, color_b, smoothstep(0.32, 0.68, swirl));
		base = mix(base, color_c, smoothstep(0.6, 0.85, fbm(p * 7.0 + seed)) * 0.3);
	}
	vec3 normal = normalize(world_normal);
	vec3 to_sun = normalize(sun_position - world_position);
	float light = smoothstep(-0.1, 0.4, dot(normal, to_sun));
	light = mix(light, floor(light * 3.0 + 0.5) / 3.0, toon);
	light = mix(light, 1.0, flat_light);
	vec3 lit = base * (ambient + (1.0 - ambient) * light);
	vec3 to_camera = normalize(CAMERA_POSITION_WORLD - world_position);
	float rim = pow(1.0 - max(dot(normal, to_camera), 0.0), 3.0);
	lit += atmosphere_color * rim * atmosphere * (0.2 + 0.8 * light);
	ALBEDO = mix(lit, haze_color, haze);
}
