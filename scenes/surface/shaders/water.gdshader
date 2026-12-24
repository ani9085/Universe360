shader_type spatial;
// 바다·메탄 호수·용암. kind 0 물, 1 메탄, 2 용암
render_mode specular_schlick_ggx, cull_back;
#include "res://scenes/common/shaders/noise.gdshaderinc"

uniform int kind = 0;
uniform vec3 deep : source_color = vec3(0.1, 0.3, 0.4);
uniform vec3 light : source_color = vec3(0.4, 0.7, 0.8);
varying vec3 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	float pace = kind == 0 ? 0.35 : (kind == 1 ? 0.10 : 0.06);
	vec3 q = place * 0.075;
	float swell = noise(q + vec3(0.0, TIME * pace, 0.0)) * 0.6 + noise(q * 2.7 - vec3(TIME * pace * 0.7, 0.0, 0.0)) * 0.4;
	float face = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	if (kind == 2) {
		float crust = smoothstep(0.42, 0.58, swell);
		ALBEDO = mix(light, deep, crust) * 0.4;
		EMISSION = mix(light * 1.5, deep * 0.35, crust);
		ROUGHNESS = 0.8;
	} else {
		float crest = smoothstep(0.60, 0.62, swell) * smoothstep(0.67, 0.65, swell);
		ALBEDO = mix(deep, light, clamp(pow(face, 2.0) * 0.8 + swell * 0.28, 0.0, 1.0));
		ALBEDO = mix(ALBEDO, mix(light, vec3(1.0), 0.55), crest * (kind == 0 ? 0.6 : 0.15));
		ROUGHNESS = kind == 0 ? 0.28 : 0.12;
		SPECULAR = 0.55;
	}
}
