extends RefCounted
## 산, 강, 다리, 이웃 마을의 자리와 건설 규칙.

const Scenery := preload("res://src/colony/scenery.gd")
const SceneryView := preload("res://scenes/surface/scenery_view.gd")
const SceneryLooks := preload("res://scenes/surface/scenery_looks.gd")
const Terrain := preload("res://src/colony/terrain_generator.gd")
const Exo := preload("res://src/catalog/exo_catalog.gd")
const WorldLooks := preload("res://scenes/surface/world_looks.gd")
const ExoLooks := preload("res://scenes/surface/exo_looks.gd")
const Land := preload("res://src/content/land.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const WorldScene := preload("res://scenes/surface/world_scene.gd")


static func run(t: RefCounted) -> void:
	_plans(t)
	_layout(t)
	_rules(t)
	_stands(t)
	_rivers(t)
	_stories(t)
	_firm_ground(t)


## 날씨마다 진짜 외계행성 하나씩
static func _samples() -> Dictionary:
	var out := {}
	for id: String in Exo.ids():
		var climate: String = Exo.traits(id)["climate"]
		if not out.has(climate):
			out[climate] = id
	return out


static func _plans(t: RefCounted) -> void:
	t.suite("scenery — 모든 곳에 산과 강의 계획과 빛깔이 있다")
	var worlds: Array = t.session().worlds.world_ids()
	for id: String in worlds:
		t.ok(Scenery.PLANS.has(id) and SceneryLooks.LOOKS.has(id), "%s 에 산과 강이 있다" % id)
	for id: String in Scenery.PLANS:
		var plan: Dictionary = Scenery.PLANS[id]
		var look: Dictionary = WorldLooks.LOOKS[id]
		t.eq(float(plan.get("sea", 0.0)), float(look["water"]["start"]) if look.has("water") and look["water"].has("start") else 0.0, "%s 의 바다는 화면의 바다와 같은 데서 시작한다" % id)
		for kind: String in plan["streams"]:
			t.ok(SceneryLooks.LOOKS[id].has(kind), "%s 의 %s 강 빛깔" % [id, kind])
	for climate: String in ExoLooks.CLIMATES:
		t.ok(Scenery.CLIMATES.has(climate), "%s 날씨의 산과 강" % climate)


static func _layout(t: RefCounted) -> void:
	t.suite("scenery — 산과 강은 집, 광물, 숨은 물건을 비켜 간다")
	var places: Array = Scenery.PLANS.keys() + _samples().values()
	for seed: int in [360, 77]:
		var game: RefCounted = t.session(seed)
		for place: String in places:
			if not game.state()["colonies"].has(place):
				t.teleport(game, place)
			var land: Dictionary = game.state()["colonies"].get(place, {"seed": Terrain.colony_seed(seed, place), "generator_version": Terrain.GENERATOR_VERSION, "deposits": []})
			var count: int = game.balance.native_count(place)
			var made: Dictionary = Scenery.of(place, land["seed"], land["generator_version"], count, land["deposits"])
			var wish: Dictionary = Scenery.plan(place)
			var here: Dictionary = Scenery._village(place, land["seed"], land["generator_version"], count, land["deposits"])
			var tag := "%s/%d " % [place, seed]
			t.ok(made["hills"].size() >= int(wish["hills"][1]) - 2, tag + "산 %d" % made["hills"].size())
			t.eq(made["streams"].size(), wish["streams"].size(), tag + "강")
			var clear := true
			for hill: Dictionary in made["hills"]:
				clear = clear and (hill["flat"] as Vector2).length() > float(hill["radius"]) + 30.0
				for home: Vector2 in here["homes"]:
					clear = clear and Scenery.gap(hill["flat"], home) > float(hill["radius"]) + 8.0
				for pile: Vector2 in here["piles"]:
					clear = clear and Scenery.gap(hill["flat"], pile) > float(hill["radius"])
			t.ok(clear, tag + "산이 집과 광물을 덮지 않는다")
			clear = true
			for stream: Dictionary in made["streams"]:
				var half: float = float(stream["wide"]) * 0.5
				for point: Vector2 in stream["points"]:
					clear = clear and point.length() > half + 18.0
					for home: Vector2 in here["homes"]:
						clear = clear and point.distance_to(home) > half + 7.0
					for pile: Vector2 in here["piles"]:
						clear = clear and point.distance_to(pile) > half + 2.0
					for thing: Vector2 in here["things"]:
						clear = clear and point.distance_to(thing) > half
			t.ok(clear, tag + "강이 착륙장, 집, 광물, 숨은 물건을 지나지 않는다")
			t.ok(_crossed(made, here), tag + "길이 강을 만나는 곳마다 다리가 있다")
			var mask: PackedByteArray = Terrain.buildable_mask(place, land["seed"], land["generator_version"])
			var free := 0
			for cell: int in range(Terrain.GRID * Terrain.GRID):
				free += 1 if mask[cell] == 1 and not made["cells"].has(cell) else 0
			t.ok(free > 400, tag + "지을 칸 %d" % free)


static func _crossed(made: Dictionary, here: Dictionary) -> bool:
	for end: Vector2 in here["ends"]:
		for stream: Dictionary in made["streams"]:
			if stream["kind"] == "ice":
				continue
			var points: PackedVector2Array = stream["points"]
			for step: int in range(points.size() - 1):
				var hit: Variant = Geometry2D.segment_intersects_segment(Vector2.ZERO, end, points[step], points[step + 1])
				if hit != null and not made["bridges"].any(func(bridge: Dictionary) -> bool: return bridge["flat"].distance_to(hit) < 10.0):
					return false
	return true


static func _rules(t: RefCounted) -> void:
	t.suite("scenery — 산과 강에는 시설을 짓지 않는다")
	var place := "sol.earth.moon"
	var game: RefCounted = t.session()
	t.teleport(game, place)
	var land: Dictionary = game.state()["colonies"][place]
	var count: int = game.balance.native_count(place)
	var first: Dictionary = Scenery.of(place, land["seed"], land["generator_version"], count, land["deposits"])
	Scenery._cache.clear()
	var again: Dictionary = Scenery.of(place, land["seed"], land["generator_version"], count, land["deposits"])
	t.eq(var_to_str(first), var_to_str(again), "같은 씨앗이면 같은 자리")
	var mask: PackedByteArray = Terrain.buildable_mask(place, land["seed"], land["generator_version"])
	var wild: Array = first["cells"].keys().filter(func(cell: int) -> bool: return mask[cell] == 1)
	t.ok(not wild.is_empty(), "산과 강이 차지한 칸이 있다")
	t.code(game.dispatch({"type": "BUILD", "colony_id": place, "building_type": "solar", "grid_x": wild[0] % Terrain.GRID, "grid_y": wild[0] / Terrain.GRID}),
			"INVALID_PLACEMENT", "산이나 강에는 지을 수 없다")


## 행성 돌림판과 별길 문이 설 자리, 놀이 보따리를 펼 자리에는 시설이 들어서지 않는다. 예전에는 기지가 자라며 돌림판과 문을 뚫고 지어졌다.
static func _stands(t: RefCounted) -> void:
	t.suite("scenery — 돌림판, 별길 문, 놀이 보따리의 자리를 비워 둔다")
	for seed: int in [360, 77, 5]:
		var game: RefCounted = t.session(seed)
		for place: String in Scenery.PLANS.keys():
			if not game.state()["colonies"].has(place):
				t.teleport(game, place)
			if not game.state()["colonies"].has(place):
				continue
			var land: Dictionary = game.state()["colonies"][place]
			var made: Dictionary = Scenery.of(place, land["seed"], land["generator_version"], game.balance.native_count(place), land["deposits"])
			var held: Array = made["stands"]["cells"].keys()
			var tag := "%s/%d " % [place, seed]
			t.ok(made["stands"]["wheel"] != Vector2.INF and made["stands"]["road"] != Vector2.INF and made["stands"]["yard"] != Vector2.INF and made["stands"]["gate"] != Vector2.INF and held.size() == (6 if place == "sol.earth" else 5), tag + "돌림판 한 칸, 별길 문과 계단 두 칸, 놀이 보따리 한 칸, 짝문 한 칸(지구는 편지 분류대 한 칸 더)")
			t.ok(held.all(func(cell: int) -> bool: return not made["cells"].has(cell)), tag + "산과 강을 비켜 있다")
			t.ok(land["deposits"].all(func(pile: Dictionary) -> bool: return not held.has(int(pile["grid_y"]) * Terrain.GRID + int(pile["grid_x"]))), tag + "광물을 비켜 있다")
			var free: Vector2i = game.advisor.free_cell(land)
			t.ok(not held.has(free.y * Terrain.GRID + free.x), tag + "길잡이가 그 자리를 고르지 않는다")
			if held.is_empty():
				continue
			t.code(game.dispatch({"type": "BUILD", "colony_id": place, "building_type": "solar", "grid_x": held[0] % Terrain.GRID, "grid_y": held[0] / Terrain.GRID}),
					"INVALID_PLACEMENT", tag + "그 자리에는 지을 수 없다")


## 물은 거꾸로 흐르지 않고, 높이는 어디서나 이어진다
static func _rivers(t: RefCounted) -> void:
	t.suite("scenery — 강물은 아래로만 흐른다")
	var raw := PackedFloat32Array([5.0, 4.0, 4.6, 6.0, 2.0, 1.0, 1.4, 0.2])
	var run: PackedFloat32Array = SceneryView._downhill(raw)
	t.eq(run.size(), raw.size(), "마디 수가 같다")
	var down := true
	for index: int in range(1, run.size()):
		down = down and run[index] <= run[index - 1] + 0.0001
	t.ok(down, "오르막이 없다: %s" % str(run))
	for kind: String in ["peak", "snow", "volcano", "dome", "mesa", "shield", "fold"]:
		var hill := {"kind": kind, "high": 20.0, "radius": 30.0, "phase": 0.4, "u": Vector3.RIGHT, "v": Vector3.BACK}
		var top := 0.0
		var jump := 0.0
		for turn: int in range(12):
			var way := Vector3(cos(turn * TAU / 12.0), 0.0, sin(turn * TAU / 12.0))
			var last: float = SceneryView._rise(hill, way, 0.0)
			for step: int in range(1, 121):
				var high: float = SceneryView._rise(hill, way, step / 100.0)
				jump = maxf(jump, absf(high - last))
				top = maxf(top, high)
				last = high
			t.near(last, 0.0, 0.01, "%s 산자락은 땅과 이어진다" % kind)
		t.ok(top > 14.0 and top < 23.0 and jump < 2.6, "%s 산 높이 %.1f, 가장 큰 턱 %.2f" % [kind, top, jump])


## 산에서 내려온 강의 둑이 다진 집터를 덮어 북극성의 집이 2.6 m 묻혀 있었고, 산기슭 칸에 지은 시설은 5.7 m 까지 묻혔다(2026-12-31).
static func _firm_ground(t: RefCounted) -> void:
	t.suite("scenery — 집과 광물 더미의 밑은 평평하고, 시설은 산기슭에 붙지 않는다")
	var game: RefCounted = t.session(360, false)
	for place: String in ["polaris.isle", "psr1257.c", "sol.saturn.titan"]:
		t.teleport(game, place)
		var land: Dictionary = game.state()["colonies"][place]
		var count: int = game.balance.native_count(place)
		var made: Dictionary = Scenery.of(place, land["seed"], land["generator_version"], count, land["deposits"])
		var nearest := INF
		for cell: Vector2 in _open_cells(place, land, made):
			for hill: Dictionary in made["hills"]:
				nearest = minf(nearest, Scenery.gap(cell, hill["flat"]) - float(hill["radius"]))
		t.ok(nearest >= Scenery.FOOT_ROOM, "%s: 지을 수 있는 칸은 산기슭에서 %.1f m 넘게 떨어져 있다" % [place, nearest])
		var shut: Array = []
		for world_seed: int in [360, 77, 1234, 50908, 271494]:
			var other: Dictionary = game.colony.create(place, world_seed)
			var there: Dictionary = Scenery.of(place, other["seed"], other["generator_version"], count, other["deposits"])
			shut += other["deposits"].filter(func(pile: Dictionary) -> bool: return there["cells"].has(int(pile["grid_y"]) * Terrain.GRID + int(pile["grid_x"])))
		shut += land["deposits"].filter(func(pile: Dictionary) -> bool: return made["cells"].has(int(pile["grid_y"]) * Terrain.GRID + int(pile["grid_x"])))
		t.eq(shut.size(), 0, "%s: 막힌 광물 더미가 없다(여섯 판)" % place)
		var world := WorldScene.new()
		world.build(place, {"catalog": game.catalog, "ephemeris": game.ephemeris, "jd": game.current_jd()},
				{"seed": land["seed"], "version": land["generator_version"], "deposits": land["deposits"]})
		var most := 0.0
		for spot: Vector2i in Terrain.native_spots(place, land["seed"], land["generator_version"], count, land["deposits"]):
			var at := PlanetMap.cell_center(spot.x, spot.y)
			for turn: int in range(12):
				var side := at + Vector2.from_angle(TAU * turn / 12.0) * 5.5
				most = maxf(most, world.height_at(side.x, side.y) - world.height_at(at.x, at.y))
		t.ok(most < 1.0, "%s: 집 둘레의 땅이 집터보다 %.2f m 넘게 높지 않다" % [place, most])
		world.free()


static func _open_cells(place: String, land: Dictionary, made: Dictionary) -> Array:
	var mask := Terrain.buildable_mask(place, land["seed"], land["generator_version"])
	var out: Array = []
	for number: int in range(Terrain.GRID * Terrain.GRID):
		if mask[number] == 1 and not made["cells"].has(number):
			out.append(PlanetMap.cell_center(number % Terrain.GRID, int(number / float(Terrain.GRID))))
	return out


static func _stories(t: RefCounted) -> void:
	t.suite("scenery — 진짜 산과 강 이야기")
	for id: String in Scenery.PLANS:
		t.eq(Land.has(id), id.begins_with("sol."), "%s: 확인한 태양계 천체에만 이야기가 있다" % id)
	for id: String in Land.data()["places"]:
		var told: Dictionary = Land.data()["places"][id]
		t.ok(Land.words(id).length() <= 100 and Land.words(id).ends_with("요."), "%s 글의 길이와 말투" % id)
		t.ok(Land.top(id).length() <= 44 and Land.top(id).ends_with("요."), "%s 꼭대기 한 줄" % id)
		t.ok(not told["sources"].is_empty(), "%s 확인한 곳이 적혀 있다" % id)
