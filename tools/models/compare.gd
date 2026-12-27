extends SceneTree
## 줄이기 전과 뒤의 모형을 같은 빛에서 나란히 찍고, 얼마나 달라 보이는지 잰다.
##   godot --path . --script res://tools/models/compare.gd -- <앞 폴더> <뒤 폴더> <그림을 둘 폴더> [이름,이름…]
## 여러 벌이 한자리에 겹친 모형(팽이, 딱지)은 이름 뒤에 +를 붙이면 조각마다 따로 찍는다.
## 한 모형을 앞쪽과 뒤쪽 비스듬한 두 곳에서 찍는다. "티"는 모형이 차지한 자리에서 눈에 띄게(색 0.12 넘게) 달라진 점의 몫(%)이다.

const Clay := preload("res://scenes/common/clay.gd")
const SIDE := 640
const SEEN := 0.12

var _cam: Camera3D


func _initialize() -> void:
	_run.call_deferred()


func _stand(path: String, only: String) -> Node3D:
	var bundle: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	var parts: Dictionary = bundle.get_meta("parts")
	var kinds: Dictionary = bundle.get_meta("materials")
	var pivots: Dictionary = (bundle.get_meta("rig") as Dictionary).get("pivots", {})
	var out := Node3D.new()
	for part: String in parts:
		if not only.is_empty() and part != only:
			continue
		var skin := MeshInstance3D.new()
		skin.mesh = parts[part]
		skin.material_override = Clay.material(kinds[part])
		if pivots.has(part):
			skin.position = Clay.to_vector(pivots[part])
		out.add_child(skin)
	return out


func _box(node: Node3D) -> AABB:
	var box := AABB()
	for index: int in range(node.get_child_count()):
		var skin: MeshInstance3D = node.get_child(index)
		var own := skin.transform * skin.mesh.get_aabb()
		box = own if index == 0 else box.merge(own)
	return box


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var names: PackedStringArray = args[3].split(",") if args.size() > 3 else PackedStringArray()
	DirAccess.make_dir_recursive_absolute(args[2])
	root.size = Vector2i(SIDE * 2, SIDE)
	root.mesh_lod_threshold = 0.0
	root.msaa_3d = Viewport.MSAA_4X
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.background_color = Color("#cfe3ef")
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color.WHITE
	air.environment.ambient_light_energy = 0.55
	root.add_child(air)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.6, 0.0)
	root.add_child(sun)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.position = Vector3(0, 0, 40)
	root.add_child(_cam)
	_cam.make_current()
	var jobs: Array[PackedStringArray] = []
	for file: String in DirAccess.get_files_at(args[0]):
		var name := file.get_basename()
		if not file.ends_with(".res") or not FileAccess.file_exists("%s/%s" % [args[1], file]):
			continue
		if names.is_empty() or names.has(name):
			jobs.append(PackedStringArray([file, "", name]))
		if names.has(name + "+"):
			for part: String in (load(args[0] + "/" + file) as Resource).get_meta("parts"):
				jobs.append(PackedStringArray([file, part, name + "+" + part]))
	for job: PackedStringArray in jobs:
		var name := job[2]
		var pair: Array[Node3D] = [_stand(args[0] + "/" + job[0], job[1]), _stand(args[1] + "/" + job[0], job[1])]
		var box := _box(pair[0])
		var wide := box.size.length() * 1.04
		_cam.size = wide
		for node: Node3D in pair:
			root.add_child(node)
		var worst := 0.0
		for view: int in range(2):
			for index: int in range(2):
				var turn := Basis.from_euler(Vector3(0.32, (PI + 0.5) if view == 0 else 0.5, 0.0), EULER_ORDER_XYZ)
				pair[index].transform = Transform3D(turn, Vector3((index - 0.5) * wide, 0, 0) - turn * box.get_center())
			for _frame: int in range(2):
				await process_frame
			await RenderingServer.frame_post_draw
			var shot := root.get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			worst = maxf(worst, _apart(shot))
			shot.save_jpg("%s/%s_%d.jpg" % [args[2], name, view], 0.9)
		print("C %-18s %6.2f" % [name, worst])
		for node: Node3D in pair:
			node.queue_free()
	quit()


## 눈으로 보는 크기(320점)로 줄여서 왼쪽 반과 오른쪽 반을 견준다.
func _apart(shot: Image) -> float:
	var small := shot.duplicate() as Image
	small.resize(640, 320, Image.INTERPOLATE_LANCZOS)
	var bytes := small.get_data()
	var back := [bytes[0], bytes[1], bytes[2]]
	var body := 0
	var off := 0
	for y: int in range(320):
		for x: int in range(320):
			var a := (y * 640 + x) * 3
			var b := a + 320 * 3
			var inside := absi(bytes[a] - back[0]) + absi(bytes[a + 1] - back[1]) + absi(bytes[a + 2] - back[2]) > 12
			var apart := maxi(maxi(absi(bytes[a] - bytes[b]), absi(bytes[a + 1] - bytes[b + 1])), absi(bytes[a + 2] - bytes[b + 2]))
			body += 1 if inside else 0
			off += 1 if apart > SEEN * 255.0 else 0
	return 100.0 * off / maxi(1, body)
