shader_type spatial;
// 별 사이를 날 때 곁을 스치는 먼지. 카메라에 붙은 긴 상자 안에서 앞에서 뒤로 흐르고, 빠를수록 길게 늘어난다.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;

uniform float flow = 0.0;        // 지금까지 흐른 거리
uniform float long = 1.0;        // 늘어난 길이
uniform float strength = 0.5;
uniform vec3 color : source_color = vec3(0.75, 0.86, 1.0);
const float DEEP = 120.0;
varying float shown;
varying vec2 spot;

void vertex() {
	vec3 seat = MODEL_MATRIX[3].xyz;               // x, y: 옆으로 비켜난 정도, z: 0~DEEP 의 제자리
	float z = mod(seat.z + flow, DEEP) - DEEP + 2.0;
	vec4 near = PROJECTION_MATRIX * vec4(seat.xy, z, 1.0);
	vec4 far = PROJECTION_MATRIX * vec4(seat.xy, z - long, 1.0);
	vec2 way = (far.xy / far.w - near.xy / near.w) * VIEWPORT_SIZE;
	way = length(way) > 0.001 ? normalize(way) : vec2(0.0, 1.0);
	vec4 here = mix(near, far, UV.y);
	vec2 side = vec2(-way.y, way.x);
	float wide = clamp(26.0 / -z, 1.2, 3.4);
	here.xy += (side * (UV.x * 2.0 - 1.0) * wide + way * (UV.y * 2.0 - 1.0) * wide) / VIEWPORT_SIZE * 2.0 * here.w;
	POSITION = here;
	spot = UV * 2.0 - 1.0;
	shown = smoothstep(-DEEP + 2.0, -DEEP * 0.55, z) * smoothstep(-1.0, -7.0, z);
}

void fragment() {
	float body = (1.0 - smoothstep(0.3, 1.0, abs(spot.x))) * (1.0 - smoothstep(0.7, 1.0, abs(spot.y)));
	ALBEDO = color * strength * shown * body;
}
