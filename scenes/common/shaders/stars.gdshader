shader_type spatial;
// 별 하나하나를 화면을 보는 작은 네모로 그린다. UV 는 네모의 귀퉁이, UV2.x 는 반지름.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;

uniform float brightness = 1.0;
uniform float twinkle = 0.25;
varying float power;
varying float phase;

void vertex() {
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view.xy += UV * UV2.x;
	POSITION = PROJECTION_MATRIX * view;
	power = UV2.y;
	phase = fract(VERTEX.x * 0.0137 + VERTEX.y * 0.0291 + VERTEX.z * 0.0071) * 6.2832;
}

void fragment() {
	float r = length(UV);
	float core = smoothstep(1.0, 0.1, r);
	// 밝은 별에는 가느다란 네 갈래 빛을 얹는다.
	float ray = max(0.0, 1.0 - abs(UV.x) * 9.0) * (1.0 - abs(UV.y)) + max(0.0, 1.0 - abs(UV.y) * 9.0) * (1.0 - abs(UV.x));
	float glow = core * core + ray * 0.55 * smoothstep(0.62, 0.95, power);
	float wink = 1.0 - twinkle * (0.5 + 0.5 * sin(TIME * (1.3 + phase * 0.35) + phase * 7.0));
	ALBEDO = COLOR.rgb * COLOR.a * glow * wink * brightness;
}
