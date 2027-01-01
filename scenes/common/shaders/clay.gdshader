shader_type spatial;
// 점토 인형 재질: 꼭짓점 색(sRGB) + 알파에 구운 그늘. 빛이 부드럽게 감기고 손자국이 아주 얕게 남는다.
render_mode cull_back, diffuse_lambert_wrap, specular_schlick_ggx;
#include "res://scenes/common/shaders/clay.gdshaderinc"
