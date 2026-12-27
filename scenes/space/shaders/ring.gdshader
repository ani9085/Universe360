// 행성 고리. 평면 사각형에 동심원 띠를 그린다.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_opaque;

uniform vec3 color : source_color = vec3(0.86, 0.78, 0.62);
uniform float inner = 0.55;
uniform float opacity = 0.8;

float hash(float n) {
	return fract(sin(n * 91.345) * 47453.5453);
}

void fragment() {
	float radius = length(UV - vec2(0.5)) * 2.0;
	if (radius < inner || radius > 1.0) {
		discard;
	}
	float t = (radius - inner) / (1.0 - inner);
	float cell = floor(t * 46.0);
	float bands = mix(hash(cell), hash(cell + 1.0), smoothstep(0.0, 1.0, fract(t * 46.0)));
	float gap = smoothstep(0.02, 0.05, abs(t - 0.62));
	float edge = smoothstep(0.0, 0.06, t) * smoothstep(1.0, 0.92, t);
	ALBEDO = color * (0.55 + 0.45 * bands);
	ALPHA = opacity * edge * (0.35 + 0.65 * bands) * mix(0.15, 1.0, gap);
}
