// 그림 셰이더가 함께 쓰는 잡음 함수 모음.
// 해시는 자리를 먼저 온전한 수로 맞춘 다음 셈한다: 그러지 않으면 칸의 경계에서 값이 튀어 이음매가 보인다.
// 소수로 셈한다: 휴대폰의 그래픽 장치는 32비트 정수 곱셈이 느리다. 고르게 흩어지는지는 옛 정수 셈과 견줘 보았다(이웃한 칸끼리의 닮음 0.01 아래).

const vec3 SCATTER = vec3(0.1618034, 0.1754878, 0.1569840);

float hash(vec3 p) {
	vec3 q = fract(round(p * 10.0) * SCATTER);
	q += dot(q, q.yzx + 31.32);
	return fract((q.x + q.y) * q.z);
}

#ifdef TABLE
// TABLE 을 적고 부르면 셈하는 대신 256×256 표에서 꺼낸다. 재질이 두 장을 넣어 주어야 한다: noise_grid 는 이웃한 네 칸의 수, noise_dust 는 서로 상관없는 네 수
uniform sampler2D noise_grid : filter_nearest, repeat_enable;
uniform sampler2D noise_dust : filter_nearest, repeat_enable;
const vec2 FLOOR = vec2(37.0, 91.0);      // 한 층 올라갈 때 표에서 옮겨 가는 칸

vec3 hash3(vec3 i) {
	return textureLod(noise_dust, (i.xy + FLOOR * i.z + 0.5) / 256.0, 0.0).xyz;
}

void corners(vec3 i, out vec4 low, out vec4 high) {
	vec2 at = (i.xy + FLOOR * i.z + 0.5) / 256.0;
	low = textureLod(noise_grid, at, 0.0);
	high = textureLod(noise_grid, at + FLOOR / 256.0, 0.0);
}
#else
// 온전한 수의 칸 하나에서 서로 다른 수 셋. hash 를 세 번 부르는 것보다 훨씬 가볍다
vec3 hash3(vec3 i) {
	vec3 q = fract(i * 10.0 * SCATTER);
	q += dot(q, q.yzx + 31.32);
	return fract((q.xxy + q.yzz) * q.zyx);
}

// 칸의 여덟 모서리의 hash. 값은 hash 와 같고, 겹치는 셈을 한 번만 해서 여덟 번 부르는 것의 절반도 들지 않는다
void corners(vec3 i, out vec4 low, out vec4 high) {
	vec3 a = fract(i * 10.0 * SCATTER);
	vec3 b = fract((i + 1.0) * 10.0 * SCATTER);
	vec4 x = vec4(a.x, b.x, a.x, b.x);
	vec4 y = vec4(a.yy, b.yy);
	vec4 sum = x + y;
	vec4 flat_ = x * y + sum * 31.32;
	vec4 d = flat_ + (sum + 31.32) * a.z;
	low = fract((sum + d * 2.0) * (a.z + d));
	d = flat_ + (sum + 31.32) * b.z;
	high = fract((sum + d * 2.0) * (b.z + d));
}
#endif

float noise(vec3 x) {
	vec4 low;
	vec4 high;
	corners(floor(x), low, high);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	vec4 four = mix(low, high, f.z);
	vec2 two = mix(four.xy, four.zw, f.y);
	return mix(two.x, two.y, f.x);
}

// 잡음의 기울기(어느 쪽으로 얼마나 오르는지)
vec3 slope_of_noise(vec3 x) {
	vec4 low;
	vec4 high;
	corners(floor(x), low, high);
	vec3 f = fract(x);
	vec3 u = f * f * (3.0 - 2.0 * f);
	vec4 four = mix(low, high, u.z);
	vec4 rise = high - low;
	vec2 up = mix(rise.xy, rise.zw, u.y);
	vec2 two = mix(four.xy, four.zw, u.y);
	vec2 back = four.zw - four.xy;
	return vec3(two.y - two.x, mix(back.x, back.y, u.x), mix(up.x, up.y, u.x)) * 6.0 * f * (1.0 - f);
}

float fbm(vec3 p) {
	float v = noise(p) * 0.5;      // 반복문으로 쓰면 휴대 기기에서 조금 더 느리다
	p = p * 2.03 + vec3(11.7, 3.1, 7.3);
	v += noise(p) * 0.25;
	p = p * 2.03 + vec3(11.7, 3.1, 7.3);
	v += noise(p) * 0.125;
	p = p * 2.03 + vec3(11.7, 3.1, 7.3);
	return (v + noise(p) * 0.0625) / 0.94;
}

// 갈라진 판: x = 가장자리까지 거리, y = 칸마다 다른 수
vec2 plates(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	float one = 81.0;
	float two = 81.0;
	vec3 won = i;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			for (int z = -1; z <= 1; z++) {
				vec3 g = vec3(float(x), float(y), float(z));
				vec3 way = g + hash3(i + g) - f;
				float d = dot(way, way);
				if (d < one) {
					two = one;
					one = d;
					won = i + g;
				} else if (d < two) {
					two = d;
				}
			}
		}
	}
	return vec2(sqrt(two) - sqrt(one), hash(won + 3.3));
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
		vec3 o = hash3(i + g);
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
