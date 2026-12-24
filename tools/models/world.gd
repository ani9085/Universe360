extends SceneTree
## 꼬마 행성 미리보기: Godot --script res://tools/models/world.gd -- 폴더 세계ID[@방위,거리,높이,걸어간 거리,올려다보기(도)] …
## 게임 규칙 없이 무대(world_scene)만 세우고 한 장씩 찍는다.

const WorldScene := preload("res://scenes/surface/world_scene.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const Catalog := preload("res://src/catalog/catalog.gd")
const Ephemeris := preload("res://src/catalog/ephemeris.gd")
const Terrain := preload("res://src/colony/terrain_generator.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var catalog: RefCounted = Catalog.load_default()
	var ephemeris: RefCounted = Ephemeris.new(catalog)
	for spec: String in args.slice(1):
		var id := spec.get_slice("@", 0)
		var view: PackedStringArray = (spec.get_slice("@", 1) if "@" in spec else "").split(",", false)
		var turn := deg_to_rad(float(view[0]) if view.size() > 0 else 0.0)
		var far := float(view[1]) if view.size() > 1 else 34.0
		var high := float(view[2]) if view.size() > 2 else 16.0
		var began := Time.get_ticks_msec()
		var world: Node3D = WorldScene.new()
		root.add_child(world)
		world.build(id, {"catalog": catalog, "ephemeris": ephemeris, "jd": 2461406.5}, {"seed": Terrain.hash_string(id) % 100000, "deposits": []})
		print("%s %d ms, 상징물 %s, 집 %d" % [id, Time.get_ticks_msec() - began, world.landmark, world.homes.size()])
		var camera := Camera3D.new()
		camera.far = 12000.0
		camera.near = 0.3
		camera.fov = 52.0
		root.add_child(camera)
		var walk := float(view[3]) if view.size() > 3 else 0.0      # 카메라가 서 있는 곳을 이만큼 옮긴다(m)
		var way := Vector2(sin(turn), -cos(turn))
		var focus_flat := way * walk
		var up := PlanetMap.normal_at(focus_flat.x, focus_flat.y)
		var focus: Vector3 = world.point(focus_flat.x, focus_flat.y, 4.0)
		var ahead := (PlanetMap.to_sphere(focus_flat.x + way.x, focus_flat.y + way.y) - PlanetMap.to_sphere(focus_flat.x, focus_flat.y)).normalized()
		camera.position = focus - ahead * far + up * high
		camera.look_at(focus + ahead * 10.0 + up * 3.0, up)
		if view.size() > 4:
			camera.rotate_object_local(Vector3.RIGHT, deg_to_rad(float(view[4])))
		camera.make_current()
		for frame: int in range(30):
			world.follow(camera.global_transform, up, focus, 0.016)
			await process_frame
		root.get_texture().get_image().save_png("%s/%s.png" % [args[0], spec.replace("@", "_").replace(",", "_")])
		print("  그리기 호출 %d, 삼각형 %d" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		world.queue_free()
		camera.queue_free()
		await process_frame
	quit()
