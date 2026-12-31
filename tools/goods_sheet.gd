extends SceneTree
## 가구와 오브제를 한 장에 늘어놓고 찍는다. 빚는 법(scenes/inside/goods_maker.gd)을 고친 다음 눈으로 본다.
##   tools/aside.sh --audio-driver Dummy --path . -s tools/goods_sheet.gd -- <저장할 그림.png> [종류,종류…]
## 종류를 적지 않으면 모두. 줄마다 종류 하나이고, 칸마다 부분의 모양을 하나씩 바꾼다.

const Goods := preload("res://src/content/goods.gd")
const Papers := preload("res://src/content/papers.gd")
const Maker := preload("res://scenes/inside/goods_maker.gd")

const CELL := 4.4


func _initialize() -> void:
	_draw.call_deferred()


func _draw() -> void:
	var words := OS.get_cmdline_user_args()
	var kinds: Array = Array(words[1].split(",")) if words.size() > 1 else Goods.GOODS.keys()
	var rows: Array = []
	for kind: String in kinds:
		var row: Array = []
		if kind == Goods.OWN:
			for index: int in range(Goods.BITS.size()):
				row.append({"kind": "own", "size": 1, "parts": [0], "skins": [], "bits": [[index, 0, 0, 0, 0, 0, 1, (index * 5 + 3) % 24, 0]]})
		else:
			var parts: Array = Goods.GOODS[kind]["parts"]
			for part: int in range(parts.size()):
				for option: int in range(parts[part][1].size()):
					var made := Goods.fresh(kind)
					made["parts"][part] = option
					if part > 0 and option == parts[part][1].size() - 1:
						made["skins"][0] = [made["skins"][0][0], 1 + (rows.size() * 5 + part * 3) % (Papers.size() - 1)]
					row.append(made)
		rows.append(row)
	var most := 0
	for row: Array in rows:
		most = maxi(most, row.size())
	var port := SubViewport.new()
	port.own_world_3d = true
	port.msaa_3d = Viewport.MSAA_4X
	port.size = Vector2i(most * 150, rows.size() * 170)
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#e9e2d2")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#dfe9f5")
	environment.ambient_light_energy = 0.62
	var world := WorldEnvironment.new()
	world.environment = environment
	port.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#fff0d8")
	sun.light_energy = 0.95
	sun.rotation = Vector3(deg_to_rad(-40.0), deg_to_rad(-30.0), 0)
	port.add_child(sun)
	var tall := CELL * 170.0 / 150.0
	var began := Time.get_ticks_msec()
	var faces := 0
	for line: int in range(rows.size()):
		for index: int in range(rows[line].size()):
			var design: Dictionary = rows[line][index]
			var node: Node3D = Maker.node(design)
			var place := Goods.place_of(design)
			var room := Goods.room_of(design)
			var grow := minf(3.3 / maxf(maxf(room.x, room.z), room.y), 1.6)
			node.scale = Vector3.ONE * grow
			node.rotation = Vector3(0.36, -0.5, 0) if place in ["floor", "hang"] else Vector3(0.12, -0.4, 0)
			if place == "rug":
				node.rotation = Vector3(0.9, 0, 0)
			node.position = Vector3((index + 0.5) * CELL, -(line + 0.5) * tall - (room.z * grow * 0.5 if place == "floor" else (-room.z * grow * 0.5 if place == "hang" else 0.0)), 0)
			port.add_child(node)
			var mesh: ArrayMesh = node.get_node("body").mesh
			for surface: int in range(mesh.get_surface_count()):
				faces += mesh.surface_get_array_index_len(surface) / 3
	print("%d ms, 삼각형 %d" % [Time.get_ticks_msec() - began, faces])
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = rows.size() * tall
	camera.position = Vector3(most * CELL * 0.5, -rows.size() * tall * 0.5, 40)
	camera.far = 100.0
	port.add_child(camera)
	camera.make_current()
	for _frame: int in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	port.get_texture().get_image().save_png(words[0])
	quit()
