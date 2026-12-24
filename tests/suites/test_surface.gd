extends RefCounted
## 꼬마 행성 위에서 눌러 걷기: 집이나 바위가 길을 막아도 돌아서 끝까지 가는지.

const Walker := preload("res://scenes/surface/walker.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")

const STEP := 0.5              ## 한 번에 걷는 거리(m)


static func run(t: RefCounted) -> void:
	_paths(t)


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
