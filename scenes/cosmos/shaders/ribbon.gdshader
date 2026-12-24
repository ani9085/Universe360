shader_type spatial;
// 멀리 있어도 늘 같은 굵기로 보이는 선. 점마다 꼭짓점 둘을 두고 화면에서 진행 방향의 옆으로 벌린다.
// NORMAL 은 선이 나아가는 방향, UV.x 는 옆(0·1), UV.y 는 길을 따라간 정도(0~1).
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(0.9, 0.95, 0.98, 0.35);
uniform vec4 second : source_color = vec4(0.16, 0.36, 0.6, 1.0);
uniform float wide = 2.0;     // 세로 1080 화면에서의 굵기(px)
uniform int pattern = 0;      // 0 실선, 1 항공 봉투 줄무늬, 2 점선
uniform float dashes = 40.0;
uniform float march = 0.0;    // 줄무늬가 흐르는 빠르기
uniform float shown = 1.0;    // 여기까지만 그린다(0~1)
varying float side;
varying float along;
varying float half_wide;

void vertex() {
	vec4 here = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 ahead = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(NORMAL, 0.0);
	vec2 way = (ahead.xy * here.w - here.xy * ahead.w) * VIEWPORT_SIZE;
	way = length(way) > 0.0 ? normalize(way) : vec2(1.0, 0.0);
	side = UV.x * 2.0 - 1.0;
	along = UV.y;
	half_wide = max(wide * 0.5 * VIEWPORT_SIZE.y / 1080.0, 0.5) + 0.5;
	here.xy += vec2(-way.y, way.x) * side * half_wide * 2.0 / VIEWPORT_SIZE * here.w;
	POSITION = here;
}

void fragment() {
	float edge = (1.0 - abs(side)) * half_wide;
	float body = clamp(edge, 0.0, 1.0);
	vec4 ink = color;
	if (pattern == 1) {
		float beat = fract((along * dashes - TIME * march + side * 0.16) * 0.5);
		ink = beat < 0.5 ? color : second;
		float part = fract(beat * 2.0);
		body *= smoothstep(0.0, 0.05, part) * smoothstep(0.66, 0.61, part);
	} else if (pattern == 2) {
		float part = fract(along * dashes - TIME * march);
		body *= smoothstep(0.0, 0.08, part) * smoothstep(0.55, 0.47, part);
	}
	ALBEDO = ink.rgb;
	ALPHA = ink.a * body * step(along, shown);
}
