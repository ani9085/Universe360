extends RefCounted
## 꼬마 행성 위에서 눌러 걷기: 집이나 바위가 길을 막아도 돌아서 끝까지 가는지.

const Walker := preload("res://scenes/surface/walker.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const Route := preload("res://scenes/surface/route.gd")
const WorldScene := preload("res://scenes/surface/world_scene.gd")
const WorldLooks := preload("res://scenes/surface/world_looks.gd")
const Clay := preload("res://scenes/common/clay.gd")
const SeeThrough := preload("res://scenes/surface/see_through.gd")
const Footprint := preload("res://scenes/common/footprint.gd")
const Company := preload("res://scenes/surface/company.gd")
const Neighbours := preload("res://scenes/surface/neighbours.gd")
const SurfaceView := preload("res://scenes/surface/surface_view.gd")
const DanceFloor := preload("res://scenes/surface/dance_floor.gd")

const STEP := 0.5              ## 한 번에 걷는 거리(m)
## 예전 걸음으로는 못 나오던 자리 [씨앗, 곳, [[떠난 자리, 누른 자리]]]
const WOODS: Array = [
	[844459, "exo:Kepler-186 f", [[Vector2(-76.1, -95.0), Vector2(-61.3, -9.23)], [Vector2(-74.3, -97.1), Vector2(141.71, 84.82)], [Vector2(-72.0, -102.3), Vector2(-61.3, -9.23)]]],
	[5032, "exo:tau Cet f", [[Vector2(-23, 99), Vector2(-24, 67)], [Vector2(98, 191), Vector2(-33, 69)], [Vector2(48, 182), Vector2(6, -34)]]],
	[5023, "psr1257.c", [[Vector2(-160, -168), Vector2(208, -11)]]],
]


static func run(t: RefCounted) -> void:
	_paths(t)
	_clicks(t)
	_bodies(t)
	_fold_map(t)
	_sight(t)
	_lakes(t)
	_far_side(t)
	_elbow_room(t)
	_company(t)
	_bridge(t)
	_rack_front(t)
	_arrive_together(t)
	_hop_again(t)
	_step_aside(t)
	_out_of_woods(t)
	_round_dancer(t)
	_trees_stay(t)


## 카메라를 가리는 나무가 땅속으로 들어갔다 나오는 것처럼 보였다. 비쳐 보이는 동안에도 크기와 자리는 그대로여야 한다.
static func _trees_stay(t: RefCounted) -> void:
	t.suite("surface — 시선을 가리는 나무와 집은 제자리에서 비쳐 보인다")
	for place: String in ["sol.earth", "sol.mars", "sol.uranus"]:
		var game: RefCounted = t.session(360, false)
		t.teleport(game, place)
		var land: Dictionary = game.state()["colonies"][place]
		var world := WorldScene.new()
		world.build(place, {"catalog": game.catalog, "ephemeris": game.ephemeris, "jd": game.current_jd()},
				{"seed": land["seed"], "version": land["generator_version"], "deposits": land["deposits"]})
		var homes: Array = world._huts.map(func(hut: Dictionary) -> Dictionary: return hut["item"])
		var trees: Array = world._props.filter(func(item: Dictionary) -> bool: return item["size"] > 2.0 and item not in homes)
		t.ok(homes.size() > 0 and trees.size() > 3, "%s에 견주어 볼 집 %d채와 나무 %d그루" % [place, homes.size(), trees.size()])
		for item: Dictionary in homes.slice(0, 2) + trees.slice(0, 4):
			var name_ := "%s의 %s %s" % [place, "집" if item in homes else "나무", item["flat"]]
			var up: Vector3 = (item["foot"] as Vector3).normalized()
			var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.UP).normalized()
			var heart: Vector3 = (item["foot"] + item["top"]) * 0.5
			var far := float(item["wide"]) + 9.0
			var eye := heart + side * far
			var moved := 0
			for step: int in range(40):
				world.part_view(eye, [heart - side * far], 1.0 / 60.0)
				moved += int(not _stands(item))
			t.eq(moved, 0, "%s: 비쳐 보이는 동안 줄거나 옮겨 가지 않는다" % name_)
			var ghost: Node3D = item.get("ghost")
			t.ok(ghost != null and is_equal_approx((ghost.get_child(0) as MeshInstance3D).transparency, SeeThrough.CLEAR), "%s: 시선을 가리면 비쳐 보인다" % name_)
			for step: int in range(40):
				world.part_view(eye, [eye + side * 5.0], 1.0 / 60.0)
				moved += int(not _stands(item))
			t.ok(moved == 0 and item.get("ghost") == null and _stands(item), "%s: 비켜나면 본디 모습으로 돌아온다" % name_)
			# 시선이 경계를 아주 조금 넘나들어도 깜빡거리지 않는다
			var turns := 0
			var was: bool = item["hides"]
			var along := up.cross(side)
			for step: int in range(60):
				var aside := along * (float(item["wide"]) + WorldScene.ASIDE + (0.25 if step % 2 == 0 else -0.25))
				world.part_view(eye + aside, [heart - side * far + aside], 0.11)
				turns += int(bool(item["hides"]) != was)
				was = item["hides"]
			t.ok(turns <= 1, "%s: 경계에서 %d번 바뀐다" % [name_, turns])
			world.part_view(up * PlanetMap.radius * 9.0, [], 1.0)
		# 휴대폰의 그리기 방식에서는 짝 재질로 갈아입어야 비친다. 짝이 없는 재질이 섞이면 그 조각만 눈앞을 가린다.
		for node: Node3D in world.homes.map(func(one: Dictionary) -> Node3D: return one["node"]) + ([world.symbol] if world.symbol != null else []):
			for skin: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
				var solid := skin.material_override
				SeeThrough._dress(skin, SeeThrough.CLEAR)
				t.ok(skin.material_override != solid, "%s의 %s/%s: 비치는 짝 재질이 있다" % [place, node.name, skin.name])
				SeeThrough._dress(skin, 0.0)
				t.ok(skin.material_override == solid, "%s의 %s/%s: 본디 재질로 돌아온다" % [place, node.name, skin.name])
		# 별길을 달리는 동안 치운 집은 달리기가 끝나면 돌아오고, 그 뒤에도 비쳐 보인다
		var home: Dictionary = homes[0]
		var road := RefCounted.new()
		var at: Vector3 = (home["foot"] as Vector3).normalized()
		world.show_lap(at.cross(Vector3.RIGHT if absf(at.x) < 0.8 else Vector3.UP).normalized(), road)
		t.ok(home["gone"], "%s: 길에 걸리는 집을 치운다" % place)
		world.hide_lap(road)
		t.ok(not home["gone"] and _stands(home), "%s: 달리기가 끝나면 집이 제자리에 있다" % place)
		world.free()


## 비치는 동안 따로 세운 모형이 본디 크기로 제자리에 있는가. 묶음에 그려진 크기는 창이 있어야 잴 수 있어 smoke 의 _trees_stay 가 본다.
static func _stands(item: Dictionary) -> bool:
	var ghost: Node3D = item.get("ghost")
	if ghost == null:
		return true
	for index: int in range(item["refs"].size()):
		if not (ghost.get_child(index) as Node3D).transform.is_equal_approx(item["refs"][index][2]):
			return false
	return ghost.transform == Transform3D.IDENTITY


## 뜀의 길이가 달라도 마지막 한 박자 안에 누른 한 번만 받는다. 대화와 춤으로 넘어가면 버린다.
static func _hop_again(t: RefCounted) -> void:
	t.suite("surface — 발이 닿을 때 다시 뛰기")
	for pull: float in [0.165, 1.0, 2.5]:
		var walker := Walker.new()
		walker.setup(null, "haru", {"gravity": pull})
		walker.hero.visible = false
		var seconds := 0.62 / sqrt(pull)
		var times := [0]
		walker.hero.landed.connect(func() -> void: times[0] += 1)
		for what: String in ["너무 일찍", "마지막", "대화", "춤", "건너뛰기"]:
			var early := 0.18 if what == "너무 일찍" else 0.09
			times[0] = 0
			walker.jump()
			walker.hero._process(seconds - early)
			walker.jump()
			walker.jump()
			walker.frozen = what == "대화"
			walker.dancing = what == "춤"
			walker._leap = {"seconds": 1.0} if what == "건너뛰기" else {}
			walker.hero._process(early + 0.002)
			t.eq(walker.hero.is_hopping(), what == "마지막", "발이 닿는 순간에 이어 뛴다(%s, 중력 %.3f)" % [what, pull])
			walker.frozen = false
			walker.dancing = false
			walker._leap = {}
			walker.hero._process(seconds + 0.01)
			t.eq(times[0], 2 if what == "마지막" else 1, "연달아 여러 번 누르거나 멈추어도 묵은 입력이 남지 않는다(%s)" % what)
		walker.free()


static func _fold_map(t: RefCounted) -> void:
	t.suite("surface — 지도를 보고 돌아오는 자리")
	var first := _walker([], Vector2(73, 47))
	first.put(Vector2(73, 47), Vector2(1, 0))
	first.drag(Vector2(-110, 47))
	first.zoom(1.2)
	first.walked = 94.25
	var mark: Dictionary = first.mark_map()
	var back := _walker([], Vector2.ZERO)
	back.walk_to(Vector3.UP, func() -> void: t.ok(false, "접기 전에 누른 일은 다시 하지 않는다"))
	t.ok(back.fold_map(mark) and back.distance_to(first.normal) < 0.01, "가던 길 한가운데로 돌아온다")
	t.ok(first.ahead.is_equal_approx(back.ahead) and first.heading.is_equal_approx(back.heading), "걷는 쪽과 바라보는 쪽을 따로 기억한다")
	t.eq([back.walked, back.reach, back.tilt], [94.25, first.reach, first.tilt], "걸은 길과 카메라가 그대로다")
	t.ok(back.goal == Vector3.INF and not back.goal_done.is_valid(), "옛 입력은 이어가지 않는다")
	first._leap = {"from": Vector3.UP}
	t.ok(back.fold_map(first.mark_map()) and back.normal == Vector3.UP, "뛰어넘던 중에는 딛고 온 언덕으로 돌아온다")
	back.set_walls([{"flat": first.flat(), "radius": 4.0}])
	t.ok(back.fold_map(mark) and back.distance_to(first.normal) >= 4.0, "함께 하는 친구가 지은 건물 속으로 들어가지 않는다")
	first.free()
	back.free()


## 지구 755524에서 옆을 보고 땅을 누르면 화면 밖 약 79 m 떨어진 이웃에게 걸어갔다.
static func _bodies(t: RefCounted) -> void:
	t.suite("surface — 화면 옆으로 지나가는 몸통이 땅을 가리지 않는다")
	var port := SubViewport.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(port)
	var camera := Camera3D.new()
	port.add_child(camera)
	for size: Vector2i in [Vector2i(1920, 1200), Vector2i(1920, 1080), Vector2i(1920, 864)]:
		port.size = size
		var middle := Vector2(size) * 0.5
		var pad := Vector3(-12, -8, -46)
		var hull := SurfaceView._ship_box(camera, pad)
		for height: float in [6.0, 8.5, 11.0, 14.0]:
			t.ok(hull.has_point(camera.unproject_position(pad + Vector3.UP * height)), "로켓 가운데는 이름표가 비켜 준다 %.1f m" % height)
		t.ok(not SurfaceView._ship_box(camera, Vector3(-56, -55, -5.83)).has_area(), "카메라 옆을 지나는 로켓이 이름표를 밀어내지 않는다")
		var foot := Vector3(-56, -55, -5.83)
		for z: float in [-0.59, 0.21]:
			var head := Vector3(-57, -51, z)
			t.ok(not SurfaceView._person_hit(camera, Vector2(1240, 610), foot, head), "옆으로 사라진 이웃이 풀밭을 가리지 않는다(%s, %.2f)" % [size, z])
		t.ok(not SurfaceView._object_hit(camera, middle, foot, Vector3(-57, -51, -0.59), 4.2), "화면 밖의 물건이 바닥을 가리지 않는다")
		var low := Vector3(0, -3, -30)
		var top := Vector3(0, 3, -30)
		for point: Vector3 in [low, top, Vector3(3, 0, -30)]:
			t.ok(SurfaceView._person_hit(camera, camera.unproject_position(point), low, top), "발과 머리와 몸 옆으로 눌러도 다가간다")
		t.ok(not SurfaceView._person_hit(camera, camera.unproject_position(Vector3(5, 0, -30)), low, top), "이웃 옆 풀밭을 비워 둔다")
		t.ok(SurfaceView._object_hit(camera, middle, low, top, 2.0), "별길 문을 누르면 들어간다")
		t.ok(not SurfaceView._object_hit(camera, camera.unproject_position(Vector3(3, 0, -30)), low, top, 2.0), "문 옆 풀밭을 누르면 들어가지 않는다")
	port.free()


## 지구 301268과 271494에서는 나무가 분류대 앞을 막아 집배원이 다가가지 못했다(2026-12-30, 태블릿).
static func _rack_front(t: RefCounted) -> void:
	t.suite("surface — 분류대 앞은 비어 있다")
	for world_seed: int in [301268, 271494, 50908, 360]:
		var game: RefCounted = t.session(world_seed, false)
		var place := "sol.earth"
		t.teleport(game, place)
		var land: Dictionary = game.state()["colonies"][place]
		var world := WorldScene.new()
		world.build(place, {"catalog": game.catalog, "ephemeris": game.ephemeris, "jd": game.current_jd()},
				{"seed": land["seed"], "version": land["generator_version"], "deposits": land["deposits"]})
		var front := PlanetMap.from_sphere(world.rack_at * Vector3(0.0, 0.0, WorldScene.RACK_FRONT))
		var least := INF
		for spot: Dictionary in world.walls():
			if not (spot.get("item", {}) as Dictionary).is_empty():          # 분류대 자신은 뺀다
				least = minf(least, minf(WorldScene.gap(world.rack, spot["flat"]), WorldScene.gap(front, spot["flat"])) - float(spot["radius"]))
		t.ok(least > 3.4, "%d번 지구의 분류대와 그 앞에 나무나 바위가 없다(%.1f m)" % [world_seed, least])
		t.ok(world.rack.length() > front.length(), "앞은 로켓에서 걸어오는 쪽이다")
		var spots: Array = world.walls()
		spots.append({"flat": Vector2.ZERO, "radius": SurfaceView.SHIP_RADIUS})
		var walker := _walker(spots, world.rack.normalized().rotated(0.6) * WorldScene.STEP_OUT)
		walker._world = world
		var goal: Vector3 = world.rack_at.origin.normalized()
		walker.goal = goal
		for turn: int in range(500):
			if walker.distance_to(goal) < 5.0:
				break
			_step(walker, goal)
		t.ok(walker.distance_to(goal) < 5.0, "%d번 지구에서 분류대 앞까지 걸어간다(남은 길 %.1f m)" % [world_seed, walker.distance_to(goal)])
		walker.free()
		world.free()


## 400359번 지구에서 선장과 둘째 손님이 1.5m 거리로 내렸다. 네 자리가 같은 마을을 보고 내려야 한다.
static func _arrive_together(t: RefCounted) -> void:
	t.suite("surface — 로켓에서 네 사람이 내려서는 자리")
	for world_seed: int in [400359, 843626, 214346, 102583, 360]:
		var game: RefCounted = t.session(world_seed, false)
		var place := "sol.earth"
		t.teleport(game, place)
		t.patch(game, func(state: Dictionary) -> void: state["first_letter"] = false)
		var land: Dictionary = game.state()["colonies"][place]
		var world := WorldScene.new()
		world.build(place, {"catalog": game.catalog, "ephemeris": game.ephemeris, "jd": game.current_jd()},
				{"seed": land["seed"], "version": land["generator_version"], "deposits": land["deposits"]})
		var view := SurfaceView.new()
		view._session = game
		view._place = place
		view.world = world
		view.folk = Neighbours.new()
		view.folk.setup(world, place, game.worlds.neighbours(place, "haru"))
		var spots: Array = world.walls()
		spots.append({"flat": Vector2.ZERO, "radius": SurfaceView.SHIP_RADIUS})
		view.walker = _walker(spots, Vector2.ZERO)
		view.walker._world = world
		view.folk.mind(view.walker.walls)
		var feet: Array[Vector3] = []
		for beside: Vector2 in SurfaceView.STAND:
			view._face_someone(beside)
			var foot: Vector3 = view.walker.normal
			var radius: float = view.walker.flat().length()
			t.ok(radius + Footprint.FEET <= WorldScene.LANDING_CLEAR and radius - Footprint.FEET >= SurfaceView.SHIP_RADIUS,
					"%d번 지구의 %d번은 로켓과 바위 사이 빈 자리에 내린다(%.2fm)" % [world_seed, feet.size(), radius])
			for other: int in range(feet.size()):
				var gap := PlanetMap.radius * foot.angle_to(feet[other])
				t.ok(gap > 3.4, "%d번 지구의 %d번과 %d번 사이 %.2fm" % [world_seed, other, feet.size(), gap])
				# 땅에서 멀어도 앞뒤로 한 줄이면 뒤에 선 친구의 투구가 내 가방을 가린다.
				var across: Vector3 = view.walker.heading.cross(foot).normalized()
				var side_gap := absf((feet[other] - foot).dot(across)) * PlanetMap.radius
				t.ok(side_gap >= 2.9, "%d번 지구의 %d번과 %d번은 첫 시야에서도 옆으로 떨어진다(%.2fm)" % [world_seed, other, feet.size(), side_gap])
			feet.append(foot)
		view.walker.free()
		view.folk.free()
		world.free()
		view.free()


## 지구 102583에서는 국장님이 우체국 바로 앞의 다리를 막았다. 실제 마을을 짓고 같은 길을 걷는다.
static func _bridge(t: RefCounted) -> void:
	t.suite("surface — 다리를 건넌 뒤 국장님에게 간다")
	var game: RefCounted = t.session(102583, false)
	var place := "sol.earth"
	t.teleport(game, place)
	var land: Dictionary = game.state()["colonies"][place]
	var world := WorldScene.new()
	world.build(place, {"catalog": game.catalog, "ephemeris": game.ephemeris, "jd": game.current_jd()},
			{"seed": land["seed"], "version": land["generator_version"], "deposits": land["deposits"]})
	var folk := Neighbours.new()
	folk.setup(world, place, game.worlds.neighbours(place, "haru"))
	var spots: Array = world.walls()
	spots.append({"flat": Vector2.ZERO, "radius": 4.2})
	t.ok(not world.scenery.bridges.is_empty(), "우체국 앞에 다리가 있다")
	for bridge: Dictionary in world.scenery.bridges:
		var step: Vector2 = bridge["way"].normalized() * (float(bridge["long"]) * 0.5 + 6.0)
		var walker := _walker(spots, bridge["flat"] - step)
		folk.mind(walker.walls)
		walker.company = folk.ways()
		walker.elbows = folk.rooms()
		var over: Vector2 = bridge["flat"] + step
		var goal := PlanetMap.normal_at(over.x, over.y)
		walker.goal = goal
		var gap: float = world.scenery.off_bridge(folk.people[0]["flat"])
		t.ok(gap >= walker.elbows[0], "국장님이 다리 끝에서 한 사람이 지날 자리를 비웠다(%.2f m)" % gap)
		var on_deck := false
		for turn: int in range(240):
			if walker.distance_to(goal) < 5.8:
				break
			_step(walker, goal)
			on_deck = on_deck or world.scenery.on_bridge(walker.flat()) > -500.0
		t.ok(on_deck and walker.distance_to(goal) < 5.8 and world.scenery.on_bridge(walker.flat()) < -500.0, "다리를 밟고 다 건넌다(남은 길 %.2f m)" % walker.distance_to(goal))
		# 다리에서 비켜선 뒤에도 집 앞을 서성이다가 통로를 다시 막지 않아야 한다.
		var nearest := gap
		for turn: int in range(60):
			var goal_: Vector2 = folk._next_goal(folk.people[0])
			nearest = minf(nearest, world.scenery.off_bridge(goal_))
		t.ok(nearest >= walker.elbows[0], "서성일 자리도 다리 입구를 막지 않는다(%.2f m)" % nearest)
		_talk_by_stream(t, walker, world, folk)
		walker.free()
	var mark := folk.mark_map()
	var chief := folk.way_of(0)
	var old := folk.people[0]["node"] as Node3D
	var next := folk._next_goal(folk.people[0])
	var back := Neighbours.new()
	back.setup(world, place, game.worlds.neighbours(place, "haru"))
	var steps := _walker(spots, Vector2.ZERO)
	back.mind(steps.walls)
	steps.free()
	back.people[0]["flat"] = Vector2.ZERO
	back.fold_map(mark)
	t.ok(back.people[0]["node"] != old and back.way_of(0).is_equal_approx(chief), "이웃을 새로 그려도 원래 서 있던 자리다")
	t.ok(back._next_goal(back.people[0]).is_equal_approx(next), "지도를 펴지 않았을 때와 같은 방향으로 산책한다")
	back.free()
	folk.free()
	world.free()


## 국장님이 물가로 산책해 있을 때 다리 끝에서 말을 걸면, 마른 자리를 우체국 뒤편으로 골라 건물을 한 바퀴 돌았다(4.7초, 2026-12-31).
## 이웃 둘레를 따라 몇 걸음만 비켜선다.
static func _step_aside(t: RefCounted) -> void:
	t.suite("surface — 물가의 이웃에게 말을 걸면 집을 돌지 않고 비켜선다")
	for case: Array in [[5, Vector2(-36.83, -50.31), Vector2(-31.1, -51.1)], [5, Vector2(-35.89, -48.62), Vector2(-28.0, -49.4)],
			[50908, Vector2(-40.06, -49.36), Vector2(-46.8, -41.5)], [585877, Vector2(-33.77, -46.15), Vector2(-28.8, -43.52)]]:
		var game: RefCounted = t.session(case[0], false)
		t.teleport(game, "sol.earth")
		var land: Dictionary = game.state()["colonies"]["sol.earth"]
		var world := WorldScene.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(world)
		world.build("sol.earth", {"catalog": game.catalog, "ephemeris": game.ephemeris, "jd": game.current_jd()}, {"seed": land["seed"], "version": land["generator_version"], "deposits": land["deposits"]})
		var walker := _walker(world.walls(), case[2])
		walker._world = world
		var who := PlanetMap.normal_at(case[1].x, case[1].y)
		walker.company = [who]
		t.ok(not walker.dry_here(), "씨앗 %d: 물이나 다리 위에 서 있다" % case[0])
		walker.walk_to(walker.talk_spot(who))
		var goal: Vector3 = walker.goal
		var steps := 0
		while walker.distance_to(goal) > Walker.ARRIVE and steps < 200:
			_step(walker, walker._next_stop(1.0 / 60.0))
			steps += 1
		t.ok(steps * STEP < 45.0 and walker.distance_to(who) < 13.0, "씨앗 %d: %.0f m만 걷고 이야기한다(이웃까지 %.1f m)" % [case[0], steps * STEP, walker.distance_to(who)])
		walker.free()
		world.free()


## 이웃 뒤편 숲에서 먼 이웃을 누르면 나무 사이에서 두 걸음을 끝없이 오가거나 꼼짝하지 않았다(2026-12-31, 케플러-186 f 와 물가의 좁은 띠).
static func _out_of_woods(t: RefCounted) -> void:
	t.suite("surface — 나무가 빽빽한 곳과 좁은 물가에서도 길을 찾아 나온다")
	for action: String in ["u360_left", "u360_right", "u360_back", "u360_forward", "u360_turn_left", "u360_turn_right", "u360_jump"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var kepler := "exo:Kepler-186 f"
	var shy := Vector2(-68.0, -94.0)       # 곁에 서 있는 둘째 이웃
	for case: Array in WOODS:
		var game: RefCounted = t.session(case[0], false)
		t.teleport(game, case[1])
		var land: Dictionary = game.state()["colonies"][case[1]]
		var world := WorldScene.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(world)
		world.build(case[1], {"catalog": game.catalog, "ephemeris": game.ephemeris, "jd": game.current_jd()}, {"seed": land["seed"], "version": land["generator_version"], "deposits": land["deposits"]})
		for trip: Array in case[2]:
			var walker: Node3D = Walker.new()
			(Engine.get_main_loop() as SceneTree).root.add_child(walker)
			walker.setup(world, "haru", {"helmet": true, "gravity": 1.0})
			walker.set_walls(world.walls() + [{"flat": Vector2.ZERO, "radius": 4.2}])
			if case[1] == kepler:
				walker.company = [PlanetMap.normal_at(shy.x, shy.y)]
			walker.put(trip[0], Vector2(0, 1))
			walker.normal = walker._push_out(walker.normal)
			var goal := PlanetMap.normal_at(trip[1].x, trip[1].y)
			walker.walk_to(goal)
			var straight: float = walker.distance_to(goal)
			var time := 0.0
			while time < 25.0 and walker.goal != Vector3.INF and walker.distance_to(goal) > 9.0:
				walker.update(1.0 / 30.0)
				time += 1.0 / 30.0
			t.ok(walker.distance_to(goal) <= 9.0, "%s %s → %s: %.0f m 떨어진 곳에 %.1f초 만에 닿는다(남은 %.0f m)" % [case[1], trip[0], trip[1], straight, time, walker.distance_to(goal)])
			walker.free()
		world.free()


## 춤추자고 부르면 이웃이 주인공의 몸속을 지나 반대편 자리로 왔다. 등 뒤로 돌아온다.
static func _round_dancer(t: RefCounted) -> void:
	t.suite("surface — 춤추러 오는 이웃이 주인공을 꿰뚫지 않는다")
	var dancer := PlanetMap.normal_at(66.0, -5.0)
	var front: Vector3 = Walker.tangent(Vector3.RIGHT, dancer)
	var right := front.cross(dancer)
	var worst := INF
	var behind := true
	for turn: int in range(24):
		for far: float in [5.9, 12.0, 28.0]:
			var out: Vector3 = front * cos(TAU * turn / 24.0) + right * sin(TAU * turn / 24.0)
			var from := (dancer + out * far / PlanetMap.radius).normalized()
			for place: Vector2 in [Vector2(8.0, 0.0), Vector2(-8.0, 0.0), Vector2(4.8, -6.5)]:
				var spot := (dancer + (right * place.x + front * place.y) / PlanetMap.radius).normalized()
				var here := from
				var route: Array = DanceFloor.round_dancer(from, [spot], dancer, front, func(_way: Vector3) -> bool: return true)
				# 앞에 있던 이웃만 앞을 지난다
				if out.dot(front) < 0.05:
					behind = behind and route.all(func(way: Vector3) -> bool: return (way - dancer).normalized().dot(front) < 0.72)
				for next: Vector3 in route:
					for part: int in range(0, 21):
						worst = minf(worst, here.slerp(next, part / 20.0).angle_to(dancer) * PlanetMap.radius)
					here = next
	t.ok(worst > 5.0, "가장 가까이 지날 때에도 %.1f m 떨어진다" % worst)
	t.ok(behind, "카메라와 주인공 사이로 지나가지 않는다")


## 막대로 냇물에 들어가 바로 옆에서 말을 걸면, 이웃 곁의 마른 자리로 비켜선다(2026-12-30, 진짜 태블릿에서 허리까지 잠긴 첫 대화를 보았다).
static func _talk_from_stream(t: RefCounted, walker: Node3D, world: Node3D, chief: Vector3) -> void:
	var stood: Vector3 = walker.normal
	var wet := 0
	for turn: int in range(24):
		for far: float in [4.0, 7.0, 10.0]:
			var side: Vector3 = Walker.tangent(Vector3.RIGHT, chief).rotated(chief, TAU * turn / 24.0)
			var from := (chief + side * far / PlanetMap.radius).normalized()
			if world.is_deep(PlanetMap.from_sphere(from)):
				continue
			walker.normal = from
			if walker.dry_here():
				t.ok(far > Walker.TALK_STOP or walker.talk_spot(chief) == from, "마른 자리에 있으면 옮기지 않는다")
				continue
			wet += 1
			walker.normal = walker.talk_spot(chief)
			t.ok(walker.dry_here() and walker.distance_to(chief) > 6.3 and walker.distance_to(chief) < 12.1, "물이나 다리 위에서 말을 걸면 마른 자리로 비켜선다(%.0f m, %d번째 쪽)" % [far, turn])
	t.ok(wet > 0, "국장님 곁에 냇물이 흐르는 세계에서 재 보았다(젖은 자리 %d곳)" % wet)
	walker.normal = stood


## 다리를 건널 수 있어도 국장님 쪽으로 8 m를 남긴 곳은 물속이었다. 착륙장 양쪽에서 이름표를 눌러 본다.
static func _talk_by_stream(t: RefCounted, walker: Node3D, world: Node3D, folk: Node3D) -> void:
	walker._world = world
	var toward: Vector2 = folk.people[0]["flat"].normalized()
	var chief: Vector3 = folk.way_of(0)
	for side: float in [1.0, -1.0]:
		walker.put(toward * 2.0 + toward.orthogonal() * side * WorldScene.STEP_OUT, toward)
		var goal: Vector3 = walker.talk_spot(chief)
		var flat := PlanetMap.from_sphere(goal)
		t.ok(not world.is_wet(flat) and world.scenery.off_bridge(flat) > 1.4, "국장님과 이야기할 자리는 다리와 물 밖에 있다(%s)" % flat)
		t.ok(absf(goal.angle_to(chief) * PlanetMap.radius - 8.0) < 0.1, "이웃에게 같은 거리까지 다가간다")
		walker.walk_to(goal)
		for step: int in range(240):
			if walker.distance_to(goal) < 1.4:
				break
			_step(walker, walker._next_stop(1.0 / 60.0))
		t.ok(walker.distance_to(goal) < 1.4 and not world.is_wet(walker.flat()) and world.scenery.off_bridge(walker.flat()) > 0.0, "다가간 뒤 발이 젖거나 난간에 가리지 않는다(%s)" % walker.flat())
		walker.begin_talk(chief)
		for back: int in range(24):
			if walker.distance_to(chief) >= Walker.TALK_GAP or not walker._step_back(minf(0.3, Walker.TALK_GAP - walker.distance_to(chief))):
				break
		t.ok(not world.scenery.by_stream(walker.normal, Footprint.FEET) and world.scenery.off_bridge(walker.flat()) > Footprint.FEET, "말을 걸고 뒤로 물러서도 두 발이 강 밖에 있다(%s)" % walker.flat())
		walker.end_talk()
		_talk_from_stream(t, walker, world, chief)
		var gap := INF
		for from: Vector3 in [walker.normal, chief]:
			for step: int in range(1, 11):
				var view := from.slerp(walker.talk_lens(), 0.05 * step)
				gap = minf(gap, world.scenery.off_bridge(PlanetMap.from_sphere(view)))
		t.ok(gap >= Footprint.FEET, "이야기하는 둘을 카메라 앞 난간이 가리지 않는다(%.2f m)" % gap)
		walker.facing_point = Vector3.INF
		walker.normal = chief.slerp(goal, 0.9).normalized()
		t.ok(walker.talk_spot(chief).is_equal_approx(walker.normal), "가까이 서 있으면 그 자리에서 이야기한다")


## 길동무가 집 뒤에 걸려 40 m 뒤처질 때까지 서 있었다. 곧장 가다 막히면 돌아가고, 갇힌 자리에서는 조금 뒤에 질러 온다.
static func _company(t: RefCounted) -> void:
	t.suite("surface — 길동무가 집을 돌아서 온다")
	var home := {"flat": Vector2(0, -20), "radius": 9.0}
	_follow(t, "집 바로 뒤", [home], Vector2(0, -32), 2.6, true)
	_follow(t, "집 모서리", [home], Vector2(5, -34), 2.4, true)
	_follow(t, "붙어 있는 집 두 채", [home, {"flat": Vector2(13, -22), "radius": 8.0}], Vector2(6, -34), 3.4, true)
	_follow(t, "세 채에 둘러싸인 안쪽", [home, {"flat": Vector2(15, -30), "radius": 9.0}, {"flat": Vector2(-15, -30), "radius": 9.0}, {"flat": Vector2(0, -42), "radius": 9.0}],
			Vector2(0, -31), 5.0, false)


static func _follow(t: RefCounted, words: String, spots: Array, from: Vector2, most: float, outside: bool) -> void:
	var walker := _walker(spots, Vector2.ZERO)
	var guide: Node3D = Walker.new()
	var step: RefCounted = Company.new().setup(guide)
	var way: Vector3 = walker.beside_walls(PlanetMap.normal_at(from.x, from.y))
	var inside := false
	var seconds := 0.0
	while walker.distance_to(way) > Company.NEAR and seconds < 12.0:
		way = step.step(way, walker.normal, walker.walls, 1.0 / 60.0)
		seconds += 1.0 / 60.0
		for wall: Dictionary in walker.walls:
			inside = inside or way.angle_to(wall["normal"]) < float(wall["angle"]) - 0.0005
	t.ok(seconds <= most, "%s: %.1f초 안에 곁으로 온다(%.1f초)" % [words, most, seconds])
	if outside:
		t.ok(not inside, "%s: 집을 뚫지 않는다" % words)
	guide.free()
	walker.free()


## 행성 뒤쪽의 섬은 둥글게 솟는다. 평면으로 편 좌표로 재면 뒤쪽에서 가늘게 눌려, 섬이 칼날처럼 서서 타이탄의 뗏목을 뚫고 올라왔다.
static func _far_side(t: RefCounted) -> void:
	t.suite("surface — 행성 뒤쪽의 섬과 언덕")
	for id: String in WorldLooks.LOOKS:
		var look: Dictionary = WorldLooks.LOOKS[id]
		var world: Node3D = WorldScene.new()
		world.look = look
		var steep := 0.0
		for ring: int in range(9):
			var down := deg_to_rad(95.0 + ring * 9.0)
			for turn: int in range(48):
				var way := Vector3(sin(down) * cos(turn * TAU / 48.0), cos(down), sin(down) * sin(turn * TAU / 48.0))
				var flat := PlanetMap.from_sphere(way * PlanetMap.radius)
				var here: float = world._ground_height(flat.x, flat.y)
				var aside := way.cross(Vector3.UP).normalized()
				for side: Vector3 in [aside, aside.cross(way)]:
					var near := PlanetMap.from_sphere((way * PlanetMap.radius + side * 1.5).normalized() * PlanetMap.radius)
					steep = maxf(steep, absf(world._ground_height(near.x, near.y) - here) / 1.5)
		world.free()
		t.ok(steep < 1.4, "%s 뒤쪽의 비탈은 완만하다(가장 가파른 곳 %.1f)" % [id, steep])


## 모형의 진짜 꼭짓점으로 셈한 막는 자리가 모형을 덮는다. 눈대중 반지름을 쓰면 집배원이 집의 모서리로 들어갔다.
static func _elbow_room(t: RefCounted) -> void:
	t.suite("surface — 막는 자리가 모형을 다 덮는다")
	for name: String in ["igloo", "mailhouse", "thatchhouse", "postoffice", "planetwheel", "tree", "lamp"]:
		var spots: Array = Footprint.circles(name, 3.0)
		var out := 0
		var all := 0
		for spot: Vector3 in Footprint.points(name):
			var high := spot.y * 3.0
			if high < Footprint.STEP_OVER or high > 1.0:
				continue
			all += 1
			var at := Vector2(spot.x, spot.z) * 3.0
			if not spots.any(func(one: Array) -> bool: return at.distance_to(one[0]) < float(one[1]) + Footprint.FEET):
				out += 1
		t.ok(not spots.is_empty() and out <= all * 0.03, "%s: 발치의 꼭짓점 %d개 가운데 막는 자리 밖은 %d개" % [name, all, out])


## 화면을 눌렀을 때 산과 언덕까지 셈한 땅을 맞히는가. 매끈한 공으로 셈하면 산비탈을 눌러도 산 너머로 걸어갔다.
static func _clicks(t: RefCounted) -> void:
	t.suite("surface — 눌러서 땅 맞히기")
	var hill := func(flat: Vector2) -> float: return 3.0 + 30.0 * maxf(0.0, 1.0 - flat.distance_to(Vector2(0, -60)) / 28.0)
	var eye := PlanetMap.to_sphere(0, 0, 40.0)      # 이 높이에서는 99 m 앞까지가 지평선 안이다
	var off := 0.0
	var seen := 0
	for spot: Vector2 in [Vector2(0, 0), Vector2(8, -20), Vector2(0, -42), Vector2(-9, -50), Vector2(0, -57), Vector2(40, -30), Vector2(-60, -10)]:
		var mark := PlanetMap.to_sphere(spot.x, spot.y, hill.call(spot))
		var hit := PlanetMap.land_hit(eye, (mark - eye).normalized(), hill)
		if hit == Vector3.INF:
			continue
		seen += 1
		off = maxf(off, hit.distance_to(mark))
	t.eq(seen, 7, "보이는 땅은 모두 맞힌다")
	t.ok(off < 0.8, "누른 자리와 0.8 m 안에서 맞는다(가장 큰 차이 %.2f m)" % off)
	# 산 너머의 땅을 가리키면 그 앞의 산이 맞아야 한다.
	var behind := PlanetMap.to_sphere(0, -92, 3.0)
	var front := PlanetMap.from_sphere(PlanetMap.land_hit(eye, (behind - eye).normalized(), hill))
	t.ok(front.y > -60.0 and front.y < -30.0, "산에 가린 곳을 누르면 앞쪽 비탈이 맞는다(%.0f m)" % front.y)
	t.ok(PlanetMap.land_hit(eye, eye.normalized(), hill) == Vector3.INF, "하늘을 누르면 아무 데도 아니다")
	t.ok(PlanetMap.land_hit(eye * 6.0, Vector3.RIGHT, hill) == Vector3.INF, "행성을 비껴가면 아무 데도 아니다")


## 이름표는 발밑이 아니라 머리가 보이는지로 정한다. 발밑으로 셈하면 지평선 가까이 선 국장님의 이름표가 뜨지 않았다.
static func _sight(t: RefCounted) -> void:
	t.suite("surface — 지평선 너머로 머리가 보이는 이웃")
	var eye := PlanetMap.to_sphere(0, 0, 40.0)
	t.ok(PlanetMap.in_sight(eye, PlanetMap.to_sphere(0, -80, 0.0)), "지평선 안의 땅은 보인다")
	t.ok(not PlanetMap.in_sight(eye, PlanetMap.to_sphere(0, -120, 0.0)), "지평선 너머의 발밑은 가려진다")
	t.ok(PlanetMap.in_sight(eye, PlanetMap.to_sphere(0, -120, 8.0)), "그 자리에 선 이웃의 머리는 보인다")
	t.ok(not PlanetMap.in_sight(eye, PlanetMap.to_sphere(0, -200, 8.0)), "더 멀면 머리도 가려진다")
	t.ok(not PlanetMap.in_sight(eye, PlanetMap.to_sphere(0, -480, 20.0)), "행성 반대편은 보이지 않는다")


## 호수 셋이 있는 땅. 가로로 긴 것, 안으로 움푹한 것, 섬을 두른 것.
class Lakes extends RefCounted:
	func is_deep(flat: Vector2) -> bool:
		if absf(flat.y + 60.0) < 9.4 and absf(flat.x) < 40.0:
			return true
		if flat.distance_to(Vector2(120, 0)) < 34.0 and flat.distance_to(Vector2(104, 0)) > 22.0:
			return true
		var isle := flat.distance_to(Vector2(-130, 0))
		return isle > 14.0 and isle < 30.0

	func stream_at(_flat: Vector2) -> String:
		return ""


## 물이 길을 막으면 물가를 돌아가는 길을 찾는가. 예전에는 물 앞에서 그대로 멈춰 섰다.
static func _lakes(t: RefCounted) -> void:
	t.suite("surface — 호수를 돌아가는 길")
	var world := Lakes.new()
	var finder: RefCounted = Route.new().setup(world)
	var rock := [{"normal": PlanetMap.normal_at(44, -60), "angle": 5.0 / PlanetMap.radius}]
	for one: Array in [["긴 호수 건너편", Vector2(0, -30), Vector2(0, -95), [], 2.1], ["호수 끝에 바위가 있을 때", Vector2(10, -30), Vector2(10, -95), rock, 2.2],
			["움푹한 물가 안쪽에서", Vector2(108, 0), Vector2(175, 0), [], 2.6]]:
		var from := PlanetMap.normal_at(one[1].x, one[1].y)
		var to := PlanetMap.normal_at(one[2].x, one[2].y)
		var line: Array = finder.find(from, to, one[3])
		var length := 0.0
		var dry := not line.is_empty()
		var before := from
		for stop: Vector3 in line:
			length += PlanetMap.radius * before.angle_to(stop)
			dry = dry and not world.is_deep(PlanetMap.from_sphere(stop))
			for wall: Dictionary in one[3]:
				dry = dry and stop.angle_to(wall["normal"]) >= float(wall["angle"])
			before = stop
		var straight := PlanetMap.radius * from.angle_to(to)
		t.ok(dry and before == to, "%s: 마른 땅으로 끝까지 이어진다" % one[0])
		t.ok(length < straight * float(one[4]), "%s: 곧은 길의 %.1f배 안쪽(%.2f배)" % [one[0], one[4], length / straight])
		t.ok(not finder.is_open(from, to), "%s: 곧은 길은 물에 막혀 있다" % one[0])
	var isle: Array = finder.find(PlanetMap.normal_at(-80, 0), PlanetMap.normal_at(-130, 0), [])
	t.ok(isle.is_empty(), "물로 둘러싸인 섬에는 걸어갈 길이 없다")


static func _paths(t: RefCounted) -> void:
	t.suite("surface — 눌러서 걸을 때 길 찾기")
	var home := {"flat": Vector2(0, -60), "radius": 11.0}
	_walk(t, "막는 것이 없으면 곧장", [], Vector2(0, 0), Vector2(0, -120), 1.01)
	_walk(t, "집 한 채가 한가운데를 막을 때", [home], Vector2(0, 0), Vector2(0, -120), 1.15)
	_walk(t, "집 한쪽 모서리만 걸릴 때", [home], Vector2(6, 0), Vector2(6, -120), 1.10)
	_walk(t, "집에 딱 붙어 서 있을 때", [home], Vector2(0, -47.6), Vector2(0, -120), 1.5)
	_walk(t, "집이 나란히 세 채일 때", [home, {"flat": Vector2(30, -62), "radius": 10.0}, {"flat": Vector2(-30, -62), "radius": 10.0}],
			Vector2(0, 0), Vector2(4, -130), 1.35)
	_walk(t, "앞뒤로 집이 이어질 때", [home, {"flat": Vector2(12, -95), "radius": 10.0}, {"flat": Vector2(-14, -128), "radius": 9.0}],
			Vector2(0, 0), Vector2(0, -170), 1.35)
	_walk(t, "행성 반대편까지", [home, {"flat": Vector2(20, -200), "radius": 14.0}], Vector2(10, 5), Vector2(-20, -330), 1.3)
	_walk(t, "집 곁에 이웃이 서 있을 때", [home], Vector2(10, 0), Vector2(10, -120), 1.35, [Vector2(16, -58)])
	_walk(t, "집과 이웃 사이에 끼어 있을 때", [home], Vector2(10.6, -52), Vector2(12, -120), 1.8, [Vector2(16.5, -58)])
	_walk(t, "이웃 셋이 나란히 서 있을 때", [], Vector2(0, 0), Vector2(0, -90), 1.4, [Vector2(-8, -40), Vector2(0, -41), Vector2(8, -40)])
	# 예전에는 이 두 자리에서 멈춰 서거나 앞뒤로 떨며 빠져나오지 못했다(달에서 춤춘 이웃이 집 곁에 남았을 때).
	var door := {"flat": Vector2(0, -60), "radius": 9.0}
	_walk(t, "집과 이웃 사이가 막다른 틈일 때", [door, {"flat": Vector2(17, -76), "radius": 8.0}], Vector2(11.5, -64), Vector2(53, -133), 1.8, [Vector2(14, -60)])
	_walk(t, "이웃과 둘째 집 사이가 막혔을 때", [door, {"flat": Vector2(20, -46), "radius": 8.0}], Vector2(13.5, -58), Vector2(-90, -69), 1.8, [Vector2(18, -60)])
	_walk(t, "집과 이웃 셋 사이의 좁은 자리에서", [{"flat": Vector2(5.9, -76), "radius": 6.0}, {"flat": Vector2(-8.7, -83), "radius": 5.2}], Vector2(4.9, -67.2), Vector2(25, -1), 1.8,
			[Vector2(1, -63), Vector2(3, -53), Vector2(9, -64)])
	_walk(t, "집과 이웃 셋에게 사방이 막혔을 때 비집고 나온다", [door], Vector2(12, -60), Vector2(90, -60), 1.8, [Vector2(13.4, -65.3), Vector2(17.5, -60), Vector2(13.4, -54.7)])
	# 집 안을 누르면 담장 앞에서 멈춘다.
	var walker := _walker([home], Vector2(0, 0))
	var goal := PlanetMap.normal_at(0, -60)
	for _index: int in range(400):
		_step(walker, goal)
	t.near(walker.distance_to(goal), 12.2, 0.6, "집을 누르면 집 앞에서 멈춘다")
	# 이웃이 서 있는 자리를 누르면 그 곁에서 멈추고, 끼인 줄 알고 돌아 나가지 않는다.
	walker.normal = PlanetMap.normal_at(20, 0)
	walker.company = [PlanetMap.normal_at(20, -60)]
	goal = walker.company[0]
	walker.goal = goal
	var last := INF
	var farther := false
	for _index: int in range(400):
		_step(walker, goal)
		farther = farther or walker.distance_to(goal) > last + 0.5
		last = walker.distance_to(goal)
	t.ok(last < Walker.ELBOW + 0.6 and not farther, "이웃을 누르면 그 곁에서 멈춘다")
	walker.free()


static func _walk(t: RefCounted, words: String, spots: Array, from: Vector2, to: Vector2, most: float, folk: Array = []) -> void:
	var walker := _walker(spots, from)
	walker.company = folk.map(func(at: Vector2) -> Vector3: return PlanetMap.normal_at(at.x, at.y))
	var goal := PlanetMap.normal_at(to.x, to.y)
	walker.goal = goal
	var straight: float = walker.distance_to(goal)
	var walked := 0.0
	var inside := false
	while walker.distance_to(goal) > 1.0 and walked < straight * 3.0:
		_step(walker, goal)
		walked += STEP
		for wall: Dictionary in walker.walls:
			inside = inside or walker.normal.angle_to(wall["normal"]) < float(wall["angle"]) - 0.0005
	t.ok(walker.distance_to(goal) <= 1.0 and not inside, "%s: 끝까지 간다" % words)
	t.ok(walked <= straight * most + 2.0, "%s: 곧은 길의 %.2f배 안쪽 (%.2f배)" % [words, most, walked / straight])
	walker.free()


static func _walker(spots: Array, from: Vector2) -> Node3D:
	var walker: Node3D = Walker.new()
	walker.set_walls(spots)
	walker.normal = PlanetMap.normal_at(from.x, from.y)
	return walker


static func _step(walker: Node3D, goal: Vector3) -> void:
	var way: Vector3 = walker._way_around(goal)
	walker.normal = walker._push_out((walker.normal + way * STEP / PlanetMap.radius).normalized())
	if walker._is_jammed(STEP):
		walker._turn_back()
