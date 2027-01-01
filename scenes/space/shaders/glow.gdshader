// 항상 카메라를 보는 빛 번짐 원판(태양 코로나, 엔진 불꽃, 항성 표식).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.8, 0.5);
uniform float strength = 1.0;
uniform float falloff = 2.4;
uniform float clear : hint_range(0.0, 1.0) = 0.0;        // 시선을 가리면 1 쪽으로 간다(see_through.gd)

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz),
			INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz),
			INV_VIEW_MATRIX[2] * length(MODEL_MATRIX[2].xyz), MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	float distance_to_center = length(UV - vec2(0.5)) * 2.0;
	float glow = pow(max(1.0 - distance_to_center, 0.0), falloff);
	ALBEDO = color * glow * strength;
	ALPHA *= glow * (1.0 - clear);
}
