shader_type spatial;
// 관측 가능한 우주의 벽: 우주배경복사의 얼룩을 흉내 낸 무늬(모형). 안쪽 벽만 그려 속이 들여다보인다.
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, fog_disabled, blend_mix;
#include "res://scenes/common/shaders/noise.gdshaderinc"

uniform float strength = 1.0;
uniform vec3 cold : source_color = vec3(0.157, 0.357, 0.604);
uniform vec3 warm : source_color = vec3(0.78, 0.36, 0.20);
uniform vec3 paper : source_color = vec3(0.90, 0.95, 0.98);
varying vec3 way;

void vertex() {
	way = VERTEX;
}

void fragment() {
	vec3 d = normalize(way);
	float spots = noise(d * 7.0) * 0.40 + noise(d * 17.0 + 4.0) * 0.34 + noise(d * 38.0 + 9.0) * 0.26;
	float value = (spots - 0.5) * 3.4;
	vec3 ink = value < 0.0 ? mix(paper, cold, clamp(-value, 0.0, 1.0)) : mix(paper, warm, clamp(value, 0.0, 1.0));
	float rim = 1.0 - abs(dot(normalize(NORMAL), VIEW));
	ALBEDO = ink * (0.32 + 0.4 * rim);
	ALPHA = strength * (0.42 + 0.5 * rim);
}
