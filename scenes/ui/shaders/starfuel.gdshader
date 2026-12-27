shader_type canvas_item;
// 유리관에 담긴 별빛. fill 까지 금빛 별빛이 차고, 그 앞은 빈 유리다.

uniform float fill : hint_range(0.0, 1.0) = 0.5;
uniform float still : hint_range(0.0, 1.0) = 0.0;      // 1 이면 흐르지 않는다(움직임 줄이기)
uniform vec2 px = vec2(280.0, 58.0);
uniform vec3 deep : source_color = vec3(0.86, 0.48, 0.06);
uniform vec3 light : source_color = vec3(1.0, 0.86, 0.40);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5);
}

void fragment() {
	float t = TIME * (1.0 - still);
	vec2 at = UV * px;
	float y = UV.y * 2.0 - 1.0;
	float edge = fill * px.x + (sin(UV.y * 7.0 + t * 2.2) * 2.2 + sin(UV.y * 15.0 - t * 3.0) * 1.0) * step(0.02, fill) * step(fill, 0.99);
	float full = smoothstep(edge + 0.8, edge - 0.8, at.x);
	// 천천히 감기는 별빛
	float swirl = sin(at.x * 0.052 + sin(at.y * 0.11 + t * 0.8) * 1.5 - t * 1.1) + 0.7 * sin(at.x * 0.093 - at.y * 0.07 + t * 0.6 + 1.3 * sin(at.x * 0.021 + t * 0.4));
	vec3 gold = mix(deep, light, smoothstep(-1.5, 1.5, swirl));
	// 떠다니는 별 알갱이
	vec2 cell = (at + vec2(-t * 9.0, sin(at.x * 0.03 + t) * 2.0)) / 17.0;
	vec2 id = floor(cell);
	vec2 off = vec2(hash(id), hash(id + 7.7)) * 0.6 + 0.2;
	float grain = smoothstep(0.17, 0.02, length(fract(cell) - off)) * step(0.45, hash(id + 3.1)) * (0.55 + 0.45 * sin(t * 3.0 + hash(id) * 40.0));
	gold = mix(gold, vec3(1.0, 0.98, 0.88), grain);
	gold = mix(gold, vec3(1.0, 0.97, 0.80), smoothstep(9.0, 0.0, edge - at.x) * 0.75);      // 앞머리가 가장 밝다
	vec3 glass = vec3(0.80, 0.89, 0.95);
	vec3 ink = mix(glass, gold, full);
	float alpha = mix(0.62, 1.0, full);
	// 둥근 관
	ink *= mix(0.66, 1.04, sqrt(max(1.0 - y * y * 0.96, 0.0)));
	float shine = smoothstep(0.16, 0.0, abs(y + 0.56)) * 0.62 + smoothstep(0.07, 0.0, abs(y - 0.70)) * 0.22;
	ink = mix(ink, vec3(1.0), shine);
	alpha = max(alpha, shine);
	COLOR = vec4(ink, alpha);
}
