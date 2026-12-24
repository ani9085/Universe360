// 그림 셰이더가 함께 쓰는 잡음 함수 모음.
// 해시는 정수로 셈한다: 소수로 셈하면 칸의 경계에서 값이 튀어 이음매가 보인다.

float hash(vec3 p) {
	ivec3 q = ivec3(round(p * 10.0));
	uint h = uint(q.x) * 1597334677u ^ uint(q.y) * 3812015801u ^ uint(q.z) * 2798796415u;
	h = (h ^ (h >> 15u)) * 2246822519u;
	h = (h ^ (h >> 13u)) * 3266489917u;
	return float((h ^ (h >> 16u)) & 16777215u) / 16777215.0;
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
vec2 craters(vec3 p, float scale, float keep) {
	vec3 q = p * scale;
	vec3 i = floor(q);
	vec3 f = fract(q);
	vec2 best = vec2(0.0);
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			for (int z = -1; z <= 1; z++) {
				vec3 g = vec3(float(x), float(y), float(z));
				if (hash(i + g + 21.3) < keep) {
					continue;
				}
				vec3 o = vec3(hash(i + g), hash(i + g + 7.1), hash(i + g + 13.7));
				float size = 0.15 + 0.26 * hash(i + g + 5.5);
				float d = length(g + o - f) / size;
				best.x = max(best.x, smoothstep(0.95, 0.73, d));
				best.y = max(best.y, smoothstep(0.79, 0.96, d) * smoothstep(1.23, 1.0, d));
			}
		}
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
