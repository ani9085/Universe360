shader_type spatial;
// 웜홀 우편로. 편지 봉투 안쪽에 찍힌 무늬가 벽을 이룬다. 실제 웜홀은 아직 찾은 적이 없는 상상의 길이다.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform float travel = 0.0;
uniform vec3 paper : source_color = vec3(0.075, 0.125, 0.20);
uniform vec3 print : source_color = vec3(0.157, 0.357, 0.604);
uniform vec3 pale : source_color = vec3(0.64, 0.76, 0.84);
uniform vec3 red : source_color = vec3(0.78, 0.204, 0.16);
uniform vec3 light : source_color = vec3(1.0, 0.9, 0.7);
uniform float far_light = 1.0;
varying float ahead;
varying vec2 lie;

vec2 curve(float s) {
	return vec2(sin(s * 0.021) * 7.0 + sin(s * 0.009 + 1.3) * 10.0, cos(s * 0.016) * 5.0 + sin(s * 0.012) * 6.0);
}

vec2 curve_way(float s) {
	return vec2(cos(s * 0.021) * 0.147 + cos(s * 0.009 + 1.3) * 0.09, -sin(s * 0.016) * 0.08 + cos(s * 0.012) * 0.072);
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	vec3 spot = VERTEX;
	ahead = -spot.z;
	spot.xy += curve(travel + ahead) - curve(travel) - ahead * curve_way(travel);
	lie = vec2(UV.x * 24.0, travel + ahead);
	VERTEX = spot;
}

float line(float value, float half_wide) {
	float blur = fwidth(value) * 1.2;
	return smoothstep(half_wide + blur, half_wide - blur, abs(fract(value) - 0.5));
}

float motif(int kind, vec2 q) {
	if (kind == 0) {           // 사선 빗금과 작은 네모
		return max(line(q.x + q.y * 0.5, 0.10), line(q.x - q.y * 0.5, 0.05) * 0.55);
	}
	if (kind == 1) {           // 물결
		return line(q.y * 0.55 + sin(q.x * 6.2831853) * 0.16, 0.13);
	}
	if (kind == 2) {           // 점무늬
		vec2 cell = vec2(q.x + floor(mod(floor(q.y * 0.6), 2.0)) * 0.5, q.y * 0.6);
		return smoothstep(0.27, 0.22, length(fract(cell) - 0.5));
	}
	vec2 cell = abs(fract(vec2(q.x * 0.5, q.y * 0.25)) - 0.5);   // 마름모
	float diamond = abs(cell.x + cell.y - 0.36);
	return smoothstep(0.07, 0.05, diamond);
}

void fragment() {
	const float page = 96.0;
	float at = lie.y / page;
	int number = int(floor(at));
	int kind = number - (number / 4) * 4;
	float close = smoothstep(210.0, 10.0, ahead);
	vec3 color = paper * (0.55 + 0.45 * close);
	float marks = motif(kind, lie);
	color = mix(color, print, marks * mix(0.18, 0.72, close));
	// 봉투를 접은 자리: 장마다 항공 줄무늬 띠
	float into = fract(at) * page;
	float seam = smoothstep(0.0, 0.25, into) * smoothstep(7.0, 6.75, into);
	float slant = fract((lie.x + into * 0.42) * 0.5);
	vec3 stripe = slant < 0.31 ? red : (slant > 0.5 && slant < 0.81 ? print * 1.15 : pale);
	color = mix(color, stripe * (0.45 + 0.55 * close), seam);
	// 벽에 난 바늘구멍으로 별빛이 샌다
	vec2 hole = vec2(lie.x * 2.0, lie.y * 0.55);
	float pin = step(0.985, hash2(floor(hole))) * smoothstep(0.24, 0.05, length(fract(hole) - 0.5));
	color += pale * pin * 1.6 * (1.0 - seam);
	// 저쪽 끝에서 드는 빛
	float glow = pow(smoothstep(40.0, 330.0, ahead), 2.2);
	color = mix(color, light, clamp(glow * far_light, 0.0, 1.0));
	ALBEDO = color;
}
