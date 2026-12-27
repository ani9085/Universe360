// 묶은 모형 중 빛나는 부분. 꼭짓점 색(rgb)이 빛깔이고 알파에 밝기(÷4)가 들어 있다.
shader_type spatial;

void fragment() {
	vec3 tint = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = tint;
	EMISSION = tint * COLOR.a * 4.0;
	ROUGHNESS = 0.5;
}
