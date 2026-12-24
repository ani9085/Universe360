// 토성 고리 들판. 마을이 선 얼음덩이를 지나 토성까지 이어지는 납작한 고리.
// 띠와 틈의 자리는 실제 고리를 따른다(토성 적도 반지름의 배수): C 1.24~1.53, B 1.53~1.95, 카시니 틈, A 2.03~2.27, 엥케 틈 2.216.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://scenes/common/shaders/noise.gdshaderinc"

uniform float planet = 2400.0;      // 토성 적도 반지름(화면 m)
uniform vec3 sun_way = vec3(0.0, 1.0, 0.0);
uniform vec3 light : source_color = vec3(0.95, 0.88, 0.74);
uniform vec3 dark : source_color = vec3(0.60, 0.51, 0.40);
varying vec3 spot;

void vertex() {
	spot = VERTEX;
}

void fragment() {
	float r = length(spot.xz) / planet;
	if (r < 1.24 || r > 2.275) {
		discard;
	}
	float c_ring = smoothstep(1.24, 1.27, r) * smoothstep(1.535, 1.515, r);
	float b_ring = smoothstep(1.52, 1.54, r) * smoothstep(1.952, 1.942, r);
	float a_ring = smoothstep(2.022, 2.032, r) * smoothstep(2.272, 2.262, r);
	float gap = smoothstep(1.946, 1.955, r) * smoothstep(2.030, 2.020, r);
	float away = length(VERTEX);
	float wide = noise(vec3(r * 46.0, 1.0, 2.0));
	float thin = noise(vec3(r * 260.0, 3.0, 4.0));
	float fine = mix(0.5, noise(vec3(r * 1300.0, 5.0, 6.0)), smoothstep(3200.0, 700.0, away));
	float groove = wide * 0.45 + thin * 0.40 + fine * 0.15;
	float cover = c_ring * 0.34 + b_ring * 0.97 + a_ring * 0.74 + gap * 0.10;
	cover *= 0.72 + 0.36 * groove;
	cover *= smoothstep(0.0012, 0.0030, abs(r - 2.216));
	vec3 tone = mix(dark, light, clamp(b_ring * 0.42 + a_ring * 0.30 + (groove - 0.2) * 0.85, 0.0, 1.0));
	// 가까이 보면 얼음 알갱이로 흩어진다
	float close = smoothstep(1700.0, 350.0, away);
	float grain = noise(vec3(spot.xz * 0.16, 1.0)) * 0.5 + noise(vec3(spot.xz * 0.47, 4.0)) * 0.5;
	cover *= mix(1.0, smoothstep(0.10, 0.50, grain), close * 0.4);
	tone *= mix(1.0, 0.94 + 0.13 * grain, close);
	// 토성이 고리에 드리운 그림자
	vec3 from = spot / planet;
	float along = dot(from, sun_way);
	float off = length(from - sun_way * along);
	float lit = along < 0.0 ? smoothstep(0.95, 1.03, off) : 1.0;
	ALBEDO = tone * mix(0.10, 1.0, lit);
	ALPHA = clamp(cover, 0.0, 1.0);
}
