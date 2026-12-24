shader_type spatial;
// 팽이판. 목성처럼 밝은 띠와 어두운 띠가 서로 반대로 흐른다. 무늬가 흐르는 쪽이 곧 바람이 부는 쪽이다.
render_mode diffuse_lambert_wrap, specular_schlick_ggx;
#include "res://scenes/common/shaders/noise.gdshaderinc"

uniform float reach = 8.6;        // 판의 반지름(m)
uniform float bands = 5.0;
uniform float wind = 3.4;         // 바람 빠르기(m/s)
uniform vec3 light_a : source_color = vec3(0.96, 0.91, 0.79);
uniform vec3 light_b : source_color = vec3(1.0, 0.98, 0.94);
uniform vec3 dark_a : source_color = vec3(0.80, 0.55, 0.36);
uniform vec3 dark_b : source_color = vec3(0.66, 0.36, 0.22);
varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float row = (at.z + reach) / (2.0 * reach) * bands;
	row += 0.10 * sin(at.x * 0.9 + TIME * 0.5) + 0.05 * sin(at.x * 2.3 - TIME * 0.8);
	float number = clamp(floor(row), 0.0, bands - 1.0);
	float inside = fract(row);
	float way = mod(number, 2.0) < 0.5 ? 1.0 : -1.0;
	float dark = mod(number, 2.0) < 0.5 ? 0.0 : 1.0;
	float flow = at.x - way * wind * TIME;
	float streak = fbm(vec3(flow * 0.42, at.z * 2.6, number * 7.0));
	vec3 pale = mix(light_a, light_b, smoothstep(0.42, 0.60, streak));
	vec3 deep = mix(dark_a, dark_b, smoothstep(0.42, 0.62, streak));
	vec3 base = mix(pale, deep, dark);
	base = mix(base, mix(light_b, dark_b, dark * 0.0), smoothstep(0.07, 0.03, min(inside, 1.0 - inside)) * 0.8);
	ALBEDO = base * (0.97 + 0.06 * noise(at * 26.0));
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
}
