// 그림 셰이더가 함께 쓰는 잡음 함수 모음.
// 해시는 자리를 먼저 온전한 수로 맞춘 다음 셈한다: 그러지 않으면 칸의 경계에서 값이 튀어 이음매가 보인다.
// 소수로 셈한다: 휴대폰의 그래픽 장치는 32비트 정수 곱셈이 느리다. 고르게 흩어지는지는 옛 정수 셈과 견줘 보았다(이웃한 칸끼리의 닮음 0.01 아래).

float hash(vec3 p) {
	vec3 q = fract(round(p * 10.0) * vec3(0.1618034, 0.1754878, 0.1569840));
	q += dot(q, q.yzx + 31.32);
	return fract((q.x + q.y) * q.z);
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec3(11.7, 3.1, 7.3);
		a *= 0.5;
	}
	return v / 0.94;
}

// 갈라진 판: x = 가장자리까지 거리, y = 칸마다 다른 수
vec2 plates(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	float one = 9.0;
	float two = 9.0;
	float id = 0.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			for (int z = -1; z <= 1; z++) {
				vec3 g = vec3(float(x), float(y), float(z));
				vec3 o = vec3(hash(i + g), hash(i + g + 7.1), hash(i + g + 13.7));
				float d = length(g + o - f);
				if (d < one) {
					two = one;
					one = d;
					id = hash(i + g + 3.3);
				} else if (d < two) {
					two = d;
				}
			}
		}
	}
	return vec2(two - one, id);
}

// 구덩이: x = 어두운 바닥, y = 밝은 테두리
// 구덩이의 반지름이 반 칸을 넘지 않으므로 가까운 여덟 칸만 본다. 겹친 for 셋에 continue 를 쓰면 Adreno 650 이 옮기지 못한다.
vec2 craters(vec3 p, float scale, float keep) {
	vec3 q = p * scale;
	vec3 i = floor(q);
	vec3 f = fract(q);
	vec3 near = step(0.5, f) - 1.0;
	vec2 best = vec2(0.0);
	for (float n = 0.0; n < 7.5; n += 1.0) {
		vec3 g = near + vec3(mod(n, 2.0), mod(floor(n / 2.0), 2.0), floor(n / 4.0));
		vec3 o = vec3(hash(i + g), hash(i + g + 7.1), hash(i + g + 13.7));
		float size = 0.15 + 0.26 * hash(i + g + 5.5);
		float d = length(g + o - f) / size + (hash(i + g + 21.3) < keep ? 9.0 : 0.0);
		best.x = max(best.x, smoothstep(0.95, 0.73, d));
		best.y = max(best.y, smoothstep(0.79, 0.96, d) * smoothstep(1.23, 1.0, d));
	}
	return best;
}

// 하트 모양까지의 거리(안쪽이 음수)
float heart(vec2 q) {
	q.x = abs(q.x);
	if (q.y + q.x > 1.0) {
		vec2 e = q - vec2(0.25, 0.75);
		return sqrt(dot(e, e)) - 0.35355;
	}
	vec2 u = q - vec2(0.0, 1.0);
	vec2 v = q - 0.5 * max(q.x + q.y, 0.0);
	return sqrt(min(dot(u, u), dot(v, v))) * sign(q.x - q.y);
}
