shader_type spatial;
// 소인이 찍힌 착륙장. 도장 잉크는 고르지 않게 묻는다.
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

uniform sampler2D mark : filter_linear_mipmap_anisotropic, repeat_disable, hint_default_transparent;
uniform vec3 clay : source_color = vec3(0.93, 0.91, 0.85);
uniform vec3 ink : source_color = vec3(0.78, 0.204, 0.161);
uniform float radius = 10.8;
varying vec3 place;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	place = VERTEX;
}

void fragment() {
	vec2 q = place.xz;
	vec3 base = clay * (0.97 + 0.05 * noise(q * 1.3) + 0.02 * noise(q * 6.0));
	base *= mix(0.72, 1.0, smoothstep(-0.5, 0.35, place.y));
	float shape = texture(mark, q / (radius * 2.0) + 0.5).a * step(0.2, place.y);
	float worn = 0.80 + 0.26 * noise(q * 2.4) - 0.34 * smoothstep(0.62, 0.86, noise(q * 5.5 + 9.0));
	ALBEDO = mix(base, ink * (0.95 + 0.1 * noise(q * 9.0)), clamp(shape * worn, 0.0, 1.0));
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
}
