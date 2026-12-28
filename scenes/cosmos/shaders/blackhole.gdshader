shader_type spatial;
// 블랙홀이 있는 하늘 전체. 눈에서 나간 빛길을 거꾸로 따라가며 휘는 모습을 셈한다.
// 길이 단위는 슈바르츠실트 반지름. 원점이 블랙홀, y = 0 이 가스 원반의 면이다.
// 빛길은 a = -1.5 h² r / r⁵ (슈바르츠실트 시공간의 빛길과 같은 모양)로 밟고, 먼 곳은 같은 식을 적분한 값으로 한 번에 꺾는다.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#define TABLE
#include "res://scenes/common/shaders/noise.gdshaderinc"

uniform float reach = 14.0;
uniform float disc = 1.0;
uniform float inner = 3.0;               // 가장 안쪽 안정 궤도
uniform float outer = 9.0;
uniform vec3 hot : source_color = vec3(1.0, 0.93, 0.80);
uniform vec3 cool : source_color = vec3(0.85, 0.30, 0.12);
uniform float swirl = 6.0;
uniform float jet = 0.0;
uniform vec3 jet_color : source_color = vec3(0.45, 0.62, 0.95);
uniform vec3 star_at = vec3(0.0);
uniform float star_size = 0.0;
uniform vec3 star_color : source_color = vec3(1.0, 0.95, 0.85);
uniform float stream = 0.0;              // 짝별에서 끌려오는 가스
uniform vec3 band_axis = vec3(0.3, 0.9, 0.2);
uniform vec3 band_color : source_color = vec3(0.32, 0.37, 0.46);
uniform float band = 1.0;
uniform float crowd = 1.0;               // 별이 얼마나 빽빽한지
uniform float stride = 1.0;              // 빛길을 밟는 걸음의 크기. 휴대폰과 태블릿은 조금 크게 밟는다
uniform float face = 1.0;                // 수줍은 얼굴
varying vec3 spot;

// foot: 화면 한 점이 하늘에서 차지하는 각도. 빛이 눌려 별이 한 점보다 작아지면 흐리게 해서 긁힌 자국처럼 보이지 않게 한다.
vec3 specks(vec3 d, float scale, float keep, float foot) {
	float blur = foot * scale;
	if (blur > 0.34) {
		return vec3(0.0);
	}
	vec3 grid = d * scale;
	vec3 cell = floor(grid);
	vec4 dice = textureLod(noise_dust, (cell.xy + FLOOR * cell.z + 0.5) / 256.0, 0.0);
	float chance = (dice.w * 256.0 + dice.x) / 257.0;      // 표의 수는 256가지뿐이라 둘을 이어 곱게 만든다
	if (chance < keep) {
		return vec3(0.0);
	}
	vec3 off = (dice.xyz - 0.5) * 0.6;
	float size = clamp(blur * 1.1, 0.13, 0.20);
	float glow = smoothstep(size, 0.0, length(fract(grid) - 0.5 - off)) * smoothstep(0.34, 0.14, blur);
	float warm = fract(dice.y * 7.0 + dice.z * 5.0);
	return mix(vec3(0.72, 0.82, 1.0), vec3(1.0, 0.84, 0.64), warm) * glow * (0.3 + 1.5 * (chance - keep) / (1.0 - keep));
}

vec3 heavens(vec3 d, float foot) {
	vec3 light = specks(d, 46.0, 1.0 - 0.010 * crowd, foot) * 1.5 + specks(d, 90.0, 1.0 - 0.018 * crowd, foot) + specks(d, 170.0, 1.0 - 0.022 * crowd, foot) * 0.8;
	float off = dot(d, normalize(band_axis));
	float cloud = noise(d * 6.0) * 0.55 + noise(d * 15.0) * 0.3 + noise(d * 37.0) * 0.15;
	float lane = smoothstep(0.02, 0.10, abs(off + (cloud - 0.5) * 0.12));
	light += band_color * exp(-pow(off / 0.22, 2.0)) * (0.25 + cloud) * mix(0.35, 1.0, lane) * band * 0.5;
	return light;
}

// 가장 가까운 점에서의 거리 s 까지 꺾인 정도(적분값)
float bent(float s, float b) {
	float sine = s / sqrt(b * b + s * s);
	return sine - sine * sine * sine / 3.0;
}

vec3 turn_in(vec3 way, vec3 from_hole, float angle) {
	return normalize(way - normalize(from_hole) * tan(angle));
}

// 짝별: 맞으면 x = 1, 스치면 y 에 번짐
vec4 companion(vec3 from, vec3 way, float far) {
	if (star_size <= 0.0) {
		return vec4(0.0);
	}
	vec3 to_star = star_at - from;
	float along = dot(to_star, way);
	if (along < 0.0) {
		return vec4(0.0);
	}
	float miss = length(to_star - way * along);
	if (miss < star_size) {
		float depth = sqrt(star_size * star_size - miss * miss);
		float at = along - depth;
		if (at > far) {
			return vec4(0.0);
		}
		vec3 normal = normalize(from + way * at - star_at);
		float limb = pow(max(dot(normal, -way), 0.0), 0.45);
		float cells = noise(normal * 9.0 + TIME * 0.03) * 0.6 + noise(normal * 21.0 - TIME * 0.05) * 0.4;
		return vec4(star_color * (1.25 + 0.55 * cells) * (0.55 + 0.45 * limb) * 1.35, 1.0);
	}
	if (along > far) {
		return vec4(0.0);
	}
	float halo = exp(-(miss - star_size) / star_size * 3.2);
	return vec4(star_color * halo * 0.55, 0.0);
}

float swirls(float r, float a, float late) {
	float turned = a - sqrt(0.5 / (r * r * r)) * swirl * late;
	vec3 p = vec3(cos(turned) * 1.7, sin(turned) * 1.7, r * 2.3);
	return noise(p * 1.6) * 0.6 + noise(p * vec3(3.1, 3.1, 6.5)) * 0.4;
}

vec4 gas(vec3 c, vec3 way) {
	float r = length(c.xz);
	float a = atan(c.z, c.x);
	vec4 found = vec4(0.0);
	if (r > inner * 0.93 && r < outer && disc > 0.0) {
		const float cycle = 22.0;
		float first = mod(TIME, cycle);
		float later = mod(TIME + cycle * 0.5, cycle);
		float marks = mix(swirls(r, a, first), swirls(r, a, later), abs(first / cycle * 2.0 - 1.0));
		float t = (r - inner) / (outer - inner);
		vec3 along = normalize(vec3(-c.z, 0.0, c.x));
		float beta = sqrt(0.5 / max(r - 1.0, 0.6));
		float g = sqrt(1.0 - beta * beta) / (1.0 - beta * dot(along, -way)) * sqrt(1.0 - 1.0 / r);
		float beam = clamp(pow(g / 0.74, 2.5), 0.16, 2.6);
		float heat = pow(inner / r, 1.1) * (0.55 + 0.9 * marks);
		vec3 ink = mix(cool, hot, clamp(heat * (0.55 + 0.45 * beam), 0.0, 1.0));
		float body = smoothstep(-0.07, 0.03, t) * smoothstep(1.0, 0.45, t);
		body *= 0.35 + 0.9 * smoothstep(0.25, 0.75, marks);
		vec3 lit = ink * heat * beam * 1.75;
		lit /= 1.0 + 0.34 * max(lit.r, max(lit.g, lit.b));
		found = vec4(lit, clamp(body * 1.05, 0.0, 0.96) * disc);
	}
	if (stream > 0.0 && r > outer * 0.62) {
		float start = atan(star_at.z, star_at.x);
		float turned = mod(a - start + 0.12, 6.2831853);
		float t = turned / 1.5;
		if (t < 1.0) {
			float centre = mix(length(star_at.xz) - star_size * 0.96, outer * 0.72, pow(t, 0.8));
			float width = mix(1.5, 0.45, smoothstep(0.0, 0.5, t));
			float lit = exp(-pow((r - centre) / width, 2.0)) * smoothstep(1.0, 0.75, t);
			lit *= 0.55 + 0.7 * noise(vec3(r * 2.0 + TIME * 0.8, turned * 9.0 - TIME * 1.4, 2.0));
			vec3 ink = mix(star_color, hot, t) * 1.25;
			float over = clamp(lit * stream, 0.0, 0.9);
			found = vec4(mix(found.rgb, ink, over), max(found.a, over));
		}
	}
	return found;
}

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 way = normalize(spot - eye);
	float ahead = -dot(eye, way);
	vec3 nearest = eye + way * ahead;
	float b = max(length(nearest), 0.0001);
	vec3 light = vec3(0.0);
	float clear = 1.0;
	bool caught = false;
	vec3 last = eye;
	bool inside = dot(eye, eye) < reach * reach;
	if (b < reach && (ahead > 0.0 || inside)) {
		float edge = sqrt(max(reach * reach - b * b, 0.0));
		vec3 p = eye;
		vec3 v = way;
		if (!inside) {
			vec4 front = companion(eye, way, ahead - edge);
			light += front.rgb;
			clear *= 1.0 - front.a;
			p = eye + way * (ahead - edge);
			v = turn_in(way, nearest, 1.5 / b * (bent(-edge, b) - bent(-ahead, b)));
		}
		vec3 turning = cross(p, v);
		float spin2 = dot(turning, turning);
		// 반복문에서는 원반을 지나는 자리만 적어 두고 색은 나와서 셈한다. 안에서 무늬까지 셈하면 휴대 기기에서 열 배쯤 느리다.
		int met = 0;
		vec3 hit_a = vec3(0.0);
		vec3 hit_b = vec3(0.0);
		vec3 hit_c = vec3(0.0);
		vec3 way_a = vec3(0.0);
		vec3 way_b = vec3(0.0);
		vec3 way_c = vec3(0.0);
		vec4 beams = vec4(0.0);          // 원반을 0, 1, 2, 3번 지난 다음에 만난 빛줄기
		vec4 beam_at = vec4(0.0);        // 빛줄기를 만난 자리(xyz)와 그 무게
		for (int i = 0; i < 150; i++) {
			float r2 = dot(p, p);
			if (r2 < 1.0) {
				caught = true;
				break;
			}
			if (r2 > reach * reach * 1.01 && dot(p, v) > 0.0) {
				break;
			}
			float r = sqrt(r2);
			float pace = clamp((r - 0.7) * 0.13, 0.035, 0.9) * stride;
			vec3 middle = v - p * (0.75 * spin2 * pace / (r2 * r2 * r));
			vec3 next = p + middle * pace;
			float n2 = dot(next, next);
			v = middle - next * (0.75 * spin2 * pace / (n2 * n2 * sqrt(n2)));
			if (p.y * next.y < 0.0 && met < 3) {
				vec3 hit = mix(p, next, p.y / (p.y - next.y));
				if (met == 0) {
					hit_a = hit;
					way_a = v;
				} else if (met == 1) {
					hit_b = hit;
					way_b = v;
				} else {
					hit_c = hit;
					way_c = v;
				}
				met++;
			}
			if (jet > 0.0) {
				float high = abs(next.y);
				float spread = 0.16 + 0.055 * high;
				float far2 = dot(next.xz, next.xz) / (spread * spread);
				if (far2 < 6.0) {
					float beam = exp(-far2) * smoothstep(0.9, 2.2, high) * smoothstep(reach, reach * 0.35, high) * pace;
					beams += beam * vec4(equal(ivec4(met), ivec4(0, 1, 2, 3)));
					beam_at += vec4(next, 1.0) * beam;
				}
			}
			p = next;
		}
		float flicker = 1.0;
		if (beam_at.w > 0.0) {
			vec3 at = beam_at.xyz / beam_at.w;
			flicker = 0.6 + 0.6 * noise(vec3(at.xz * 2.0, abs(at.y) * 0.9 - TIME * 2.4));
		}
		light += jet_color * beams.x * jet * flicker * clear;
		if (met > 0 && disc + stream > 0.0) {
			vec4 lit = gas(hit_a, normalize(way_a));
			light += lit.rgb * lit.a * clear;
			clear *= 1.0 - lit.a;
		}
		light += jet_color * beams.y * jet * flicker * clear;
		if (met > 1 && disc + stream > 0.0) {
			vec4 lit = gas(hit_b, normalize(way_b));
			light += lit.rgb * lit.a * clear;
			clear *= 1.0 - lit.a;
		}
		light += jet_color * beams.z * jet * flicker * clear;
		if (met > 2 && disc + stream > 0.0) {
			vec4 lit = gas(hit_c, normalize(way_c));
			light += lit.rgb * lit.a * clear;
			clear *= 1.0 - lit.a;
		}
		light += jet_color * beams.w * jet * flicker * clear;
		last = p;
		way = normalize(v);
		if (!caught) {
			float leaving = dot(p, way);
			vec3 off = p - way * leaving;
			float wide = max(length(off), 0.5);
			way = turn_in(way, off, 1.5 / wide * (2.0 / 3.0 - bent(leaving, wide)));
		}
	} else {
		if (ahead > 0.0) {
			vec4 front = companion(eye, way, ahead);
			light += front.rgb;
			clear *= 1.0 - front.a;
			last = nearest;
		}
		way = turn_in(way, nearest, 1.5 / b * (2.0 / 3.0 - bent(-ahead, b)));
	}
	float foot = max(length(dFdx(way)), length(dFdy(way)));
	if (caught) {
		if (face > 0.0) {
			// 그림자 한가운데의 작은 얼굴. 가끔 눈을 깜빡인다.
			vec2 q = vec2(dot(nearest, INV_VIEW_MATRIX[0].xyz), dot(nearest, INV_VIEW_MATRIX[1].xyz)) / 2.598;
			float shut = smoothstep(0.965, 0.98, fract(TIME * 0.21)) * smoothstep(1.0, 0.985, fract(TIME * 0.21));
			vec2 eyes = vec2(abs(q.x) - 0.27, (q.y - 0.07) / mix(1.25, 0.18, shut));
			float ink = smoothstep(0.075, 0.06, length(eyes));
			float smile = abs(length(q - vec2(0.0, -0.06)) - 0.085);
			ink = max(ink, smoothstep(0.024, 0.012, smile) * step(q.y, -0.085));
			float cheeks = smoothstep(0.10, 0.02, length(vec2((abs(q.x) - 0.44) * 0.8, q.y + 0.07)));
			light += (vec3(0.80, 0.88, 0.94) * ink + vec3(0.62, 0.22, 0.20) * cheeks * 0.55) * face * clear;
		}
	} else if (clear > 0.01) {
		vec4 back = companion(last, way, 100000.0);
		light += (back.rgb + heavens(way, foot) * (1.0 - back.a)) * clear;
	}
	ALBEDO = light;
}
