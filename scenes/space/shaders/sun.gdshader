// 태양 표면: 움직이는 쌀알무늬. 밝기를 1 보다 크게 내보내 화면 번짐(glow)을 얻는다.
shader_type spatial;
render_mode unshaded;

uniform vec3 color_hot : source_color = vec3(1.0, 0.96, 0.8);
uniform vec3 color_cool : source_color = vec3(1.0, 0.55, 0.12);
uniform float energy = 2.6;

varying vec3 local_position;
varying vec3 view_normal;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.71, 0.113, 0.419));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1.0, 0.0, 0.0)), f.x),
			mix(hash(i + vec3(0.0, 1.0, 0.0)), hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(hash(i + vec3(0.0, 0.0, 1.0)), hash(i + vec3(1.0, 0.0, 1.0)), f.x),
			mix(hash(i + vec3(0.0, 1.0, 1.0)), hash(i + vec3(1.0, 1.0, 1.0)), f.x), f.y),
		f.z);
}

void vertex() {
	local_position = VERTEX;
	view_normal = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 p = normalize(local_position);
	float slow = TIME * 0.03;
	float cells = noise(p * 9.0 + vec3(slow, -slow, slow * 0.5)) * 0.6
			+ noise(p * 22.0 + vec3(-slow * 2.0, slow, 0.0)) * 0.4;
	vec3 surface = mix(color_cool, color_hot, smoothstep(0.25, 0.8, cells));
	float limb = pow(max(view_normal.z, 0.0), 0.45);
	ALBEDO = surface * energy * (0.55 + 0.45 * limb);
}
