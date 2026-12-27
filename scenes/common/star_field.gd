extends RefCounted
## 실제 별하늘. data/cosmos/sky.bin(맨눈으로 보이는 별 8,785개의 3차원 위치와 밝기)을 읽어,
## 우주 어느 곳에서 보든 그 자리에서 보이는 밝기와 방향으로 다시 셈해 그린다. 태양도 별 하나로 넣는다.

const StarShader := preload("res://scenes/common/shaders/stars.gdshader")
const PATH := "res://data/cosmos/sky.bin"
const SUN_ABSOLUTE := 4.83
const OWN := 0.12              ## 이보다 가까운 별(광년)은 그 마을의 해다. 하늘의 별로는 그리지 않는다

static var _sky: PackedFloat32Array = PackedFloat32Array()


static func sky() -> PackedFloat32Array:
	if _sky.is_empty():
		var file := FileAccess.open(PATH, FileAccess.READ)
		if file != null:
			_sky = file.get_buffer(file.get_length()).to_float32_array()
		else:
			push_error("별 자료를 읽지 못했습니다: %s" % PATH)
	return _sky


## 빛깔 지수(B−V)를 눈에 보이는 색으로.
static func color_of(index: float) -> Color:
	var t := clampf(index, -0.3, 1.8)
	if t < 0.4:
		return Color("#a9c4ff").lerp(Color("#f4f6ff"), (t + 0.3) / 0.7)
	if t < 0.9:
		return Color("#f4f6ff").lerp(Color("#ffe3b0"), (t - 0.4) / 0.5)
	return Color("#ffe3b0").lerp(Color("#ff9d66"), (t - 0.9) / 0.9)


static func _among(spots: Array, place: Vector3) -> bool:
	for spot: Vector3 in spots:
		if absf(spot.x - place.x) < 0.02 and absf(spot.y - place.y) < 0.02 and absf(spot.z - place.z) < 0.02:
			return true
	return false


## position: 보는 곳(광년, 은하 좌표). turn: 은하 좌표 → 화면 좌표. 밝기 한계 faint 등급까지.
static func create(position: Vector3, turn: Basis, radius: float, options: Dictionary = {}) -> MeshInstance3D:
	var faint: float = options.get("faint", 6.3)
	var gain: float = options.get("gain", 1.0)
	var omit: Array = options.get("omit", [])      # 따로 그리는 별의 자리(광년)
	var data := sky()
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var corners := PackedVector2Array()
	var sizes := PackedVector2Array()
	var indices := PackedInt32Array()
	var count := int(data.size() / 5)
	for index: int in range(count + 1):
		var place: Vector3
		var magnitude: float
		var tint: float
		if index < count:
			place = Vector3(data[index * 5], data[index * 5 + 1], data[index * 5 + 2])
			magnitude = data[index * 5 + 3]
			tint = data[index * 5 + 4]
		else:
			place = Vector3.ZERO
			magnitude = 0.0
			tint = 0.65
		var away := place - position
		var distance := away.length()
		if index == count:
			if distance < 0.05:
				continue   # 태양계 안이면 태양은 별이 아니라 해다
			magnitude = SUN_ABSOLUTE + 5.0 * log(distance / 32.6156) / log(10.0)
		else:
			if distance < OWN or (not omit.is_empty() and _among(omit, place)):
				continue
			var from_sun := maxf(place.length(), 0.01)
			magnitude += 5.0 * log(distance / from_sun) / log(10.0)
		if magnitude > faint:
			continue
		var way := (turn * (away / distance)).normalized() * radius
		# 밝은 별은 조금 크게, 어두운 별은 옅게. 눈이 느끼는 정도에 맞춘 그림 표현이다.
		var power := clampf((faint - magnitude) / (faint + 1.5), 0.0, 1.0)
		var size := lerpf(0.0011, 0.0062, pow(power, 2.1))
		if magnitude < -1.5:
			# 지구에서는 볼 수 없을 만큼 밝은 별(좀생이별의 자매들)
			size *= 1.0 + 0.9 * clampf((-1.5 - magnitude) / 6.0, 0.0, 1.0)
		var color := color_of(tint)
		color.a = clampf(lerpf(0.22, 1.0, pow(power, 0.75)) * gain, 0.0, 1.0)
		var base := points.size()
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			points.append(way)
			colors.append(color)
			corners.append(corner)
			sizes.append(Vector2(size * radius, power))
		indices.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))
	var node := MeshInstance3D.new()
	node.name = "Stars"
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if points.is_empty():
		return node
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = corners
	arrays[Mesh.ARRAY_TEX_UV2] = sizes
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	node.mesh = mesh
	var material := ShaderMaterial.new()
	material.shader = StarShader
	material.render_priority = -100
	node.material_override = material
	node.extra_cull_margin = radius
	return node
