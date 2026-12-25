extends RefCounted
## 꼬마 행성 위에서 눌러 걷기: 집이나 바위가 길을 막아도 돌아서 끝까지 가는지.

const Walker := preload("res://scenes/surface/walker.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")

const STEP := 0.5              ## 한 번에 걷는 거리(m)


static func run(t: RefCounted) -> void:
	_paths(t)
	_clicks(t)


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
	# 집 안을 누르면 담장 앞에서 멈춘다.
	var walker := _walker([home], Vector2(0, 0))
	var goal := PlanetMap.normal_at(0, -60)
	for _index: int in range(400):
		_step(walker, goal)
	t.near(walker.distance_to(goal), 12.2, 0.6, "집을 누르면 집 앞에서 멈춘다")
	walker.free()


static func _walk(t: RefCounted, words: String, spots: Array, from: Vector2, to: Vector2, most: float) -> void:
	var walker := _walker(spots, from)
	var goal := PlanetMap.normal_at(to.x, to.y)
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
	walker.normal = walker._push_out((walker.normal + way * STEP / PlanetMap.RADIUS).normalized())
