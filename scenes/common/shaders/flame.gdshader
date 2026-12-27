shader_type spatial;
// 만화 같은 로켓 불꽃. 배의 세로축(노즐에서 -Y)을 따라 길쭉한 판을 카메라 쪽으로 돌려 세우고, 색 띠 넷으로 그린다.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform, blend_mix;

uniform float power : hint_range(0.0, 1.5) = 1.0;
uniform vec3 rim_color : source_color = vec3(0.86, 0.22, 0.13);
uniform vec3 outer_color : source_color = vec3(1.0, 0.48, 0.13);
uniform vec3 inner_color : source_color = vec3(1.0, 0.79, 0.24);
uniform vec3 core_color : source_color = vec3(1.0, 0.97, 0.82);
uniform float seed = 0.0;

varying vec2 spot;
varying float broad;      // 옆에서 볼수록 1. 꽁무니에서 보면 판이 선으로 눌리므로 감춘다

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	// 판: x -1..1 (너비), y 0..1 (노즐에서 끝까지)
	vec3 center = MODEL_MATRIX[3].xyz;
	vec3 axis = -normalize(MODEL_MATRIX[1].xyz);
	vec3 toward = normalize(CAMERA_POSITION_WORLD - center);
	vec3 side = cross(axis, toward);
	broad = smoothstep(0.2, 0.5, length(side));
	side = length(side) > 0.001 ? normalize(side) : normalize(MODEL_MATRIX[0].xyz);
	float wide = length(MODEL_MATRIX[0].xyz);
	float tall = length(MODEL_MATRIX[1].xyz);
	spot = VERTEX.xy;
	vec3 world = center + side * VERTEX.x * wide + axis * VERTEX.y * tall;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float length_ = max(power, 0.001);
	float y = spot.y / min(length_, 1.0);
	float t = TIME * 5.5 + seed;
	float wave = noise(vec2(spot.x * 1.7 + seed, spot.y * 3.4 - t)) - 0.5;
	float lick = noise(vec2(spot.x * 4.2 - seed, spot.y * 7.0 - t * 1.7)) - 0.5;
	float body = mix(0.42, 0.86, smoothstep(0.0, 0.22, y)) * pow(max(1.0 - y, 0.0), 0.72);
	float d = abs(spot.x + wave * 0.42 * y) / max(body, 0.001) + lick * 0.55 * smoothstep(0.05, 0.7, y);
	float soft = min(fwidth(d) * 1.2 + 0.02, 0.3);       // 불꽃 끝에서는 d 가 갑자기 커져 가는 선이 남는다
	float shown = (1.0 - smoothstep(1.0 - soft, 1.0 + soft, d)) * step(0.0, 1.0 - y);
	vec3 paint = rim_color;
	paint = mix(paint, outer_color, 1.0 - smoothstep(0.84 - soft, 0.84 + soft, d + y * 0.12));
	paint = mix(paint, inner_color, 1.0 - smoothstep(0.58 - soft, 0.58 + soft, d + y * 0.26));
	paint = mix(paint, core_color, 1.0 - smoothstep(0.32 - soft, 0.32 + soft, d + y * 0.42));
	ALBEDO = paint * mix(1.05, 1.5, 1.0 - smoothstep(0.2, 0.7, d + y * 0.3));
	ALPHA = shown * smoothstep(0.0, 0.05, power) * broad;
}
