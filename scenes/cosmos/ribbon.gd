extends MeshInstance3D
## 화면에서 늘 같은 굵기로 보이는 선 하나(궤도, 우편로, 거리 눈금).

const RibbonShader := preload("res://scenes/cosmos/shaders/ribbon.gdshader")

var paint: ShaderMaterial


func setup(color: Color, wide: float, pattern: int = 0) -> MeshInstance3D:
	paint = ShaderMaterial.new()
	paint.shader = RibbonShader
	paint.set_shader_parameter("color", color)
	paint.set_shader_parameter("wide", wide)
	paint.set_shader_parameter("pattern", pattern)
	material_override = paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return self


## points 를 잇는다. closed 면 끝과 처음도 잇는다.
func draw_line(points: PackedVector3Array, closed: bool = false) -> void:
	var count := points.size()
	if count < 2:
		mesh = null
		return
	var last := count if closed else count - 1
	var spots := PackedVector3Array()
	var ways := PackedVector3Array()
	var uvs := PackedVector2Array()
	for index: int in range(last + 1):
		var here := points[index % count]
		var before := points[posmod(index - 1, count)] if closed else points[maxi(index - 1, 0)]
		var after := points[(index + 1) % count] if closed else points[mini(index + 1, count - 1)]
		var way := (after - before).normalized()
		for side: int in range(2):
			spots.append(here)
			ways.append(way)
			uvs.append(Vector2(side, float(index) / last))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = spots
	arrays[Mesh.ARRAY_NORMAL] = ways
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrays)
	mesh = made
	extra_cull_margin = 40.0


static func circle(radius: float, count: int = 128) -> PackedVector3Array:
	var points := PackedVector3Array()
	for index: int in range(count):
		var turn := TAU * index / count
		points.append(Vector3(cos(turn), 0, sin(turn)) * radius)
	return points
