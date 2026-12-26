// 마을에서 올려다본 별의 얼굴. 빨리 도는 별은 허리가 어둡고, 늙은 큰 별은 거품이 부글거린다.
shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
#include "res://scenes/common/shaders/noise.gdshaderinc"

uniform vec3 color : source_color = vec3(1.0, 0.95, 0.85);
uniform vec3 cool : source_color = vec3(1.0, 0.5, 0.2);
uniform float energy = 1.9;
uniform float waist = 0.0;     // 허리의 어두운 띠
uniform float boil = 0.0;      // 큰 거품
uniform float spots = 0.0;     // 얼룩
varying vec3 at;
varying vec3 facing;

void vertex() {
	at = VERTEX;
	facing = MODELVIEW_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 p = normalize(at);
	float limb = clamp(dot(normalize(facing), VIEW), 0.0, 1.0);
	vec3 made = color;
	made = mix(made, cool, waist * smoothstep(0.62, 0.0, abs(p.y)));
	float grain = noise(p * 16.0) * 0.6 + noise(p * 37.0) * 0.4;
	made *= 1.0 - 0.10 * smoothstep(0.35, 0.75, grain) * (1.0 - boil);
	if (spots > 0.0) {
		made = mix(made, cool, spots * smoothstep(0.60, 0.68, noise(p * 4.3 + 3.0)) * 0.8);
		made = mix(made, vec3(1.0), spots * smoothstep(0.62, 0.72, noise(p * 5.1 + 9.0)) * 0.5);
	}
	if (boil > 0.0) {
		// 커다란 거품 몇 개가 느릿느릿 솟았다가 가라앉는다
		float slow = TIME * 0.045;
		vec3 q = p + (vec3(noise(p * 2.1 + slow), noise(p * 2.1 + 7.0 - slow), noise(p * 2.1 + 13.0 + slow * 0.7)) - 0.5) * 0.55;
		float big = noise(q * 3.0 + vec3(0.0, slow, 0.0));
		float mid = noise(q * 7.0 - vec3(slow, 0.0, slow * 1.4));
		float small = noise(q * 17.0 + vec3(0.0, -slow * 2.0, slow));
		float rise = smoothstep(0.26, 0.74, big * 0.58 + mid * 0.29 + small * 0.13);
		made = mix(cool, color, rise);
		made = mix(made, vec3(1.0, 0.80, 0.46), smoothstep(0.66, 1.0, rise) * 0.75);
		made = mix(made, cool * 0.8, (1.0 - smoothstep(0.0, 0.42, limb)) * 0.7);
	}
	ALBEDO = made * energy * mix(1.0, 0.50 + 0.50 * pow(limb, 0.5), 0.55 + 0.45 * boil);
}
