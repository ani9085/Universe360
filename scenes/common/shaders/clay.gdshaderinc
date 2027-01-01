// 점토 재질의 몸통. clay.gdshader 는 그대로, clay_clear.gdshader 는 CLEAR 를 켜고 쓴다.
#ifdef CLEAR
uniform float clear : hint_range(0.0, 1.0) = 0.0;        // 1 이면 아주 안 보인다
#endif
uniform vec3 shade_tint : source_color = vec3(0.60, 0.42, 0.44);
uniform float print_strength : hint_range(0.0, 0.4) = 0.10;
uniform float print_scale = 9.0;
uniform float rough : hint_range(0.0, 1.0) = 0.66;
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float warm_glow : hint_range(0.0, 4.0) = 0.0;
// 꽃과 갈대: 곁에 선 이들의 자리(xyz)와 몸 너비(w). 0 이면 그대로 서 있다. 행성의 가운데가 원점이다.
uniform int tread_count = 0;
uniform vec4 treads[8];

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
	if (tread_count > 0) {
		vec3 root = MODEL_MATRIX[3].xyz;
		vec3 up = normalize(root);
		// 한 포기가 뿌리를 축으로 통째로 눕는다. 바로 밟고 서면 제 옆쪽으로 눕는다.
		vec3 lean = vec3(0.0);
		for (int i = 0; i < tread_count; i++) {
			vec3 gap = root - treads[i].xyz;
			gap -= up * dot(gap, up);
			float far = length(gap);
			vec3 aside = far > 0.3 ? gap / far : normalize(MODEL_MATRIX[0].xyz);
			lean += aside * (1.0 - smoothstep(treads[i].w * 0.45, treads[i].w * 1.3, far));
		}
		float much = min(length(lean), 1.0);
		if (much > 0.001) {
			mat3 turn = mat3(MODEL_MATRIX);
			float size = length(turn[0]);
			vec3 off = turn * VERTEX;
			vec3 axis = cross(up, normalize(lean));
			float angle = much * 1.25 * smoothstep(0.0, 0.7, dot(off, up));
			float c = cos(angle);
			float s = sin(angle);
			off = off * c + cross(axis, off) * s + axis * dot(axis, off) * (1.0 - c);
			vec3 facing = turn * NORMAL;
			facing = facing * c + cross(axis, facing) * s + axis * dot(axis, facing) * (1.0 - c);
			VERTEX = (transpose(turn) * off) / (size * size);
			NORMAL = normalize(transpose(turn) * facing);
		}
	}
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
#ifdef CLEAR
	ALPHA = 1.0 - clear;
#endif
}
