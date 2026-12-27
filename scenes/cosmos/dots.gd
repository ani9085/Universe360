extends MultiMeshInstance3D
## 점 수만 개를 한 번에 찍는다. 자리는 그림(텍스처) 한 장에 담아 셰이더가 읽으므로, 자료를 하나씩 돌며 메시를 만들지 않는다.

const DotShader := preload("res://scenes/cosmos/shaders/dots.gdshader")
const ACROSS := 256

var paint: ShaderMaterial


## values: 점마다 네 수(x, y, z, 크기 무게 0~1 또는 등급). options: color, sizes, strength, ringed, weigh_far, tints(PackedByteArray RGB)
func setup(values: PackedFloat32Array, options: Dictionary = {}) -> MultiMeshInstance3D:
	var count := int(values.size() / 4)
	var down := maxi(int(ceil(count / float(ACROSS))), 1)
	var filled := values.duplicate()
	filled.resize(ACROSS * down * 4)
	paint = ShaderMaterial.new()
	paint.shader = DotShader
	paint.set_shader_parameter("data", ImageTexture.create_from_image(
			Image.create_from_data(ACROSS, down, false, Image.FORMAT_RGBAF, filled.to_byte_array())))
	paint.set_shader_parameter("across", ACROSS)
	if options.has("tints"):
		var tints: PackedByteArray = (options["tints"] as PackedByteArray).duplicate()
		tints.resize(ACROSS * down * 3)
		paint.set_shader_parameter("tint", ImageTexture.create_from_image(Image.create_from_data(ACROSS, down, false, Image.FORMAT_RGB8, tints)))
		paint.set_shader_parameter("tinted", true)
	for key: String in ["color", "sizes", "strength", "ringed", "weigh_far", "fade", "rest"]:
		if options.has(key):
			paint.set_shader_parameter(key, options[key])
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = quad
	many.instance_count = count
	# 모든 점의 변환을 '그대로'로 채운다. 자리는 셰이더가 옮긴다.
	var buffer := PackedFloat32Array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0])
	while buffer.size() < count * 12:
		buffer.append_array(buffer)
	buffer.resize(count * 12)
	many.buffer = buffer
	multimesh = many
	material_override = paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -1.0e6, Vector3.ONE * 2.0e6)
	return self
