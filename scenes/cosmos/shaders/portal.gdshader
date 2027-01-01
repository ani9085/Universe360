shader_type spatial;
// 웜홀 우편로의 들머리. 항공 줄무늬를 두른 둥근 문 안에서 봉투 무늬가 돌며 빨려 든다.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 paper : source_color = vec3(0.075, 0.125, 0.20);
uniform vec3 print : source_color = vec3(0.157, 0.357, 0.604);
uniform vec3 pale : source_color = vec3(0.90, 0.95, 0.98);
uniform vec3 red : source_color = vec3(0.78, 0.204, 0.16);
uniform float open = 1.0;
uniform float clear : hint_range(0.0, 1.0) = 0.0;        // 시선을 가리면 1 쪽으로 간다(see_through.gd)

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float a = atan(q.y, q.x);
	float rim = 0.98;
	if (r > rim || open < 0.01) {
		discard;
	}
	float slant = fract((a / 6.2831853 * 28.0 + r * 3.2) * 0.5);
	vec3 stripe = slant < 0.31 ? red : (slant > 0.5 && slant < 0.81 ? print : pale);
	float deep = -log(max(r, 0.004)) * 2.6 + TIME * 0.9;
	float twist = a / 6.2831853 * 16.0 + deep * 0.6;
	float mark = smoothstep(0.42, 0.36, abs(fract(twist) - 0.5) + abs(fract(deep * 1.4) - 0.5) * 0.4);
	vec3 inside = mix(paper, print, mark * 0.6 * smoothstep(0.02, 0.5, r));
	inside = mix(inside, vec3(1.0, 0.93, 0.78) * 1.4, smoothstep(0.30, 0.0, r));
	ALBEDO = r > 0.84 ? stripe : inside;
	ALPHA *= smoothstep(rim, rim - 0.02, r) * (1.0 - clear);          // 곱해야 주인공을 가릴 때 비쳐 보이게(transparency) 할 수 있다
}
