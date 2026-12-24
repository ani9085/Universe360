shader_type spatial;
// 등대별(펄서)의 빛기둥. 원뿔의 뾰족한 쪽(UV.y = 1)이 밝다.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(0.6, 0.9, 1.0);
uniform float strength = 1.0;

void fragment() {
	float rim = pow(abs(dot(normalize(NORMAL), VIEW)), 1.6);
	float far = clamp(1.0 - UV.y * 2.0, 0.0, 1.0);
	ALBEDO = color * rim * pow(1.0 - far, 2.0) * strength;
}
