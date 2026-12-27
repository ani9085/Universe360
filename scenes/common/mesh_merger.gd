extends RefCounted
## 작은 모형 여러 개를 한 덩어리로 합쳐 그리기 호출을 줄인다.
## 색은 꼭짓점 색으로 옮기고, 빛나는 재질은 따로 한 덩어리로 묶는다 → 묶음마다 그리기 최대 2번.
## 반투명·무광(unshaded)·셰이더 재질은 합치지 않고 그대로 둔다.

const GlowShader := preload("res://scenes/common/vertex_glow.gdshader")

static var _lit_material: StandardMaterial3D
static var _glow_material: ShaderMaterial


## root 아래 모형을 root 자신의 좌표로 합친다. skip 에 든 노드와 그 아래는 건드리지 않는다.
static func merge(root: Node3D, skip: Array = []) -> void:
	var lit := {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
	var glow := {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
	var done: Array = []
	_collect(root, Transform3D.IDENTITY, skip, lit, glow, done)
	_commit(root, lit, glow, done)


## 같은 부모 아래에 있는 여러 노드를 target(같은 부모의 자식, 원점)에 한 덩어리로 합친다.
static func merge_many(nodes: Array, target: Node3D) -> void:
	var lit := {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
	var glow := {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
	var done: Array = []
	for node: Node3D in nodes:
		_collect(node, node.transform, [], lit, glow, done)
	_commit(target, lit, glow, done)


static func _collect(node: Node, xform: Transform3D, skip: Array, lit: Dictionary, glow: Dictionary, done: Array) -> void:
	for child: Node in node.get_children():
		if child in skip or not child is Node3D:
			continue
		var child_xform: Transform3D = xform * (child as Node3D).transform
		if child is MeshInstance3D and _mergeable(child):
			_append(child, child_xform, lit, glow)
			done.append(child)
		_collect(child, child_xform, skip, lit, glow, done)


static func _mergeable(instance: MeshInstance3D) -> bool:
	var material: Material = instance.material_override
	if instance.mesh == null or not material is StandardMaterial3D or not instance.visible:
		return false
	var standard: StandardMaterial3D = material
	return standard.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED \
			and standard.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED \
			and instance.mesh.get_surface_count() == 1


static func _append(instance: MeshInstance3D, xform: Transform3D, lit: Dictionary, glow: Dictionary) -> void:
	var arrays: Array = instance.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if vertices.is_empty():
		return
	var normals: Variant = arrays[Mesh.ARRAY_NORMAL]
	var indices: Variant = arrays[Mesh.ARRAY_INDEX]
	var material: StandardMaterial3D = instance.material_override
	var batch: Dictionary = lit
	var color: Color = material.albedo_color
	color.a = 1.0
	if material.emission_enabled:
		batch = glow
		color = material.emission
		color.a = clampf(material.emission_energy_multiplier / 4.0, 0.02, 1.0)
	var base: int = batch["v"].size()
	var normal_basis: Basis = xform.basis.inverse().transposed()
	var out_vertices: PackedVector3Array = batch["v"]
	var out_normals: PackedVector3Array = batch["n"]
	var out_colors: PackedColorArray = batch["c"]
	var out_indices: PackedInt32Array = batch["i"]
	for index: int in range(vertices.size()):
		out_vertices.append(xform * vertices[index])
		var normal: Vector3 = normals[index] if normals != null else Vector3.UP
		out_normals.append((normal_basis * normal).normalized())
		out_colors.append(color)
	if indices != null and not (indices as PackedInt32Array).is_empty():
		for index: int in indices:
			out_indices.append(base + index)
	else:
		for index: int in range(vertices.size()):
			out_indices.append(base + index)
	batch["v"] = out_vertices
	batch["n"] = out_normals
	batch["c"] = out_colors
	batch["i"] = out_indices


static func _commit(target: Node3D, lit: Dictionary, glow: Dictionary, done: Array) -> void:
	for instance: Node in done:
		instance.get_parent().remove_child(instance)
		instance.queue_free()
	for entry: Array in [[lit, false], [glow, true]]:
		var batch: Dictionary = entry[0]
		if (batch["v"] as PackedVector3Array).is_empty():
			continue
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = batch["v"]
		arrays[Mesh.ARRAY_NORMAL] = batch["n"]
		arrays[Mesh.ARRAY_COLOR] = batch["c"]
		arrays[Mesh.ARRAY_INDEX] = batch["i"]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var merged := MeshInstance3D.new()
		merged.mesh = mesh
		merged.material_override = _glow() if entry[1] else _lit()
		if entry[1]:
			merged.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		target.add_child(merged)


static func _lit() -> StandardMaterial3D:
	if _lit_material == null:
		_lit_material = StandardMaterial3D.new()
		_lit_material.vertex_color_use_as_albedo = true
		_lit_material.vertex_color_is_srgb = true
		_lit_material.roughness = 0.75
		_lit_material.metallic = 0.05
	return _lit_material


static func _glow() -> ShaderMaterial:
	if _glow_material == null:
		_glow_material = ShaderMaterial.new()
		_glow_material.shader = GlowShader
	return _glow_material
