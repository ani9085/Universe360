// 꼬마 행성의 땅. 세계마다 다른 무늬를 셈으로 칠한다. 텍스처 파일은 쓰지 않는다.
// 무늬(STYLE), 길(TRAIL), 산(HILLS·HILL_KIND)은 world_scene.gd 의 ground_shader 가 앞에 적어 준다. 그 세계에 쓰는 것만 옮겨진다.
// 스물세 가지 무늬를 셰이더 하나에 담아 두고 값으로 고르게 했더니 퀄컴 Adreno 650 이 옮기지 못해 모든 별의 땅이 사라졌다(2026-12-28).
// 반짝이는 땅(얼음, 고리, 안개, 눈)에서만 반짝임을 셈한다. 나머지는 눈에 띄지 않는데 휴대 기기에서 한 장에 3ms 를 쓴다.
#if STYLE == 5 || STYLE == 6 || STYLE == 13 || STYLE == 16 || STYLE == 20
render_mode diffuse_lambert_wrap, specular_schlick_ggx, cull_back;
#else
render_mode diffuse_lambert_wrap, specular_disabled, cull_back;
#endif
// 잡음의 수를 셈하지 않고 표에서 꺼내 쓴다(scenes/common/noise_table.gd)
#define TABLE
#include "res://scenes/common/shaders/noise.gdshaderinc"

uniform vec3 color_a : source_color = vec3(0.5);
uniform vec3 color_b : source_color = vec3(0.6);
uniform vec3 color_c : source_color = vec3(0.4);
uniform vec3 color_d : source_color = vec3(0.7);
uniform vec3 trail_color : source_color = vec3(0.6);
uniform vec4 trails[6];            // xy 방향, z 길이(m), w 너비(m)
uniform float radius = 160.0;
uniform float level = -100.0;      // 물 높이
uniform vec3 symbol = vec3(0.0, 1.0, 0.0); // 마을 상징물이 선 쪽
uniform vec3 sun_way = vec3(0.0, 1.0, 0.0);
uniform vec3 lap = vec3(0.0);      // 한 바퀴 길의 축. 0 이면 길이 없다(굴렁쇠 굴리기)
uniform vec3 lap_light : source_color = vec3(0.90, 0.84, 0.70);
uniform vec3 lap_dark : source_color = vec3(0.72, 0.60, 0.42);
uniform float wet_shine = 0.0;
uniform int hill_count = 0;
// HILL_KIND: 0 뾰족한 산과 눈 산 1 화산 2 둥근 산 3 층진 산 4 접은 산
uniform vec4 hills[24];            // xyz 산 한가운데, w 산자락까지(라디안)
uniform vec4 hill_turns[24];       // xyz 산을 도는 각의 기준, w 처음 각
uniform vec3 hill_rock : source_color = vec3(0.5);
uniform vec3 hill_cap : source_color = vec3(1.0);
uniform float cap_from = 0.6;
varying vec3 place;
#if HILLS == 1
varying flat ivec2 close_hills;    // 이 모서리에서 가장 가까운 산 둘. 산은 서로 떨어져 있어서 점마다 스무 개를 다 훑지 않아도 된다
#endif

// 점마다 다시 셈하지 않도록 미리 셈해 둔 자리들(아무렇게나 고른 수다)
#if STYLE == 5
// 얼음의 금: xyz 금이 놓인 면의 방향, w 가운데에서 떨어진 정도 / 너비(m)와 진하기
const vec4 CRACKS[15] = {
	vec4(0.64094, 0.46827, 0.60820, 0.42217),
	vec4(0.53570, 0.79134, 0.29463, 0.13965),
	vec4(-0.04504, 0.97523, 0.21656, 0.17134),
	vec4(-0.23924, 0.65049, -0.72085, 0.04404),
	vec4(0.68605, 0.29622, -0.66452, -0.35664),
	vec4(-0.08967, -0.54599, 0.83298, 0.50273),
	vec4(-0.62164, 0.77991, 0.07289, -0.06338),
	vec4(0.43784, -0.89899, 0.01036, 0.36577),
	vec4(-0.12263, 0.29865, 0.94645, -0.04404),
	vec4(0.54158, 0.26597, 0.79747, -0.04834),
	vec4(-0.73158, -0.05057, 0.67988, 0.10151),
	vec4(0.79102, 0.37872, -0.48048, 0.37168),
	vec4(-0.73673, -0.49290, -0.46290, 0.07090),
	vec4(-0.13922, 0.21652, 0.96630, -0.05479),
	vec4(0.96067, 0.11466, 0.25291, -0.22344)
};
const vec2 CRACK_LOOKS[15] = {
	vec2(1.48708, 0.59958),
	vec2(2.03850, 0.74810),
	vec2(0.79631, 0.98228),
	vec2(1.73857, 0.56709),
	vec2(1.31597, 0.59072),
	vec2(1.28795, 0.60469),
	vec2(1.54521, 0.52734),
	vec2(0.83788, 0.88264),
	vec2(1.48516, 0.79106),
	vec2(1.59758, 0.93716),
	vec2(2.10021, 0.51821),
	vec2(2.07622, 0.77280),
	vec2(1.88506, 0.68525),
	vec2(2.09938, 0.59395),
	vec2(1.39177, 0.63906)
};
#elif STYLE == 15
// 모눈종이의 궤도: xyz 가운데, w 반지름(m)
const vec4 ORBITS[7] = {
	vec4(0.05006, 0.67465, -0.73644, 23.37695),
	vec4(-0.79797, 0.15789, 0.58165, 37.12598),
	vec4(-0.75745, 0.65265, 0.01805, 21.34570),
	vec4(-0.86985, -0.39947, 0.28945, 22.57715),
	vec4(-0.29548, 0.29496, -0.90867, 40.50293),
	vec4(-0.65485, 0.25015, -0.71316, 45.98096),
	vec4(0.24524, 0.73967, -0.62669, 28.84863)
};
#elif STYLE == 21
// 모래 물결: xyz 한가운데, w 힘. 첫째 자리는 상징물이 대신한다
const vec4 RIPPLES[14] = {
	vec4(0.00000, 1.00000, 0.00000, 0.64741),
	vec4(-0.80696, -0.05317, 0.58820, 1.04402),
	vec4(-0.83762, 0.54590, 0.01996, 0.58882),
	vec4(-0.75151, -0.61049, 0.25007, 0.62434),
	vec4(-0.30924, 0.00126, -0.95098, 1.14143),
	vec4(-0.67573, 0.04314, -0.73589, 1.29945),
	vec4(0.27545, 0.65475, -0.70387, 0.80525),
	vec4(0.39625, 0.51010, 0.76340, 1.18629),
	vec4(0.50951, 0.73279, -0.45103, 1.08064),
	vec4(-0.58945, 0.38695, 0.70910, 0.93470),
	vec4(-0.62148, -0.25421, 0.74104, 1.17723),
	vec4(-0.14965, -0.35640, -0.92227, 1.29890),
	vec4(0.28943, 0.61450, -0.73390, 1.00593),
	vec4(-0.00797, -0.94232, -0.33462, 1.11113)
};
#endif

// 둥근 땅을 여섯 면으로 나눠 네모 칸을 고르게 깐다. xy = 면 위의 자리(m), z = 면 번호
vec3 sheet(vec3 p) {
	vec3 a = abs(p);
	if (a.y >= a.x && a.y >= a.z) {
		return vec3(atan(p.x / a.y) * radius, atan(p.z / a.y) * radius, p.y > 0.0 ? 0.0 : 1.0);
	}
	if (a.x >= a.z) {
		return vec3(atan(p.z / a.x) * radius, atan(p.y / a.x) * radius, p.x > 0.0 ? 2.0 : 3.0);
	}
	return vec3(atan(p.x / a.z) * radius, atan(p.y / a.z) * radius, p.z > 0.0 ? 4.0 : 5.0);
}

// 베의 실 한 올 색: 쉰두 올마다 옥색과 분홍 줄이 든다
vec3 yarn(float which, float side) {
	float stripe = mod(which, 52.0);
	if (stripe < 7.5) {
		return color_c;
	}
	if ((stripe > 9.5 && stripe < 11.5) || (stripe > 27.5 && stripe < 32.5)) {
		return color_d;
	}
	return mix(color_a, color_b, hash(vec3(which, side, 4.0)));
}

void vertex() {
	place = VERTEX;
#if HILLS == 1
	vec3 way = normalize(VERTEX);
	ivec2 found = ivec2(0);
	vec2 least = vec2(1.0e6);
	for (int i = 0; i < hill_count; i++) {
		float off = (1.0 - dot(way, hills[i].xyz)) / (hills[i].w * hills[i].w);
		if (off < least.x) {
			least.y = least.x;
			found.y = found.x;
			least.x = off;
			found.x = i;
		} else if (off < least.y) {
			least.y = off;
			found.y = i;
		}
	}
	close_hills = found;
#endif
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

	{
#if STYLE == 0
	base = mix(base, color_c, smoothstep(0.60, 0.63, fine) * 0.5);
	base *= 0.95 + 0.1 * noise(p * vec3(420.0, 160.0, 420.0));
#elif STYLE == 1
	vec2 big = craters(p, 7.0, 0.55);
	vec2 small = craters(p, 21.0, 0.5);
	base = mix(base, color_c, big.x * 0.7 + small.x * 0.45);
	base = mix(base, color_d, clamp(big.y * 0.85 + small.y * 0.55, 0.0, 1.0));
#elif STYLE == 2
	float wave = sin((flat_place.y * 0.9 + flat_place.x * 0.25 + broad * 60.0) * 0.16);
	base = mix(base, color_c, smoothstep(0.55, 0.95, wave) * 0.42);
	base = mix(base, color_d, smoothstep(0.72, 0.98, -wave) * 0.4);
	base *= 0.96 + 0.08 * sin((flat_place.y + fine * 9.0) * 2.2);
#elif STYLE == 3
	vec2 cell = plates(p * 13.0 + fine * 0.25);
	base = mix(base, color_d, smoothstep(0.6, 0.64, cell.y) * 0.55);
	base = mix(color_c, base, smoothstep(0.02, 0.055, cell.x));
#elif STYLE == 4
	float spot = fbm(p * 5.0 + 4.0);
	base = mix(base, color_c, smoothstep(0.55, 0.58, spot) * 0.8);
	base = mix(base, color_d, smoothstep(0.63, 0.65, spot) * 0.75);
	float ring_ = smoothstep(0.525, 0.54, spot) * smoothstep(0.56, 0.545, spot);
	base = mix(base, vec3(1.0, 0.97, 0.82), ring_ * 0.75);
	base *= 0.95 + 0.1 * grain;
#elif STYLE == 5
	float lines = 0.0;
	float pale = 0.0;
	for (int i = 0; i < 15; i++) {
		float s = float(i);
		float bare = dot(p, CRACKS[i].xyz) - CRACKS[i].w;
		if (abs(bare) > 0.09) {      // 어떻게 휘어도 닿지 않는 금
			continue;
		}
		float d = abs(bare + (fbm(p * 5.0 + s) - 0.5) * 0.10) * radius;
		float w = CRACK_LOOKS[i].x;
		lines = max(lines, smoothstep(w, w * 0.45, d) * CRACK_LOOKS[i].y);
		pale = max(pale, smoothstep(w * 2.6, w * 1.2, d) * 0.8);
	}
	vec2 cell = plates(p * 9.0);
	base = mix(base, color_b * 0.94, smoothstep(0.05, 0.02, cell.x) * 0.7);
	base = mix(base, color_d, pale * 0.6);
	base = mix(base, color_c, lines * 0.72);
	shine = 0.35;
#elif STYLE == 6
	vec2 q = vec2(flat_place.x, -flat_place.y + 95.0) / 205.0;
	float h = heart(q) + (fine - 0.5) * 0.035;
	vec3 land = mix(color_a, color_c, smoothstep(0.52, 0.56, broad));
	land = mix(land, color_d, smoothstep(0.6, 0.63, fine) * 0.6);
	vec2 cell = plates(p * 11.0);
	vec3 ice = mix(color_b * 0.94, color_b, smoothstep(0.02, 0.06, cell.x));
	base = mix(ice, land, smoothstep(-0.006, 0.006, h));
	base = mix(base, color_d * 0.92, smoothstep(0.02, 0.0, abs(h)) * 0.55);
	shine = 0.2 * smoothstep(0.0, -0.05, h);
#elif STYLE == 7
	float day = dot(p, sun_way) + (broad - 0.5) * 0.22;
	vec3 rock = mix(color_a, color_d, smoothstep(0.5, 0.54, fine));
	vec3 leaf = mix(color_b, color_b * 1.45, smoothstep(0.5, 0.54, fine));
	vec3 ice = mix(color_c, vec3(0.93, 0.97, 1.0), smoothstep(0.52, 0.56, fine));
	base = mix(leaf, rock, smoothstep(0.62, 0.66, day));
	base = mix(ice, base, smoothstep(-0.12, -0.08, day));
#elif STYLE == 8
	float wave = sin(flat_place.x * 0.05 + 1.3) * 9.0 + sin(flat_place.x * 0.021) * 16.0;
	float staff = mod(flat_place.y + wave, 76.0);
	float line = 0.0;
	for (int i = 0; i < 5; i++) {
		line = max(line, smoothstep(0.55, 0.3, abs(staff - 20.0 - float(i) * 6.0)));
	}
	base = mix(base, color_c, smoothstep(0.60, 0.63, fine) * 0.5);
	base = mix(base, color_b * 1.18, line * 0.75);
	base = mix(base, color_d, smoothstep(0.68, 0.70, broad));
#elif STYLE == 9
	float ringed = theta * radius;
	float plank = mod(ringed, 9.0);
	float turn = atan(p.z, p.x) * max(ringed, 6.0) / 26.0;
	float id = hash(vec3(floor(ringed / 9.0), floor(turn + hash(vec3(floor(ringed / 9.0), 2.0, 2.0)) * 3.0), 1.0));
	base = mix(color_a, color_b, id);
	base *= 0.96 + 0.07 * noise(vec3(turn * 9.0, ringed * 1.6, 1.0));
	base = mix(base, color_c, smoothstep(0.4, 0.15, min(plank, 9.0 - plank)) * 0.55);
#elif STYLE == 10
	vec2 cell = plates(p * 16.0);
	base = mix(base, color_b * 1.15, smoothstep(0.7, 0.74, cell.y) * 0.5);
	base = mix(color_c, base, smoothstep(0.02, 0.07, cell.x));
	float seam = smoothstep(0.045, 0.0, cell.x) * smoothstep(0.56, 0.62, broad);
	glow = seam * 0.55;
#elif STYLE == 12
	// 목성 구름띠: 띠가 옆으로 흘러서 걸으면 가로지르게 된다
	float curl = (fbm(p * vec3(20.0, 7.0, 7.0)) - 0.5) * 20.0 + (fbm(p * vec3(58.0, 24.0, 24.0) + 7.0) - 0.5) * 11.0;
	float across = asin(clamp(p.x, -1.0, 1.0)) * radius + curl;
	float row = across / 13.5;
	float n = floor(row);
	float t = fract(row);
	vec3 here = mod(n, 2.0) < 0.5 ? color_b : mix(color_a, color_c, 0.25 + 0.75 * hash(vec3(n, 4.0, 1.0)));
	vec3 next = mod(n, 2.0) > 0.5 ? color_b : mix(color_a, color_c, 0.25 + 0.75 * hash(vec3(n + 1.0, 4.0, 1.0)));
	base = mix(here, next, smoothstep(0.80, 0.96, t));
	base = mix(base, color_d, smoothstep(0.13, 0.02, abs(t - 0.80)) * 0.55);
	base *= 0.93 + 0.13 * noise(p * vec3(170.0, 15.0, 15.0) + curl * 0.05);
	// 하얀 소용돌이 여럿과 큰 붉은 반점
	for (int i = 0; i < 9; i++) {
		float s = float(i);
		vec3 c = normalize(vec3(-0.36 + 0.10 * hash(vec3(s, 1.0, 1.0)), cos(s * 0.698 + 0.5), sin(s * 0.698 + 0.5)));
		vec3 u = normalize(cross(vec3(1.0, 0.0, 0.0), c));
		vec2 d = vec2(dot(p - c, u), dot(p - c, cross(c, u))) * radius / vec2(9.5, 6.2);
		float r = length(d) + (dot(p, c) < 0.0 ? 9.0 : 0.0);
		base = mix(base, mix(color_d, color_a, smoothstep(0.42, 0.56, abs(fract(r * 1.7 - atan(d.y, d.x) / 6.2832) - 0.5)) * 0.6), smoothstep(1.0, 0.86, r));
	}
	vec3 c = symbol;               // 회전목마가 반점 한가운데에서 함께 돈다
	vec3 u = normalize(cross(vec3(1.0, 0.0, 0.0), c));
	vec2 d = vec2(dot(p - c, u), dot(p - c, cross(c, u))) * radius / vec2(31.0, 18.0);
	float r = length(d) + (dot(p, c) < 0.0 ? 9.0 : 0.0) + (fine - 0.5) * 0.10;
	float turn = atan(d.y, d.x) / 6.2832;
	base = mix(base, color_d, smoothstep(1.34, 1.16, r) * 0.85);
	vec3 red = mix(vec3(0.62, 0.17, 0.10), vec3(0.76, 0.30, 0.18), smoothstep(0.25, 0.5, abs(fract(r * 3.2 - turn) - 0.5)));
	base = mix(base, red, smoothstep(1.02, 0.93, r));
#elif STYLE == 13
	// 토성 고리: 착륙장을 가운데 둔 동심원 홈과 어두운 틈
	float s = theta * radius + (fine - 0.5) * 2.0;
	float wide = noise(vec3(s * 0.085, 2.0, 5.0));
	float thin = noise(vec3(s * 0.62, 8.0, 1.0));
	base = mix(color_a, color_b, smoothstep(0.35, 0.65, wide));
	base = mix(base, color_d, smoothstep(0.60, 0.80, thin) * 0.55);
	base = mix(base, color_c, smoothstep(0.34, 0.16, thin) * 0.42);
	float gap = smoothstep(70.0, 71.4, s) * smoothstep(79.0, 77.6, s) + smoothstep(176.0, 178.0, s) * smoothstep(192.0, 190.0, s);
	base = mix(base, color_c * 0.55, gap * 0.9);
	base = mix(base, color_d, smoothstep(0.74, 0.80, noise(p * 330.0)) * 0.7);
	shine = 0.18;
#elif STYLE == 14
	// 조각 이불: 네모 천마다 무늬가 다르고, 가장자리는 바늘땀으로 눌려 있다
	vec3 q = sheet(p);
	float size = radius * 1.5707963 / 18.0;
	vec2 cell = floor(q.xy / size);
	vec2 part = fract(q.xy / size);
	float pick = hash(vec3(cell, q.z + 3.0));
	float print = hash(vec3(cell.y, cell.x, q.z + 11.0));
	vec3 cloth = pick < 0.32 ? color_a : (pick < 0.48 ? color_b : (pick < 0.78 ? color_c : (pick < 0.89 ? color_d : mix(color_a, color_b, 0.45))));
	vec3 ink = pick < 0.32 ? mix(color_a, color_c, 0.75) : (pick < 0.48 ? mix(color_b, color_c, 0.55) : (pick < 0.78 ? mix(color_c, color_a, 0.85) : mix(color_d, color_c, 0.6)));
	float mark = 0.0;
	if (print < 0.24) {
		vec2 dots = fract(part * 4.0 + vec2(0.0, 0.5 * mod(floor(part.x * 4.0), 2.0))) - 0.5;
		mark = smoothstep(0.27, 0.20, length(dots));
	} else if (print < 0.44) {
		mark = smoothstep(0.20, 0.27, abs(fract(part.x * 5.0) - 0.5));
	} else if (print < 0.58) {
		vec2 weave = smoothstep(vec2(0.22), vec2(0.28), abs(fract(part * 3.0) - 0.5));
		mark = (weave.x + weave.y) * 0.5;
	}
	base = mix(cloth, ink, mark);
	vec2 edge = min(part, 1.0 - part) * size;
	float seam = min(edge.x, edge.y);
	base *= mix(0.74, 1.0, smoothstep(0.0, 1.6, seam)) * (0.97 + 0.06 * smoothstep(2.0, 6.0, seam));
	float along = edge.x < edge.y ? part.y * size : part.x * size;
	float stitch = smoothstep(0.17, 0.09, abs(seam - 0.85)) * smoothstep(0.14, 0.22, abs(fract(along / 1.35) - 0.5));
	base = mix(base, vec3(1.0, 0.98, 0.93), stitch * 0.85 * smoothstep(150.0, 60.0, -VERTEX.z));
#elif STYLE == 15
	// 푸른 모눈종이: 바람 자국과 궤도를 그려 본 자국이 남아 있다
	vec3 q = sheet(p);
	float size = radius * 1.5707963 / 60.0;
	vec2 small = abs(fract(q.xy / size + 0.5) - 0.5) * size;
	vec2 big = abs(fract(q.xy / (size * 5.0) + 0.5) - 0.5) * size * 5.0;
	base = mix(color_a, color_b, smoothstep(0.40, 0.60, broad));
	float gust = noise(vec3(p.x * 34.0 + (fbm(p * 4.0) - 0.5) * 12.0, p.y * 3.0, p.z * 3.0));
	base = mix(base, mix(color_a, color_c, 0.45), smoothstep(0.60, 0.86, gust) * 0.55);
	float close = smoothstep(130.0, 40.0, -VERTEX.z);
	float lines = max(smoothstep(0.12, 0.04, min(small.x, small.y)) * 0.32 * close, smoothstep(0.26, 0.12, min(big.x, big.y)) * 0.55 * smoothstep(330.0, 120.0, -VERTEX.z));
	for (int i = 0; i < 7; i++) {
		float s = float(i);
		vec3 c = ORBITS[i].xyz;
		float off = acos(clamp(dot(p, c), -1.0, 1.0)) * radius;
		vec3 u = normalize(cross(vec3(0.3, 1.0, 0.2), c));
		float turn = atan(dot(p, cross(c, u)), dot(p, u));
		float reach = ORBITS[i].w;
		lines = max(lines, smoothstep(0.42, 0.22, abs(off - reach)) * smoothstep(0.10, 0.18, abs(fract(turn * reach / 5.0) - 0.5)) * 0.9);
		lines = max(lines, smoothstep(1.6, 1.3, off) * 0.9);
		lines = max(lines, smoothstep(1.9, 1.6, length(vec2((turn - 1.1 - s) * reach, off - reach))) * 0.95);
	}
	base = mix(base, color_c, lines);
#elif STYLE == 16
	// 눈밭에 남은 별 자국: 이정표를 가운데 두고 동그랗게 돈다
	base = mix(color_a, color_b, smoothstep(0.38, 0.62, broad));
	base = mix(base, color_c, smoothstep(0.58, 0.74, fine) * 0.28);
	float off = acos(clamp(dot(p, symbol), -1.0, 1.0)) * radius;
	vec3 u = normalize(cross(vec3(0.3, 0.2, 1.0), symbol));
	float turn = atan(dot(p, cross(symbol, u)), dot(p, u)) / 6.2831853 + 0.5;
	float row = off / 4.2;
	float n = floor(row);
	float pieces = 2.0 + floor(3.0 * hash(vec3(n, 7.0, 2.0)));
	float t = fract((turn + hash(vec3(n, 3.0, 1.0))) * pieces);
	float reach = 0.42 + 0.40 * hash(vec3(n, 5.0, 2.0));
	float side = (fract(row) - 0.5) * 4.2;
	float along = (t - reach) / pieces * 6.2831853 * radius * sin(off / radius);
	float arc = smoothstep(0.48, 0.34, abs(side)) * step(t, reach) * smoothstep(0.0, 0.7, t / reach);
	float head = smoothstep(1.10, 0.92, length(vec2(along, side)));
	vec3 ink = hash(vec3(n, 2.0, 8.0)) < 0.5 ? color_d : mix(color_c, base, 0.10);
	base = mix(base, ink, clamp(arc * 0.85 + head, 0.0, 1.0) * smoothstep(8.0, 11.0, off));
	shine = 0.10;
#elif STYLE == 17
	// 부글부글 부푼 거품: 가운데는 밝고, 가장자리는 식어서 가라앉는다
	vec3 q = p * 10.0 + (vec3(fbm(p * 5.0), fbm(p * 5.0 + 3.1), fbm(p * 5.0 + 6.7)) - 0.5) * 1.1;
	vec2 cell = plates(q);
	base = mix(color_a, color_b, smoothstep(0.36, 0.40, cell.y) * 0.5 + smoothstep(0.70, 0.74, cell.y) * 0.5);
	base = mix(base, color_d, smoothstep(0.18, 0.46, cell.x) * 0.6);
	base = mix(color_c, base, smoothstep(0.012, 0.10, cell.x));
	base *= 0.96 + 0.08 * noise(p * 190.0);
#elif STYLE == 18
	// 커다란 베 한 필: 씨실과 날실이 번갈아 오르내린다
	vec3 q = sheet(p);
	float size = radius * 1.5707963 / 312.0;
	vec2 at = q.xy / size;
	vec2 thread = floor(at);
	vec2 part = fract(at) - 0.5;
	bool over = mod(thread.x + thread.y, 2.0) < 0.5;
	vec3 up_down = yarn(thread.x, 1.0 + q.z);
	vec3 across = yarn(thread.y, 8.0 + q.z);
	float bulge = over ? part.x : part.y;
	float along = over ? part.y : part.x;
	vec3 strand = (over ? up_down : across) * (1.04 - 1.1 * bulge * bulge) * (1.0 - 0.13 * smoothstep(0.22, 0.5, abs(along)));
	strand *= 0.975 + 0.05 * sin((along * 2.2 + bulge * 1.2) * 12.0);
	base = mix((up_down + across) * 0.47, strand, smoothstep(80.0, 26.0, -VERTEX.z));
	base = mix(base, base * 1.05, smoothstep(0.5, 0.56, broad));
#elif STYLE == 19
	// 누런 논: 논마다 벼 줄의 방향이 다르고, 사이에는 풀이 난 둑이 있다
	vec3 q = sheet(p);
	float size = radius * 1.5707963 / 9.0;
	vec2 at = q.xy + (vec2(fbm(p * 6.0), fbm(p * 6.0 + 5.0)) - 0.5) * 18.0;
	vec2 cell = floor(at / size);
	vec2 part = fract(at / size);
	float pick = hash(vec3(cell, q.z + 2.0));
	vec2 way = vec2(cos(pick * 3.1416), sin(pick * 3.1416));
	float ear = abs(fract(dot(at, way) / 2.0) - 0.5) * 2.0;
	float close = smoothstep(150.0, 45.0, -VERTEX.z);
	base = mix(color_a, color_b, hash(vec3(cell.y, cell.x, q.z + 5.0)));
	base = mix(base, color_c, mix(0.18, smoothstep(0.50, 0.95, ear) * 0.62, close));
	base = mix(base, color_b * 1.08, smoothstep(0.42, 0.10, ear) * smoothstep(0.50, 0.62, noise(p * 330.0)) * 0.6 * close);
	vec2 edge = min(part, 1.0 - part) * size;
	float bank = min(edge.x, edge.y);
	base = mix(color_d * (0.90 + 0.2 * noise(p * vec3(420.0, 160.0, 420.0))), base, smoothstep(1.5, 1.9, bank));
	base = mix(base, color_c * 0.72, smoothstep(0.55, 0.05, abs(bank - 2.2)) * 0.45);
#elif STYLE == 20
	// 푸른 안개를 빗으로 빗은 결. 작은 빛이 점점이 박혀 있다
	float flow = fbm(p * vec3(4.0, 7.0, 4.0) + fbm(p * 3.0) * 2.2);
	float comb = abs(fract(flow * 15.0) - 0.5) * 2.0;
	base = mix(color_a, color_b, smoothstep(0.40, 0.62, flow));
	base = mix(base, color_c, smoothstep(0.52, 0.95, comb) * 0.5);
	base = mix(base, color_d, smoothstep(0.28, 0.02, comb) * 0.26);
	vec3 grid = p * 44.0;
	vec3 cell = floor(grid);
	float dot_ = smoothstep(0.26, 0.15, length(fract(grid) - 0.5 - (vec3(hash(cell + 1.3), hash(cell + 2.7), hash(cell + 4.1)) - 0.5) * 0.4)) * step(0.90, hash(cell));
	base = mix(base, color_d, dot_ * 0.9);
	glow = dot_ * 0.75;
	shine = 0.15;
#elif STYLE == 21
	// 갈퀴로 빗은 모래: 소리가 퍼지듯 여러 곳에서 동그랗게 번진다
	base = mix(color_a, color_b, smoothstep(0.42, 0.58, broad));
	float least = 1.0e6;
	float second = 1.0e6;
	float off = 0.0;
	for (int i = 0; i < 14; i++) {
		float s = float(i);
		vec3 c = i == 0 ? symbol : RIPPLES[i].xyz;
		float here = acos(clamp(dot(p, c), -1.0, 1.0)) * radius;
		float weigh = here / RIPPLES[i].w;
		if (weigh < least) {
			second = least;
			least = weigh;
			off = here;
		} else if (weigh < second) {
			second = weigh;
		}
	}
	float rake = abs(fract(off / 2.5) - 0.5) * 2.0;
	// 두 물결이 만나는 데는 손으로 쓸어 놓은 듯 결을 지운다.
	float close = smoothstep(140.0, 40.0, -VERTEX.z) * smoothstep(1.0, 9.0, second - least);
	base = mix(base, color_c, mix(0.16, smoothstep(0.48, 0.94, rake) * 0.58, close));
	base = mix(base, vec3(1.0, 0.98, 0.93), smoothstep(0.34, 0.06, rake) * 0.30 * close);
	float moss = fbm(p * 9.0 + 8.0);
	base = mix(base, color_d * (0.92 + 0.16 * noise(p * 300.0)), smoothstep(0.605, 0.625, moss));
	base = mix(base, color_c * 0.8, smoothstep(0.585, 0.605, moss) * smoothstep(0.625, 0.605, moss) * 0.7);
#elif STYLE == 22
	// 운동회 마당: 깎은 결이 번갈아 드러난 잔디와, 하얀 가루로 그은 금
	float band = asin(clamp(p.x, -1.0, 1.0)) * radius / 10.0;
	base = mix(color_a, color_b, smoothstep(0.46, 0.54, abs(fract(band * 0.5) - 0.5) * 2.0));
	base = mix(base, color_c, smoothstep(0.62, 0.66, fine) * 0.22);
	base *= 0.94 + 0.12 * noise(p * vec3(420.0, 160.0, 420.0));
	float far_ = theta * radius;
	float off = acos(clamp(dot(p, symbol), -1.0, 1.0)) * radius;
	float chalk = max(smoothstep(0.36, 0.20, abs(far_ - 19.0)), smoothstep(0.36, 0.20, abs(off - 17.0)));
	for (int i = 0; i < 6; i++) {
		chalk = max(chalk, smoothstep(0.34, 0.18, abs(far_ - 118.0 - float(i) * 3.6)));
		chalk = max(chalk, smoothstep(0.34, 0.18, abs(far_ - 330.0 - float(i) * 3.6)));
	}
	base = mix(base, color_d, chalk * (0.70 + 0.30 * noise(p * 700.0)));
#else
	float ruled = mod(flat_place.y + sin(flat_place.x * 0.03) * 2.0, 11.0);
	base = mix(color_a, color_b, smoothstep(0.44, 0.48, broad));
	base = mix(base, color_c, smoothstep(0.34, 0.16, abs(ruled - 5.5)) * 0.42);
	float edge = smoothstep(0.5, 0.25, abs(mod(flat_place.x + 20.0, 120.0) - 12.0));
	base = mix(base, vec3(0.72, 0.33, 0.24), edge * 0.45);
#endif
	}

	// 산: 산자락에서 바위로, 꼭대기에서 눈이나 구름으로 바뀐다
	float on_hill = 0.0;
#if HILLS == 1
	for (int k = 0; k < min(hill_count, 2); k++) {
		int i = k == 0 ? close_hills.x : close_hills.y;
		float facing = dot(p, hills[i].xyz);
		if (facing < 1.0 - 0.55125 * hills[i].w * hills[i].w) {      // 산자락보다 확실히 먼 곳. acos 는 비싸서 가까울 때만 부른다
			continue;
		}
		float off = acos(clamp(facing, -1.0, 1.0)) / hills[i].w;
		float t = 1.0 - off;
		vec3 v = cross(hills[i].xyz, hill_turns[i].xyz);
		float turn = atan(dot(p, v), dot(p, hill_turns[i].xyz)) + hill_turns[i].w;
		float rag = (fine - 0.5) * 0.16 + (noise(p * 90.0) - 0.5) * 0.05;
		vec3 rock = hill_rock * (0.90 + 0.16 * smoothstep(0.46, 0.50, fbm(p * 26.0 + 3.0)));
		float cap = smoothstep(cap_from - 0.012, cap_from + 0.012, t + rag + 0.05 * sin(turn * 5.0) + 0.03 * sin(turn * 9.0 + 2.0));
		float foot = smoothstep(0.13, 0.17, t + rag);
#if HILL_KIND == 2
		foot = smoothstep(0.0, 0.30, t);
		rock = mix(base, hill_rock, 0.75);
		cap = smoothstep(cap_from - 0.22, cap_from + 0.16, t + rag * 0.4);
#elif HILL_KIND == 3
		// 켜켜이 쌓인 바위 줄무늬
		float layer = (high + (broad - 0.5) * 3.0) * 0.62;
		rock = mix(hill_rock, hill_rock * 0.74, smoothstep(0.42, 0.50, abs(fract(layer) - 0.5) * 2.0));
		rock = mix(rock, hill_cap, step(0.82, hash(vec3(floor(layer), 3.0, float(i)))) * 0.55);
#elif HILL_KIND == 4
		// 접은 자리마다 밝기가 다르고 금이 선다
		float piece = turn / 1.2566371;
		float side = abs(fract(piece) - 0.5) * 2.0;
		rock = hill_rock * (0.84 + 0.22 * hash(vec3(floor(piece), float(i), 2.0)));
		rock = mix(rock, hill_cap, smoothstep(1.0 - 0.035 / max(off, 0.08), 1.0, side) * 0.85);
		foot = smoothstep(0.045, 0.06, t);
#elif HILL_KIND == 1
		// 화산: 굳은 용암이 흘러내린 골
		rock = mix(rock, hill_cap, smoothstep(0.55, 0.62, noise(vec3(turn * 3.2, off * 2.0, float(i)))) * 0.55);
#endif
		base = mix(base, mix(rock, hill_cap * (0.95 + 0.07 * grain), cap), foot);
		on_hill = max(on_hill, foot);
	}
#endif

	// 가파른 곳은 조금 어둡게, 물가에는 젖은 모래
	vec3 world_normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float slope = clamp((1.0 - dot(world_normal, p)) * 7.0, 0.0, 1.0);
	base = mix(base, mix(color_c * 0.9, base * 0.80, on_hill), slope * 0.55);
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
		float aside = dot(p, vec3(-trails[i].y, 0.0, trails[i].x));
		if (abs(aside) > 0.05 || s > trails[i].z) {      // 길에서 8m 넘게 떨어진 곳
			continue;
		}
		float lateral = asin(aside) * radius;
		lateral += sin(s * 0.09 + float(i) * 2.0) * 1.6 * smoothstep(8.0, 30.0, s) * smoothstep(trails[i].z, trails[i].z - 22.0, s);
		float w = trails[i].w;
		float on = smoothstep(trails[i].z, trails[i].z - 0.6, s) * smoothstep(9.0, 10.0, s);
		float mask = 0.0;
#if TRAIL == 1
		float step_ = 3.1;
		float n = floor(s / step_);
		float side = mod(n, 2.0) < 0.5 ? 1.0 : -1.0;
		vec2 q = vec2(lateral - side * 0.95, mod(s, step_) - step_ * 0.5);
		float sole = length(q / vec2(0.52, 0.92) - vec2(0.0, 0.25));
		float heel = length((q + vec2(0.0, 0.95)) / vec2(0.42, 0.42));
		mask = max(smoothstep(1.0, 0.85, sole), smoothstep(1.0, 0.8, heel));
		mask *= 0.82;
#elif TRAIL == 2
		float n = floor(s / 4.6);
		vec2 q = vec2(lateral - (hash(vec3(n, float(i), 3.0)) - 0.5) * 1.6, mod(s, 4.6) - 2.3);
		mask = smoothstep(1.0, 0.92, length(q / vec2(1.9 + 0.5 * hash(vec3(n, 2.0, 1.0)), 1.6)));
#elif TRAIL == 3
		for (int k = -2; k <= 2; k++) {
			mask = max(mask, smoothstep(0.26, 0.14, abs(lateral - float(k) * 1.05)));
		}
		vec2 q = vec2(lateral - (floor(hash(vec3(floor(s / 13.0), float(i), 4.0)) * 5.0) - 2.0) * 1.05, mod(s, 13.0) - 6.5);
		mask = max(mask, smoothstep(1.0, 0.9, length(q / vec2(0.62, 0.86))));
#elif TRAIL == 4
		mask = smoothstep(0.75, 0.6, abs(lateral)) * smoothstep(0.0, 0.3, mod(s, 5.0) - 1.6) * smoothstep(0.0, 0.3, 5.0 - mod(s, 5.0));
#elif TRAIL == 5
		mask = max(smoothstep(0.34, 0.2, abs(lateral - 1.3)), smoothstep(0.34, 0.2, abs(lateral + 1.3)));
#elif TRAIL == 6
		mask = smoothstep(w, w * 0.94, abs(lateral)) * smoothstep(0.0, 0.2, mod(s, 2.2) - 0.3);
#elif TRAIL == 7
		// 구멍 네 개짜리 단추
		vec2 q = vec2(lateral, mod(s, 4.3) - 2.15);
		float r = length(q) / 1.6;
		mask = smoothstep(1.0, 0.94, r) * (1.0 - 0.34 * smoothstep(0.09, 0.03, abs(r - 0.78)));
		mask *= smoothstep(0.17, 0.25, length(abs(q) - vec2(0.42)));
#else
		mask = smoothstep(w, w * 0.86, abs(lateral + (fine - 0.5) * 1.6));
#endif
		path = max(path, mask * on);
	}
	base = mix(base, trail_color * (0.96 + 0.08 * grain), path * 0.92);

	// 놀이할 때만 나타나는 한 바퀴 길: 토성 고리처럼 나란한 홈이 팬 띠
	if (dot(lap, lap) > 0.5) {
		float off = asin(clamp(dot(p, lap), -1.0, 1.0)) * radius;
		float on = smoothstep(8.6, 8.2, abs(off)) * smoothstep(10.2, 10.8, s);
		float ringlet = noise(vec3(off * 0.9 + 40.0, 0.5, 0.5)) * 0.55 + noise(vec3(off * 2.7 + 9.0, 3.5, 0.5)) * 0.45;
		vec3 road = mix(lap_light, lap_dark, smoothstep(0.35, 0.75, ringlet) * 0.75);
		road = mix(road, lap_dark * 0.55, smoothstep(0.42, 0.24, abs(abs(off) - 5.6)));     // 카시니 틈 같은 검은 줄 둘
		road = mix(road, vec3(0.97, 0.95, 0.90), smoothstep(0.34, 0.18, abs(abs(off) - 8.0)));
		base = mix(base, road, on);
	}

	base *= 0.965 + 0.07 * grain;
	ALBEDO = base;
	ROUGHNESS = mix(0.96, 0.42, shine);
	SPECULAR = mix(0.12, 0.45, shine);
	EMISSION = color_d * glow;
	// 점토를 눌러 편 듯한 아주 얕은 굴곡
	float near = 1.0 - smoothstep(60.0, 180.0, -VERTEX.z);
	if (near > 0.0) {
		vec3 g = slope_of_noise(place * 0.55);
		NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(g, 0.0)).xyz * 0.12 * near);
	}
}
