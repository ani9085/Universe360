shader_type spatial;
// 유리 헬멧: 가장자리만 옅게 보이고, 위쪽에 창문 모양 빛이 맺힌다.
render_mode blend_mix, depth_draw_never, cull_back, unshaded, shadows_disabled;

uniform vec4 rim_color : source_color = vec4(0.86, 0.95, 1.0, 1.0);
uniform float clear : hint_range(0.0, 1.0) = 0.0;        // 시선을 가리면 1 쪽으로 간다(see_through.gd)
varying vec3 dir;

void vertex() {
	dir = normalize(VERTEX);
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - facing, 3.0);
	vec3 n = NORMAL;
	float window = smoothstep(0.05, 0.0, abs(n.x + 0.42) - 0.11) * smoothstep(0.05, 0.0, abs(n.y - 0.52) - 0.13);
	window += 0.6 * smoothstep(0.04, 0.0, abs(n.x + 0.16) - 0.035) * smoothstep(0.05, 0.0, abs(n.y - 0.60) - 0.10);
	ALBEDO = rim_color.rgb;
	ALPHA *= clamp(rim * 0.62 + window * 0.55 + 0.035, 0.0, 0.85) * (1.0 - clear);
}
