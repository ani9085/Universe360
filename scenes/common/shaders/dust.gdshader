shader_type spatial;
// 별이 될 먼지. 덩이 하나(MultiMesh 의 한 칸)가 알갱이 여럿을 데리고 다닌다. 알갱이는 늘 화면을 바라보는 작고 보드라운 점이다.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float grain = 0.03;      // 알갱이의 반지름
uniform float gain = 1.0;
varying float bright;

void vertex() {
	vec4 seat = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	seat.xy += (UV * 2.0 - 1.0) * grain * UV2.x;
	POSITION = PROJECTION_MATRIX * seat;
	bright = UV2.y;
}

void fragment() {
	float body = max(0.0, 1.0 - length(UV * 2.0 - 1.0));
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * COLOR.a * gain * bright;
	ALPHA = body * body;
}
