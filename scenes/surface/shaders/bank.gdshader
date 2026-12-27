shader_type spatial;
// 강둑의 조약돌과 마른 강바닥. COLOR.r 1 이면 둑, 0 이면 바닥
render_mode diffuse_lambert_wrap, specular_schlick_ggx, cull_disabled;
#include "res://scenes/common/shaders/noise.gdshaderinc"

uniform vec3 stone_a : source_color = vec3(0.8);
uniform vec3 stone_b : source_color = vec3(0.6);
uniform vec3 bed : source_color = vec3(0.5);
uniform vec3 bed_light : source_color = vec3(0.7);
uniform float frost = 0.0;
varying vec3 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	vec2 cell = plates(place * 0.62);
	vec3 stone = mix(stone_a, stone_b, smoothstep(0.35, 0.65, cell.y));
	stone = mix(stone, stone_a * 1.08, step(0.86, cell.y));
	stone *= mix(0.62, 1.0, smoothstep(0.02, 0.16, cell.x));
	stone *= 1.0 + 0.07 * smoothstep(0.12, 0.34, cell.x);
	vec2 small = plates(vec3(UV * 0.30, 6.0));
	float wave = sin(UV.y * 0.55 + sin(UV.x * 0.8) * 1.4 + noise(vec3(UV * 0.12, 1.0)) * 7.0);
	vec3 sand = mix(bed, bed_light, smoothstep(0.1, 0.5, wave) * 0.55);
	sand = mix(sand, stone, step(0.80, small.y) * smoothstep(0.04, 0.10, small.x));
	ALBEDO = mix(sand, stone, smoothstep(0.35, 0.75, COLOR.r));
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
