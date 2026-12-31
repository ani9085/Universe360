extends RefCounted
## 가만히 보기: 어느 세계에서도 카메라가 땅에 묻히거나 갑자기 튀지 않는다.

const Watching := preload("res://scenes/surface/watching.gd")
const WorldScene := preload("res://scenes/surface/world_scene.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")

const STEP := 0.25                ## 이만큼씩 시각을 옮겨 가며 잰다(초)


static func run(t: RefCounted) -> void:
	_everywhere(t)
	_first_scene(t)


static func _stage(t: RefCounted, place: String, world_seed: int) -> Array:
	var root: Node = (Engine.get_main_loop() as SceneTree).root
	var game: RefCounted = t.session(world_seed, false)
	t.teleport(game, place)
	var land: Dictionary = game.state()["colonies"].get(place, {})
	var world := WorldScene.new()
	root.add_child(world)
	world.build(place, {"catalog": game.catalog, "ephemeris": game.ephemeris, "jd": game.current_jd()},
			{"seed": land["seed"], "version": land["generator_version"], "deposits": land["deposits"]} if not land.is_empty() else {"seed": world_seed, "version": 1, "deposits": []})
	var hero := Node3D.new()
	world.add_child(hero)
	hero.global_position = world.point(6.0, 8.0)
	var people: Array = []
	for home: Dictionary in world.homes:
		var node := Node3D.new()
		world.add_child(node)
		var flat: Vector2 = home["flat"] * 0.8
		node.global_position = world.point(flat.x, flat.y)
		people.append({"node": node})
	var walls: Array = world.walls().map(func(spot: Dictionary) -> Dictionary:
		return {"normal": PlanetMap.normal_at(spot["flat"].x, spot["flat"].y), "angle": float(spot["radius"]) / PlanetMap.radius}
	)
	var from := Transform3D(Basis.IDENTITY, world.point(6.0, 22.0, 9.0)).looking_at(hero.global_position, Vector3.UP)
	var show: Node3D = Watching.new()
	world.add_child(show)
	show.setup(world, hero, people, [], walls, from)
	return [world, show, from]


static func _everywhere(t: RefCounted) -> void:
	t.suite("watching — 카메라가 땅에 묻히지도, 튀지도 않는다")
	for case: Array in [["sol.earth", 360], ["sol.earth.moon", 360], ["sol.mars", 77], ["sol.jupiter.io", 9], ["sol.venus", 360], ["polaris.isle", 360], ["andromeda.library", 360], ["exo:TOI-700 d", 360]]:
		var place: String = case[0]
		var made := _stage(t, place, case[1])
		var show: Node3D = made[1]
		t.ok("self" in show.kinds and "far" in show.kinds and "village" in show.kinds and show.kinds.size() >= 5, "%s 의 장면 %s" % [place, show.kinds])
		for kind: String in show.kinds:
			for round_: int in range(2):
				var shot: Dictionary = show.frame(kind, round_)
				var low := INF
				var leap := 0.0
				var spin := 0.0
				var last := Transform3D.IDENTITY
				for step: int in range(int((Watching.STAY + Watching.TAIL) / STEP) + 1):
					var here: Transform3D = show.look(shot, step * STEP)
					low = minf(low, here.origin.length() - show._ground(here.origin))
					if step > 0:
						leap = maxf(leap, here.origin.distance_to(last.origin) / STEP)
						spin = maxf(spin, rad_to_deg(here.basis.get_rotation_quaternion().angle_to(last.basis.get_rotation_quaternion())) / STEP)
					last = here
				t.ok(low > Watching.FLOOR - 0.2 and leap < (22.0 if kind == "far" else 9.0) and spin < 9.0,
						"%s %s %d: 땅에서 %.1f m, 빠르기 %.1f m/초, 고개 %.1f도/초" % [place, kind, round_, low, leap, spin])
		made[0].free()


## 첫 장면은 보던 자리에서 이어지고, 한 바퀴를 돌면 같은 장면도 다른 쪽에서 본다
static func _first_scene(t: RefCounted) -> void:
	t.suite("watching — 보던 자리에서 시작해 차례로 넘어간다")
	var made := _stage(t, "sol.mars", 360)
	var show: Node3D = made[1]
	show.step()
	t.eq(show.kind, "self", "첫 장면은 주인공 곁이다")
	t.ok((show.look(show._shot, 0.0) as Transform3D).origin.distance_to(made[2].origin) < 0.01, "보던 자리에서 떠난다")
	var order: Array = []
	for _count: int in range(show.kinds.size()):
		show.step()
		order.append(show.kind)
	t.eq(order.back(), "self", "한 바퀴를 돌면 다시 주인공 곁이다")
	t.eq(show.seen.size(), show.kinds.size(), "모든 장면을 보았다")
	var one: Transform3D = show.look(show.frame("far", 0), 0.0)
	var two: Transform3D = show.look(show.frame("far", 1), 0.0)
	t.ok(one.origin.distance_to(two.origin) > 60.0, "두 번째에는 다른 쪽에서 본다")
	var told := [0]
	show.turned.connect(func() -> void: told[0] += 1)
	show.step("far")
	for _tick: int in range(int(Watching.STAY * 1.4 / 0.1)):
		show.update(0.1)
	t.eq(told[0], 1, "한 장면이 끝났다는 소식은 한 번만 낸다")
	t.near(made[0].clear_sky, 1.0, 0.001, "하늘 밖에서는 별이 보인다")
	show.finish()
	t.near(made[0].clear_sky, 0.0, 0.001, "돌아오면 하늘이 본디대로다")
	made[0].free()
