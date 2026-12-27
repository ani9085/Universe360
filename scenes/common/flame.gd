extends RefCounted
## 로켓 불꽃 판 한 장. 노즐 자리에 두면 배의 -Y 쪽으로 뻗는다. power 로 길이를 바꾼다.

const FlameShader := preload("res://scenes/common/shaders/flame.gdshader")


static func make(wide: float, long: float, seed: float = 0.0) -> MeshInstance3D:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-1.4, 0, 0), Vector3(1.4, 0, 0), Vector3(1.4, 1.02, 0), Vector3(-1.4, 1.02, 0)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = AABB(Vector3(-1.4, -1.1, -1.4), Vector3(2.8, 2.2, 2.8))
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.scale = Vector3(wide, long, wide)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := ShaderMaterial.new()
	paint.shader = FlameShader
	paint.set_shader_parameter("seed", seed)
	node.material_override = paint
	return node


static func burn(node: MeshInstance3D, power: float) -> void:
	node.visible = power > 0.02
	(node.material_override as ShaderMaterial).set_shader_parameter("power", power)
