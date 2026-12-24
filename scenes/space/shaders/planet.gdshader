// 절차 생성 행성 표면. 텍스처 파일 없이 잡음 함수만으로 그린다(자체 제작).
// 조명은 태양 위치(sun_position)에서 오는 빛을 직접 계산한다.
shader_type spatial;
render_mode unshaded;

uniform int style = 0; // 0 암석, 1 지구형, 2 가스 띠, 3 얼음 거대행성, 4 두꺼운 구름
uniform vec3 color_a : source_color = vec3(0.5);
uniform vec3 color_b : source_color = vec3(0.7);
uniform vec3 color_c : source_color = vec3(0.3);
uniform float seed = 0.0;
uniform float band_count = 9.0;
uniform float spin = 0.02;
uniform vec3 sun_position = vec3(0.0);
uniform float ambient = 0.14;
uniform float toon = 0.8; // 1 에 가까울수록 만화처럼 밝기를 계단식으로 나눈다
uniform float atmosphere = 0.0;
uniform vec3 atmosphere_color : source_color = vec3(0.4, 0.6, 1.0);
uniform float flat_light = 0.0; // 1 이면 조명을 무시하고 고르게 밝힌다(항성 지도 표식용)

varying vec3 local_position;
varying vec3 world_position;
varying vec3 world_normal;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.71, 0.113, 0.419));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1.0, 0.0, 0.0)), f.x),
			mix(hash(i + vec3(0.0, 1.0, 0.0)), hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(hash(i + vec3(0.0, 0.0, 1.0)), hash(i + vec3(1.0, 0.0, 1.0)), f.x),
			mix(hash(i + vec3(0.0, 1.0, 1.0)), hash(i + vec3(1.0, 1.0, 1.0)), f.x), f.y),
		f.z);
}

float fbm(vec3 p) {
	float value = 0.0;
	float amplitude = 0.5;
	for (int i = 0; i < 5; i++) {
		value += amplitude * noise(p);
		p = p * 2.03 + vec3(11.7, 3.1, 7.3);
		amplitude *= 0.5;
	}
	return value;
}

void vertex() {
	local_position = VERTEX;
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 p = normalize(local_position);
	float angle = TIME * spin;
	p = vec3(p.x * cos(angle) - p.z * sin(angle), p.y, p.x * sin(angle) + p.z * cos(angle));
	vec3 base;
	if (style == 0) {
		float terrain = fbm(p * 2.6 + seed);
		float detail = fbm(p * 9.0 + seed * 1.7);
		base = mix(color_a, color_b, smoothstep(0.38, 0.62, terrain));
		base = mix(base, color_c, smoothstep(0.52, 0.72, detail) * 0.55);
		float pits = smoothstep(0.62, 0.66, noise(p * 14.0 + seed * 3.1));
		base *= 1.0 - pits * 0.22;
	} else if (style == 1) {
		float continents = fbm(p * 2.1 + seed);
		float land = smoothstep(0.5, 0.55, continents);
		vec3 ocean = mix(color_a * 0.55, color_a, fbm(p * 6.0 + 2.0));
		vec3 ground = mix(color_b, color_c, fbm(p * 5.0 + 9.0));
		base = mix(ocean, ground, land);
		float ice = smoothstep(0.8, 0.9, abs(p.y) + continents * 0.12);
		base = mix(base, vec3(0.93, 0.96, 1.0), ice);
		float clouds = smoothstep(0.52, 0.72, fbm(p * 3.6 + vec3(TIME * 0.006, 0.0, seed * 0.5)));
		base = mix(base, vec3(1.0), clouds * 0.75);
	} else if (style == 2) {
		float warp = fbm(p * vec3(2.2, 7.0, 2.2) + seed);
		float bands = sin((p.y + warp * 0.13) * band_count * 3.14159) * 0.5 + 0.5;
		base = mix(color_a, color_b, smoothstep(0.25, 0.75, bands));
		float storms = smoothstep(0.58, 0.82, fbm(p * vec3(3.0, 15.0, 3.0) + seed * 2.0));
		base = mix(base, color_c, storms * 0.5);
	} else if (style == 3) {
		float bands = sin(p.y * band_count * 3.14159 + fbm(p * 2.5 + seed) * 1.4) * 0.5 + 0.5;
		base = mix(color_a, color_b, bands * 0.45);
		base = mix(base, color_c, smoothstep(0.65, 1.0, abs(p.y)) * 0.35);
	} else {
		float swirl = fbm(p * vec3(2.4, 5.5, 2.4) + vec3(seed, p.y * 1.8, TIME * 0.004));
		base = mix(color_a, color_b, smoothstep(0.32, 0.68, swirl));
		base = mix(base, color_c, smoothstep(0.6, 0.85, fbm(p * 7.0 + seed)) * 0.3);
	}
	vec3 normal = normalize(world_normal);
	vec3 to_sun = normalize(sun_position - world_position);
	float light = smoothstep(-0.1, 0.4, dot(normal, to_sun));
	light = mix(light, floor(light * 3.0 + 0.5) / 3.0, toon);
	light = mix(light, 1.0, flat_light);
	vec3 lit = base * (ambient + (1.0 - ambient) * light);
	vec3 to_camera = normalize(CAMERA_POSITION_WORLD - world_position);
	float rim = pow(1.0 - max(dot(normal, to_camera), 0.0), 3.0);
	lit += atmosphere_color * rim * atmosphere * (0.2 + 0.8 * light);
	ALBEDO = lit;
}
