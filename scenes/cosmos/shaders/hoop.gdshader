shader_type spatial;
// 별마다 걸린 둥근 고리. 항공 봉투의 줄무늬를 둘렀고, 지나가면 금빛이 된다.
render_mode unshaded, shadows_disabled, fog_disabled;

uniform vec3 pale : source_color = vec3(0.90, 0.95, 0.98);
uniform vec3 red : source_color = vec3(0.78, 0.204, 0.16);
uniform vec3 blue : source_color = vec3(0.157, 0.357, 0.604);
uniform vec3 gold : source_color = vec3(0.937, 0.698, 0.161);
uniform float stamped = 0.0;

void fragment() {
	float slant = fract((UV.x * 24.0 + UV.y) * 0.5);
	vec3 stripe = slant < 0.31 ? red : (slant > 0.5 && slant < 0.81 ? blue : pale);
	float round_ = 0.72 + 0.28 * clamp(NORMAL.y * 0.5 + 0.5, 0.0, 1.0);
	ALBEDO = mix(stripe, gold * 1.5, stamped) * round_;
}
