shader_type spatial;
// 자료 그림(data)에서 자리를 읽어 점을 찍는다. 점은 멀리서도 화면에서 정한 크기로 보인다.
// data: xyz 자리, w 크기 무게(0~1). tint: 점마다의 색.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D data : filter_nearest, repeat_disable;
uniform sampler2D tint : source_color, filter_nearest, repeat_disable;
uniform int across = 256;
uniform bool tinted = false;
uniform vec4 color : source_color = vec4(1.0);
uniform vec2 sizes = vec2(2.0, 7.0);   // 가장 작은 점과 가장 큰 점(px, 세로 1080 기준)
uniform float strength = 1.0;
uniform bool ringed = false;           // 둘레에 고리를 두른다(행성을 거느린 별)
uniform vec2 fade = vec2(7.0, 11.5);    // 가운데에서 이만큼 멀어지면 흐려진다(장면 단위)
uniform float rest = 0.10;             // 다 흐려져도 남는 밝기
uniform bool weigh_far = false;        // w 가 겉보기 등급일 때 거리로 실제 밝기를 셈한다
varying float power;
varying vec3 ink;
varying float pixels;
varying float near;

void vertex() {
	ivec2 cell = ivec2(INSTANCE_ID % across, INSTANCE_ID / across);
	vec4 entry = texelFetch(data, cell, 0);
	power = entry.w;
	if (weigh_far) {
		float absolute = entry.w - 5.0 * log(max(length(entry.xyz), 0.02) * 306601.0) / log(10.0) + 5.0;
		power = clamp((-19.5 - absolute) / 6.5, 0.0, 1.0);
	}
	ink = tinted ? texelFetch(tint, cell, 0).rgb : color.rgb;
	vec4 world = MODEL_MATRIX * vec4(entry.xyz, 1.0);
	near = mix(rest, 1.0, 1.0 - smoothstep(fade.x, fade.y, length(world.xyz)));
	vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * world;
	pixels = mix(sizes.x, sizes.y, power) * VIEWPORT_SIZE.y / 1080.0;
	clip.xy += (UV * 2.0 - 1.0) * pixels / VIEWPORT_SIZE * clip.w;
	POSITION = clip;
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float glow;
	if (ringed) {
		float soft = 2.4 / pixels;
		glow = smoothstep(0.34 + soft, 0.34 - soft, r) + smoothstep(soft, 0.0, abs(r - 0.82)) * 0.55;
	} else {
		glow = smoothstep(1.0, 0.0, r);
		glow *= glow;
	}
	ALBEDO = ink * glow * strength * mix(0.45, 1.0, power) * near;
}
