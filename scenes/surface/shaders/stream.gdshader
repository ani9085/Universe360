shader_type spatial;
// 강과 호수. UV = 강을 가로지른 자리와 따라 내려간 자리(m), COLOR.r = 가운데 1, 가장자리 0
// kind 0 물 1 메탄 2 용암 3 뽀얀 강(구름·실·밀랍) 4 별빛 5 먹물 6 빙하 7 언 강
render_mode specular_schlick_ggx, cull_disabled;
#include "res://scenes/common/shaders/noise.gdshaderinc"

uniform int kind = 0;
uniform vec3 deep : source_color = vec3(0.1, 0.3, 0.4);
uniform vec3 light : source_color = vec3(0.4, 0.7, 0.8);
uniform float wide = 10.0;
uniform float still = 0.0;

void fragment() {
	float edge = COLOR.r;
	float pace = kind == 2 ? 0.55 : (kind == 1 ? 1.0 : (kind == 3 ? 1.1 : (kind == 4 ? 0.8 : 2.4)));
	float slide = still > 0.5 ? TIME * 0.12 : -TIME * pace;
	vec2 at = UV;
	vec3 q = vec3(at.x * 0.42, (at.y + slide) * (still > 0.5 ? 0.42 : 0.13), still * TIME * 0.10);
	float broad = noise(q);
	float fine = noise(q * 2.3 + 7.0);
	float near = smoothstep(260.0, 60.0, -VERTEX.z);
	ROUGHNESS = 0.3;
	SPECULAR = 0.5;
	if (kind == 2) {
		// 식은 딱지가 떠내려가고 그 틈으로 붉은 속이 비친다
		vec2 plate = plates(vec3(at.x * 0.24, (at.y + slide) * 0.24, 3.0 + still * TIME * 0.02));
		float crust = smoothstep(0.05, 0.13, plate.x) * smoothstep(0.30, 0.38, plate.y + (1.0 - edge) * 0.25);
		vec3 glow = mix(deep * 1.5, light, smoothstep(0.30, 0.72, broad * 0.6 + fine * 0.4));
		vec3 cold = deep * mix(0.28, 0.42, fine);
		ALBEDO = mix(glow, cold, crust) * 0.5;
		EMISSION = mix(glow * 1.25, cold * 0.35, crust);
		ROUGHNESS = 0.8;
		SPECULAR = 0.2;
	} else if (kind == 3) {
		float bend = at.x * 0.55 + (broad - 0.5) * 5.0 + (fine - 0.5) * 1.6;
		float lane = abs(fract(bend * 0.34) - 0.5) * 2.0;
		vec3 base = mix(deep, light, smoothstep(0.30, 0.42, lane) * 0.55 + smoothstep(0.72, 0.80, lane) * 0.45);
		ALBEDO = mix(light, base, smoothstep(0.02, 0.22, edge));
		ROUGHNESS = 0.75;
	} else if (kind == 4) {
		// 별빛 강: 어두운 물에 별이 흘러간다
		float milk = smoothstep(0.38, 0.72, broad * 0.65 + fine * 0.35);
		vec3 base = mix(deep, mix(deep, light, 0.42), milk);
		vec2 grid = vec2(at.x, at.y + slide) * 0.62;
		vec2 cell = floor(grid);
		vec2 off = fract(grid) - 0.5 - (vec2(hash(vec3(cell, 1.0)), hash(vec3(cell, 2.0))) - 0.5) * 0.6;
		float size = 0.05 + 0.13 * hash(vec3(cell, 3.0));
		float star = smoothstep(size, size * 0.35, length(off)) * step(0.42, hash(vec3(cell, 4.0)));
		star *= 0.55 + 0.45 * sin(TIME * (1.0 + 2.0 * hash(vec3(cell, 5.0))) + 6.28 * hash(vec3(cell, 6.0)));
		ALBEDO = mix(base, light, 0.25 * smoothstep(0.16, 0.02, edge));
		EMISSION = base * 0.35 + mix(light, vec3(1.0, 0.95, 0.78), hash(vec3(cell, 7.0))) * star * 1.5 * near;
		ROUGHNESS = 0.2;
	} else if (kind == 6) {
		// 빙하: 가운데가 더 빨리 흘러 활처럼 휜 줄무늬와 푸른 틈
		float bow = at.y - 0.055 * (wide * wide * 0.25 - at.x * at.x) + (noise(vec3(at * 0.12, 4.0)) - 0.5) * 5.0;
		float band = abs(fract(bow / 9.0) - 0.5) * 2.0;
		float crack = smoothstep(0.10, 0.03, abs(fract(bow / 9.0) - 0.5)) * smoothstep(0.35, 0.60, noise(vec3(at.x * 0.20, floor(bow / 9.0) * 3.0, 1.0)));
		vec3 base = mix(mix(deep, light, 0.62), light, smoothstep(0.35, 0.65, band));
		base = mix(base, mix(deep, light, 0.35), smoothstep(0.52, 0.60, noise(vec3(at * 0.30, 9.0))) * 0.35);
		base = mix(base, deep * 0.82, crack);
		// 가장자리에 실려 온 흙
		base = mix(base, base * vec3(0.80, 0.76, 0.72), smoothstep(0.20, 0.06, edge + (fine - 0.5) * 0.12));
		ALBEDO = base;
		ROUGHNESS = 0.32;
	} else if (kind == 7) {
		vec2 plate = plates(vec3(at * 0.16, 5.0));
		float lines = smoothstep(0.035, 0.012, plate.x);
		vec2 small = plates(vec3(at * 0.42, 2.0));
		vec3 base = mix(mix(deep, light, 0.45), mix(deep, light, 0.75), smoothstep(0.42, 0.50, noise(vec3(at * 0.18, 8.0))));
		base = mix(base, light, lines * 0.95);
		base = mix(base, light, smoothstep(0.03, 0.01, small.x) * 0.30 * near);
		ALBEDO = mix(light, base, smoothstep(0.04, 0.24, edge + (fine - 0.5) * 0.14));
		ROUGHNESS = 0.10;
		SPECULAR = 0.7;
	} else {
		float flow = broad * 0.6 + fine * 0.4;
		vec3 base = mix(deep, light, smoothstep(0.42, 0.50, flow) * 0.34 + smoothstep(0.58, 0.62, flow) * 0.26);
		float streak = smoothstep(0.66, 0.69, flow) * smoothstep(0.78, 0.74, flow);
		vec3 foam = kind == 0 ? mix(light, vec3(1.0), 0.72) : mix(light, vec3(1.0), 0.22);
		base = mix(base, foam, streak * (kind == 0 ? 0.75 : 0.35));
		float lap = edge + (noise(vec3(at.x * 0.3, (at.y + slide * 0.35) * 0.35, 2.0)) - 0.5) * 0.20;
		base = mix(foam, base, smoothstep(0.07, 0.12, lap));
		ALBEDO = base;
		ROUGHNESS = kind == 0 ? 0.24 : 0.12;
	}
}
