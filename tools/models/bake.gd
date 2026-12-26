extends SceneTree
## build/models_thin/*.bin → assets/models/*.res (압축한 ArrayMesh 묶음, 먼 거리용 단순 모형 포함)
##   godot --headless --path . --script res://tools/models/bake.gd [-- 이름 일부 …]

const RAW := "res://build/models_thin"
const OUT := "res://assets/models"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var wanted := OS.get_cmdline_user_args()
	var total := 0
	var count := 0
	for file: String in DirAccess.get_files_at(RAW):
		if not file.ends_with(".json"):
			continue
		var name := file.get_basename()
		var match_name := wanted.is_empty()
		for word: String in wanted:
			match_name = match_name or name.contains(word)
		if match_name:
			total += _bake(name)
			count += 1
	print("모형 %d개, 꼭짓점 %d" % [count, total])
	quit()


func _bake(name: String) -> int:
	var header: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("%s/%s.json" % [RAW, name]))
	var file := FileAccess.open("%s/%s.bin" % [RAW, name], FileAccess.READ)
	var parts := {}
	var materials := {}
	var total := 0
	for part: Dictionary in header["parts"]:
		var count: int = int(part["verts"])
		var positions := file.get_buffer(count * 12).to_float32_array()
		var normals := file.get_buffer(count * 12).to_float32_array()
		var colors := file.get_buffer(count * 16).to_float32_array()
		var indices := file.get_buffer(int(part["tris"]) * 12).to_int32_array()
		var vertex := PackedVector3Array()
		var normal := PackedVector3Array()
		var color := PackedColorArray()
		vertex.resize(count)
		normal.resize(count)
		color.resize(count)
		for index: int in range(count):
			vertex[index] = Vector3(positions[index * 3], positions[index * 3 + 1], positions[index * 3 + 2])
			normal[index] = Vector3(normals[index * 3], normals[index * 3 + 1], normals[index * 3 + 2])
			color[index] = Color(colors[index * 4], colors[index * 4 + 1], colors[index * 4 + 2], colors[index * 4 + 3])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertex
		arrays[Mesh.ARRAY_NORMAL] = normal
		arrays[Mesh.ARRAY_COLOR] = color
		arrays[Mesh.ARRAY_INDEX] = indices
		var importer := ImporterMesh.new()
		importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, null, "clay", Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		importer.generate_lods(60.0, 25.0, [])
		parts[part["name"]] = importer.get_mesh()
		materials[part["name"]] = part["mat"]
		total += count
	var bundle := Resource.new()
	bundle.set_meta("parts", parts)
	bundle.set_meta("materials", materials)
	bundle.set_meta("rig", header["rig"])
	ResourceSaver.save(bundle, "%s/%s.res" % [OUT, name], ResourceSaver.FLAG_COMPRESS)
	return total
