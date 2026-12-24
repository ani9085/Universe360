shader_type spatial;
// 점토 인형 재질: 꼭짓점 색(sRGB) + 알파에 구운 그늘. 빛이 부드럽게 감기고 손자국이 아주 얕게 남는다.
render_mode cull_back, diffuse_lambert_wrap, specular_schlick_ggx;

uniform vec3 shade_tint : source_color = vec3(0.60, 0.42, 0.44);
uniform float print_strength : hint_range(0.0, 0.4) = 0.10;
uniform float print_scale = 9.0;
uniform float rough : hint_range(0.0, 1.0) = 0.66;
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float warm_glow : hint_range(0.0, 4.0) = 0.0;

varying vec3 local;

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	COLOR.rgb = to_linear(COLOR.rgb);
	local = VERTEX;
}

void fragment() {
	float ao = COLOR.a;
	vec3 base = COLOR.rgb * tint.rgb;
	ALBEDO = base * mix(shade_tint, vec3(1.0), smoothstep(0.05, 0.95, ao));
	AO = mix(0.35, 1.0, ao);
	AO_LIGHT_AFFECT = 0.45;
	ROUGHNESS = rough;
	SPECULAR = 0.32;
	RIM = 0.28;
	RIM_TINT = 0.65;
	float near = 1.0 - smoothstep(18.0, 60.0, -VERTEX.z);
	if (near > 0.0 && print_strength > 0.0) {
		vec3 q = local * print_scale;
		float e = 0.35;
		float n0 = noise(q);
		vec3 g = vec3(noise(q + vec3(e, 0, 0)) - n0, noise(q + vec3(0, e, 0)) - n0, noise(q + vec3(0, 0, e)) - n0) / e;
		NORMAL = normalize(NORMAL - (VIEW_MATRIX * MODEL_MATRIX * vec4(g, 0.0)).xyz * print_strength * near / max(length(MODEL_MATRIX[0].xyz), 0.001));
	}
	EMISSION = base * warm_glow;
}
