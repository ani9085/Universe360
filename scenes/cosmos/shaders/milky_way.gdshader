shader_type spatial;
// 안에서 올려다본 은하수. 은하 좌표의 위도로 띠를 두르고, 중심 쪽(경도 0)을 넓고 밝게, 가운데에는 먼지 띠를 판다.
render_mode unshaded, cull_front, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://scenes/common/shaders/noise.gdshaderinc"

uniform mat3 to_galaxy = mat3(1.0);
uniform float strength = 1.0;

varying vec3 way;

void vertex() {
	way = VERTEX;
}

void fragment() {
	vec3 g = normalize(to_galaxy * normalize(way));
	float core = 0.5 + 0.5 * g.x / max(length(g.xy), 0.001);
	float wide = mix(0.10, 0.24, core * core);
	float cloud = fbm(g * 5.0) * 0.65 + fbm(g * 13.0) * 0.35;
	float band = exp(-pow(abs(g.z + (cloud - 0.5) * 0.10) / wide, 1.6));
	float lane = smoothstep(0.42, 0.68, fbm(g * vec3(7.0, 7.0, 15.0) + 3.1)) * exp(-pow(g.z / 0.075, 2.0));
	float light = band * (0.35 + 1.0 * smoothstep(0.25, 0.8, cloud)) * mix(0.35, 1.0, core) * (1.0 - 0.75 * lane);
	vec3 tone = mix(vec3(0.42, 0.52, 0.78), vec3(0.86, 0.72, 0.55), core * core * band);
	ALBEDO = tone * light * strength * 0.17;
}
