extends RefCounted
## 점토 모형 창고. tools/models 에서 구운 assets/models/*.res 를 읽고 재질을 함께 쓴다.

const DIR := "res://assets/models/%s.res"
const CLAY_SHADER := preload("res://scenes/common/shaders/clay.gdshader")
const CLEAR_SHADER := preload("res://scenes/common/shaders/clay_clear.gdshader")
const BUBBLE_SHADER := preload("res://scenes/common/shaders/bubble.gdshader")

static var _bundles: Dictionary = {}
static var _materials: Dictionary = {}


## {parts: {이름: ArrayMesh}, materials: {이름: 재질 이름}, rig: {…}}. 없으면 빈 사전.
static func bundle(name: String) -> Dictionary:
	if _bundles.has(name):
		return _bundles[name]
	var path := DIR % name
	var found := {}
	if ResourceLoader.exists(path):
		var resource: Resource = load(path)
		found = {"parts": resource.get_meta("parts"), "materials": resource.get_meta("materials"), "rig": resource.get_meta("rig")}
	else:
		push_error("모형이 없습니다: %s" % name)
	_bundles[name] = found
	return found


static func has_model(name: String) -> bool:
	return ResourceLoader.exists(DIR % name)


static func part(name: String, part_name: String) -> MeshInstance3D:
	var found := bundle(name)
	var node := MeshInstance3D.new()
	node.name = part_name
	if found.is_empty() or not found["parts"].has(part_name):
		push_error("모형 조각이 없습니다: %s/%s" % [name, part_name])
		return node
	node.mesh = found["parts"][part_name]
	node.material_override = material(found["materials"][part_name])
	if found["materials"][part_name] == "glass":
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## 조각을 모두 제자리에 세운 모형 하나(집·소품처럼 움직이지 않는 것).
static func prop(name: String) -> Node3D:
	var root := Node3D.new()
	root.name = name
	var found := bundle(name)
	if found.is_empty():
		return root
	var pivots: Dictionary = found["rig"].get("pivots", {})
	for part_name: String in found["parts"]:
		var node := part(name, part_name)
		if pivots.has(part_name):
			node.position = to_vector(pivots[part_name])
		root.add_child(node)
	return root


static func to_vector(value: Array) -> Vector3:
	return Vector3(value[0], value[1], value[2])


## 모습은 같고 비치게 할 수 있는 짝 재질. 점토는 비치는 그림 코드가 따로 있고, 유리와 빛무리처럼 본디 비치는 것은 제 코드에 clear 가 있다.
## 둘 다 아니면 null.
static func clear_twin(solid: Material) -> Material:
	if solid is ShaderMaterial:
		var shader := (solid as ShaderMaterial).shader
		var names: Array = shader.get_shader_uniform_list().map(func(uniform: Dictionary) -> String: return uniform["name"])
		if shader != CLAY_SHADER and not names.has("clear"):
			return null
		var twin := ShaderMaterial.new()
		twin.shader = CLEAR_SHADER if shader == CLAY_SHADER else shader
		for uniform: String in names:
			var value: Variant = (solid as ShaderMaterial).get_shader_parameter(uniform)
			if value != null:
				twin.set_shader_parameter(uniform, value)
		return twin
	if solid is StandardMaterial3D:
		var twin: StandardMaterial3D = solid.duplicate()
		if twin.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
			twin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		return twin
	return null


## 짝 재질을 얼마나 비치게 할지(0 그대로, 1 안 보임).
static func set_clear(twin: Material, solid: Material, amount: float) -> void:
	if twin is ShaderMaterial:
		(twin as ShaderMaterial).set_shader_parameter("clear", amount)
	else:
		(twin as StandardMaterial3D).albedo_color.a = (solid as StandardMaterial3D).albedo_color.a * (1.0 - amount)


## 꽃과 갈대를 헤치고 선 이들 [Vector4(자리, 몸 너비 m)]. 여덟까지만 본다.
static func tread(feet: Array) -> void:
	var soft: ShaderMaterial = material("soft")
	var many := mini(feet.size(), 8)
	soft.set_shader_parameter("tread_count", many)
	if many > 0:
		var spots := feet.slice(0, 8)
		while spots.size() < 8:
			spots.append(Vector4.ZERO)
		soft.set_shader_parameter("treads", PackedVector4Array(spots))


static func material(kind: String) -> Material:
	if _materials.has(kind):
		return _materials[kind]
	var made: Material
	match kind:
		"glass":
			var glass := ShaderMaterial.new()
			glass.shader = BUBBLE_SHADER
			made = glass
		"gloss":
			var gloss := ShaderMaterial.new()
			gloss.shader = CLAY_SHADER
			gloss.set_shader_parameter("rough", 0.12)
			gloss.set_shader_parameter("print_strength", 0.0)
			gloss.set_shader_parameter("shade_tint", Color.WHITE)
			made = gloss
		"glow":
			var glow := StandardMaterial3D.new()
			glow.vertex_color_use_as_albedo = true
			glow.vertex_color_is_srgb = true
			glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			made = glow
		"ice":
			var ice := ShaderMaterial.new()
			ice.shader = CLAY_SHADER
			ice.set_shader_parameter("rough", 0.22)
			ice.set_shader_parameter("print_strength", 0.05)
			ice.set_shader_parameter("shade_tint", Color(0.45, 0.62, 0.78))
			made = ice
		"soft":
			# 지나가면 옆으로 눕는 꽃과 갈대
			var soft := ShaderMaterial.new()
			soft.shader = CLAY_SHADER
			made = soft
		_:
			var clay := ShaderMaterial.new()
			clay.shader = CLAY_SHADER
			made = clay
	_materials[kind] = made
	return made
