shader_type spatial;
// 우리 은하를 바깥에서 본 모습(막대 나선, 모형). 별 하나하나가 아니라 빛의 무늬로 그린다.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;

uniform float strength = 1.0;
uniform float turns = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float cloud(vec2 p) {
	return noise(p) * 0.5 + noise(p * 2.1 + 3.7) * 0.3 + noise(p * 4.3 + 9.1) * 0.2;
}

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float r = length(q);
	float a = atan(q.y, q.x) + turns;
	float disc = smoothstep(1.0, 0.25, r);
	float wind = log(max(r, 0.02)) * 4.3;
	float arms = pow(0.5 + 0.5 * cos((a + wind) * 2.0), 2.2);
	float minor = pow(0.5 + 0.5 * cos((a + wind + 0.8) * 2.0), 5.0) * 0.45;
	float puff = cloud(q * 9.0 + vec2(cos(a), sin(a)));
	float light = disc * (0.10 + (arms + minor) * (0.35 + 0.9 * puff));
	// 가운데 막대와 부푼 곳
	vec2 bar = mat2(vec2(0.89, -0.45), vec2(0.45, 0.89)) * q;
	float core = exp(-dot(q, q) * 42.0) * 1.5 + exp(-(bar.x * bar.x * 18.0 + bar.y * bar.y * 160.0)) * 0.7;
	float dark = smoothstep(0.50, 0.72, cloud(q * 13.0 + 5.0)) * arms * 0.5 * smoothstep(0.12, 0.3, r);
	vec3 blue = vec3(0.50, 0.66, 0.95);
	vec3 warm = vec3(1.0, 0.82, 0.58);
	vec3 color = mix(warm, blue, smoothstep(0.08, 0.5, r)) * light * (1.0 - dark) + warm * core;
	float knots = step(0.965, hash(floor(q * 62.0))) * arms * disc * step(0.2, r);
	color += vec3(1.0, 0.55, 0.6) * knots * 0.35;
	float specks = step(0.985, hash(floor(q * 170.0) + 3.0)) * disc;
	color += vec3(0.9, 0.93, 1.0) * specks * 0.35;
	ALBEDO = color * strength;
}
