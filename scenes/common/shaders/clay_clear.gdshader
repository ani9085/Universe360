shader_type spatial;
// 점토 재질의 비치는 짝. 시선을 가린 나무와 집이 잠깐 입는다(see_through.gd). 늘 쓰는 재질에 ALPHA 를 넣으면 모든 모형이 느려진다.
render_mode depth_prepass_alpha, cull_back, diffuse_lambert_wrap, specular_schlick_ggx;
#define CLEAR
#include "res://scenes/common/shaders/clay.gdshaderinc"
