shader_type spatial;
// 하늘 지붕. 보는 이의 위쪽(up)을 기준으로 공기 색을 칠하고, 해가 낮으면 지평선이 물든다.
// 별과 천체는 따로 그린다. 여기서는 은은한 은하수 띠와 아주 작은 먼지별만 보탠다(장식).
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://scenes/common/shaders/noise.gdshaderinc"

uniform vec3 zenith : source_color = vec3(0.01, 0.02, 0.05);
uniform vec3 horizon : source_color = vec3(0.02, 0.04, 0.09);
uniform vec3 below : source_color = vec3(0.01, 0.015, 0.03);
uniform vec3 dusk : source_color = vec3(0.95, 0.6, 0.4);
uniform float dusk_amount = 0.0;
uniform vec3 up = vec3(0.0, 1.0, 0.0);
uniform float dip = 0.0;        // 꼬마 행성이라 지평선이 눈높이보다 아래에 있다(그 각도의 사인)
uniform float height = 1.0;     // 공기층이 덮는 높이. 얇은 공기는 지평선에만 깔린다
uniform vec3 sun = vec3(0.0, 1.0, 0.0);
uniform vec3 band_axis = vec3(0.35, 0.86, 0.37);
uniform vec3 band_center = vec3(1.0, 0.0, 0.0);
uniform vec3 band_color : source_color = vec3(0.32, 0.37, 0.46);
uniform float band = 1.0;
uniform float dust = 1.0;
uniform float curtain = 0.0;   // 초록 빛줄기(오로라)
varying vec3 way;

float speck(vec3 d, float scale, float keep) {
	vec3 grid = d * scale;
	vec3 cell = floor(grid);
	float chance = hash(cell);
	if (chance < keep) {
		return 0.0;
	}
	vec3 off = (vec3(hash(cell + 1.3), hash(cell + 2.7), hash(cell + 4.1)) - 0.5) * 0.6;
	return smoothstep(0.15, 0.0, length(fract(grid) - 0.5 - off)) * (chance - keep) / (1.0 - keep);
}

void vertex() {
	way = VERTEX;
}

void fragment() {
	vec3 d = normalize(way);
	float high = (dot(d, up) + dip) / (1.0 + dip);
	// 은하수
	float off = dot(d, normalize(band_axis));
	float cloud = noise(d * 6.0) * 0.55 + noise(d * 15.0) * 0.3 + noise(d * 37.0) * 0.15;
	float lane = smoothstep(0.02, 0.10, abs(off + (cloud - 0.5) * 0.12));
	float width = mix(0.16, 0.30, pow(max(dot(d, normalize(band_center)), 0.0), 2.0));
	float glow = exp(-pow(off / width, 2.0)) * (0.25 + cloud) * mix(0.35, 1.0, lane);
	glow *= 0.55 + 0.75 * pow(max(dot(d, normalize(band_center)), 0.0), 3.0);
	vec3 space = band_color * glow * band * 0.55;
	space += vec3(0.75, 0.82, 0.95) * (speck(d, 170.0, 0.975) * 0.5 + speck(d, 330.0, 0.98) * 0.32) * dust;
	// 공기
	float t = clamp(high / height, 0.0, 1.0);
	vec3 air = mix(horizon, zenith, pow(t, 0.55));
	float toward = max(dot(normalize(d - up * dot(d, up)), normalize(sun - up * dot(sun, up) + vec3(0.00001))), 0.0);
	air = mix(air, dusk, dusk_amount * exp(-t * 4.0) * (0.35 + 0.65 * toward * toward));
	air = mix(air, below, smoothstep(0.0, -0.4, high));
	vec3 color = air + space;
	if (curtain > 0.0) {
		vec3 side = normalize(cross(up, vec3(0.31, 0.17, 0.93)));
		float a = atan(dot(d, side), dot(d, cross(side, up)));
		float ripple = noise(vec3(a * 5.0 + noise(vec3(a * 2.0, TIME * 0.05, 0.0)) * 3.0, TIME * 0.12, 0.0));
		float folds = pow(ripple, 2.2) * (0.6 + 0.4 * noise(vec3(a * 60.0, TIME * 0.4, 3.0)));
		float veil = smoothstep(0.08, 0.2, high) * smoothstep(0.75, 0.22, high) * folds;
		color += mix(vec3(0.16, 0.85, 0.55), vec3(0.2, 0.55, 0.8), smoothstep(0.2, 0.6, high)) * veil * curtain * 0.5;
	}
	ALBEDO = color;
}
