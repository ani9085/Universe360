shader_type spatial;
// 바다가 있는 손바닥만 한 행성. 꼭짓점에는 뭍의 색과 물의 깊이(UV.x)만 싣고, 바다와 모래와 풀은 점마다 가른다.
// 꼭짓점에서 색까지 갈라 놓으면 해안선이 그물을 따라 톱니가 진다. 빛은 점토 재질(clay.gdshader)과 같다.
render_mode cull_back, diffuse_lambert_wrap, specular_schlick_ggx;

uniform vec3 sand : source_color;
uniform vec3 shallow : source_color;
uniform vec3 deep : source_color;

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void vertex() {
	COLOR.rgb = to_linear(COLOR.rgb);
}

void fragment() {
	float wet = smoothstep(0.055, -0.055, UV.x);
	vec3 base = mix(COLOR.rgb, sand, smoothstep(0.0, 0.25, wet));
	ALBEDO = mix(base, mix(shallow, deep, smoothstep(0.75, 1.0, wet)), smoothstep(0.35, 0.65, wet));
	ROUGHNESS = 0.66;
	SPECULAR = 0.32;
	RIM = 0.28;
	RIM_TINT = 0.65;
}
