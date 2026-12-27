// 절차 생성 별하늘. 장식용 배경이며 실제 별 위치가 아니다.
shader_type sky;

uniform float star_brightness = 1.0;
uniform vec3 horizon_color : source_color = vec3(0.0);
uniform vec3 zenith_color : source_color = vec3(0.0);
uniform float haze = 0.0; // 0 이면 우주, 1 이면 대기가 있는 하늘
uniform vec3 band_axis = vec3(0.35, 0.86, 0.37);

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

vec3 star_layer(vec3 direction, float scale, float threshold) {
	vec3 grid = direction * scale;
	vec3 cell = floor(grid);
	float chance = hash(cell);
	if (chance < threshold) {
		return vec3(0.0);
	}
	vec3 offset = vec3(hash(cell + 1.3), hash(cell + 2.7), hash(cell + 4.1)) - 0.5;
	float distance_to_star = length(fract(grid) - 0.5 - offset * 0.6);
	float glow = smoothstep(0.16, 0.0, distance_to_star);
	float tint = hash(cell + 9.2);
	vec3 color = mix(vec3(0.75, 0.84, 1.0), vec3(1.0, 0.88, 0.72), tint);
	return color * glow * (0.35 + 1.4 * (chance - threshold) / (1.0 - threshold));
}

void sky() {
	vec3 direction = normalize(EYEDIR);
	vec3 stars = star_layer(direction, 120.0, 0.972) + star_layer(direction, 260.0, 0.975) * 0.7
			+ star_layer(direction, 520.0, 0.982) * 0.45;
	float band = exp(-pow(dot(direction, normalize(band_axis)) * 3.2, 2.0));
	float clouds = noise(direction * 5.0) * 0.6 + noise(direction * 13.0) * 0.4;
	vec3 milky = vec3(0.085, 0.095, 0.14) * band * (0.35 + clouds);
	vec3 space = (stars + milky) * star_brightness;
	float height = clamp(direction.y, 0.0, 1.0);
	vec3 air = mix(horizon_color, zenith_color, pow(height, 0.55));
	COLOR = mix(space, air + space * 0.15, haze);
}
