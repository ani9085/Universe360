shader_type spatial;
// 바깥에서 본 막대 나선 은하(모형). 별 하나하나가 아니라 빛의 무늬로 그린다.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;

uniform float strength = 1.0;
uniform float turns = 0.0;
uniform float detail = 1.0;            // 분홍 성운과 밝은 별무리. 아주 가까이에서는 끈다.

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = x - i;
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// 겹칠 때마다 돌려서 바둑판 결이 드러나지 않게 한다.
float cloud(vec2 p) {
	const mat2 turn = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	float sum = noise(p) * 0.46;
	p = turn * p * 2.07 + 17.3;
	sum += noise(p) * 0.27;
	p = turn * p * 2.11 + 5.9;
	sum += noise(p) * 0.16;
	p = turn * p * 2.03 + 11.1;
	return sum + noise(p) * 0.11;
}

// 칸마다 하나씩 흩뿌린 둥근 점
float beads(vec2 p, float keep, float size) {
	vec2 cell = floor(p);
	float chance = hash(cell + 3.7);
	if (chance < keep) {
		return 0.0;
	}
	vec2 off = (vec2(hash(cell + 11.3), hash(cell + 27.9)) - 0.5) * 0.5;
	float r = length(p - cell - 0.5 - off) / (size * mix(0.5, 1.0, hash(cell + 41.0)));
	return pow(max(1.0 - r * r, 0.0), 2.0);
}

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float r = length(q);
	float a = atan(q.y, q.x) + turns;
	float disc = smoothstep(1.0, 0.25, r);
	float wind = log(max(r, 0.02)) * 4.3;
	float ruffle = (cloud(q * 5.0 + 2.0) - 0.5) * 0.9;
	float arms = pow(0.5 + 0.5 * cos((a + wind + ruffle * 0.5) * 2.0), 2.2);
	float minor = pow(0.5 + 0.5 * cos((a + wind + 0.8 + ruffle) * 2.0), 5.0) * 0.45;
	float puff = cloud(q * 9.0 + 4.0);
	float light = disc * (0.09 + (arms + minor) * (0.28 + 0.95 * puff));
	// 가운데 막대와 부푼 곳
	vec2 bar = mat2(vec2(0.89, -0.45), vec2(0.45, 0.89)) * q;
	float core = exp(-dot(q, q) * 46.0) * 1.05 + exp(-(bar.x * bar.x * 18.0 + bar.y * bar.y * 170.0)) * 0.55;
	float dark = smoothstep(0.46, 0.66, cloud(q * 12.0 + 31.0)) * arms * 0.62 * smoothstep(0.10, 0.28, r);
	vec3 blue = vec3(0.46, 0.63, 0.95);
	vec3 warm = vec3(1.0, 0.80, 0.55);
	vec3 color = mix(warm, blue, smoothstep(0.08, 0.5, r)) * light * (1.0 - dark) + warm * core;
	float inside = arms * disc * smoothstep(0.14, 0.24, r) * detail;
	color += vec3(1.0, 0.42, 0.50) * beads(q * 46.0, 0.80, 0.30) * inside * 0.55;
	color += vec3(0.72, 0.86, 1.0) * beads(q * 74.0 + 9.0, 0.82, 0.26) * inside * 0.60;
	color += vec3(0.95, 0.94, 0.90) * beads(q * 150.0 + 21.0, 0.86, 0.24) * disc * detail * 0.5;
	ALBEDO = color * strength;
}
