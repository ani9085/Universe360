extends RefCounted
## 산, 강, 다리, 이웃 마을의 자리. 같은 (천체 ID, seed, 생성기 버전)이면 항상 같다.
## 건설 규칙(산과 강에는 시설을 못 짓는다)과 화면이 이 자리를 함께 쓴다. 땅 모양은 상상이고, 진짜 지형에서 착안한 것은 data/worlds/land.json 에 적는다.
## 자리는 모두 착륙장 기준 평면 좌표(m)다. 멀리 있는 것끼리의 거리는 둥근 땅 위에서 잰다.

const Terrain := preload("res://src/colony/terrain_generator.gd")
const Exo := preload("res://src/catalog/exo_catalog.gd")
const Own := preload("res://src/content/own_world.gd")
const Maker := preload("res://src/content/maker.gd")

const USUAL := 160.0             ## 행성 반지름(m). 화면의 PlanetMap.USUAL 과 같다
const HALF := 256.0
const CELL := 16.0
const GRID := 32
const STEP := 8.0                ## 강길을 찾는 격자
const SPAN := 30                 ## 가운데에서 격자 끝까지의 칸 수(240 m)
const LIP := 3.0                 ## 강둑의 너비
const FOOT_ROOM := 7.0           ## 산기슭에서 시설의 가운데까지 비워 둘 거리(m)

## 산의 꼴: peak 뾰족한 산, snow 눈 덮인 산, volcano 화산, dome 둥근 산(구름·베개), mesa 윗면이 납작한 산, shield 넓고 낮은 화산, fold 접은 산
## 강의 꼴: water 물, methane 메탄, lava 용암, cream 구름·실·밀랍처럼 뽀얀 것, stars 별빛, ink 먹물, dry 마른 강바닥, ice 빙하, frozen 언 강
## 빙하(ice)와 마른 강(dry), 언 강(frozen)은 걸어서 건너고, 용암과 메탄은 훌쩍 뛰어넘는다.
const PLANS := {
	"sol.earth": {"hills": ["snow", 8], "streams": ["water"], "sea": 205.0},
	"sol.earth.moon": {"hills": ["peak", 10], "streams": ["dry"]},
	"sol.mars": {"hills": ["shield", 9], "streams": ["dry", "ice"]},
	"sol.venus": {"hills": ["volcano", 9], "streams": ["lava"]},
	"sol.mercury": {"hills": ["peak", 10], "streams": ["ice"]},
	"sol.jupiter": {"hills": ["dome", 10], "streams": ["cream"]},
	"sol.saturn": {"hills": ["snow", 9], "streams": ["ice"]},
	"sol.uranus": {"hills": ["dome", 10], "streams": ["cream"]},
	"sol.neptune": {"hills": ["fold", 9], "streams": ["cream"]},
	"sol.jupiter.io": {"hills": ["volcano", 9], "streams": ["lava", "lava"], "sea": 285.0},
	"sol.jupiter.europa": {"hills": ["peak", 8], "streams": ["frozen", "ice"]},
	"sol.saturn.titan": {"hills": ["peak", 8], "streams": ["methane"], "sea": 262.0},
	"sol.pluto": {"hills": ["snow", 9], "streams": ["ice"]},
	"proxima.b": {"hills": ["snow", 9], "streams": ["water"]},
	"trappist1.e": {"hills": ["peak", 8], "streams": ["water"]},
	"kepler16.moon": {"hills": ["fold", 8], "streams": ["frozen"]},
	"sirius.isle": {"hills": ["snow", 9], "streams": ["water"]},
	"tauceti.isle": {"hills": ["dome", 9], "streams": ["water"]},
	"altair.isle": {"hills": ["peak", 9], "streams": ["stars"]},
	"vega.isle": {"hills": ["dome", 9], "streams": ["cream"]},
	"pleiades.isle": {"hills": ["dome", 9], "streams": ["stars"]},
	"polaris.isle": {"hills": ["snow", 10], "streams": ["frozen", "ice"]},
	"betelgeuse.isle": {"hills": ["dome", 9], "streams": ["cream"]},
	"psr1257.c": {"hills": ["peak", 8], "streams": ["water"], "sea": 215.0},
	"andromeda.library": {"hills": ["fold", 9], "streams": ["ink"]},
	"maker.desk": {"hills": ["fold", 22], "streams": ["ink", "stars"], "hamlets": 7},
}
## 진짜 외계행성은 날씨마다
const CLIMATES := {
	"lava": {"hills": ["volcano", 8], "streams": ["lava"], "sea": 172.0},
	"scorched": {"hills": ["mesa", 10], "streams": ["dry"]},
	"desert": {"hills": ["mesa", 10], "streams": ["dry"]},
	"dry": {"hills": ["mesa", 9], "streams": ["water"]},
	"meadow": {"hills": ["snow", 8], "streams": ["water"], "sea": 196.0},
	"eyeball": {"hills": ["snow", 9], "streams": ["water"]},
	"frost": {"hills": ["snow", 9], "streams": ["frozen", "ice"]},
	"ice": {"hills": ["snow", 9], "streams": ["ice"]},
	"sea_ice": {"hills": ["snow", 7], "streams": ["frozen"], "sea": 158.0},
	"sea_steam": {"hills": ["peak", 7], "streams": ["water"], "sea": 156.0},
	"sea_mist": {"hills": ["peak", 7], "streams": ["water"], "sea": 154.0},
	"cloud_fire": {"hills": ["dome", 10], "streams": ["lava"]},
	"cloud_ember": {"hills": ["dome", 10], "streams": ["cream"]},
	"cloud_dusk": {"hills": ["dome", 10], "streams": ["cream"]},
	"cloud_white": {"hills": ["dome", 10], "streams": ["cream"]},
	"cloud_cream": {"hills": ["dome", 10], "streams": ["cream"]},
	"cloud_blue": {"hills": ["dome", 10], "streams": ["cream"]},
	"pebble": {"hills": ["peak", 10], "streams": ["dry"]},
	"ash": {"hills": ["peak", 9], "streams": ["stars"]},
}
const WIDE := {"ice": 23.0, "dry": 12.0, "frozen": 11.0, "cream": 11.0, "lava": 9.0, "methane": 9.5}
const TALL := {"peak": 0.66, "snow": 0.70, "volcano": 0.60, "dome": 0.52, "mesa": 0.44, "shield": 0.42, "fold": 0.64}

static var _cache: Dictionary = {}
static var _radius := USUAL        ## 자리를 짜는 동안만 그 행성의 반지름이다. 규칙이 다른 행성을 셈할 때는 늘 USUAL


## 행성의 반지름(m). 숨은 행성만 두 배 크다
static func radius_of(place: String) -> float:
	return Maker.RADIUS if place == Maker.PLACE else USUAL


static func plan(place: String) -> Dictionary:
	if PLANS.has(place):
		return PLANS[place]
	if place == Own.PLANET:
		return CLIMATES[Own.traits()["climate"]]
	return CLIMATES.get(Exo.traits(place)["climate"], {}) if Exo.has(place) else {}


## {hills: [{flat, radius, high, kind}], streams: [{kind, points, wide, lake}], bridges: [{flat, way, long, stream}],
##  cottages: [{flat, door, size}], cells: {칸 번호: true}, stands: {wheel: 평면 좌표, road: 평면 좌표, road_way: 문 뒤쪽, rack: 지구 우체국의 편지 분류대, gate: 별문의 짝문, cells: {칸 번호: true}}}
static func of(place: String, seed: int, version: int, count: int, deposits: Array) -> Dictionary:
	var key := "%s|%d|%d|%d" % [Own.key(place), seed, version, count]
	if _cache.has(key):
		return _cache[key]
	var made := {"hills": [], "streams": [], "bridges": [], "cottages": [], "cells": {}, "stands": {"wheel": Vector2.INF, "road": Vector2.INF, "road_way": Vector2.ZERO, "rack": Vector2.INF, "gate": Vector2.INF, "cells": {}}}
	var wish := plan(place)
	if wish.is_empty():
		_cache[key] = made
		return made
	_radius = radius_of(place)
	var random := RandomNumberGenerator.new()
	random.seed = Terrain.hash32(seed ^ Terrain.hash_string(place) ^ 0x5CE4E ^ (version * 101))
	var here := _village(place, seed, version, count, deposits)
	here["sea"] = float(wish.get("sea", 0.0))
	if here["sea"] > 0.0 and Exo.has(place):
		here["sea"] = maxf(here["sea"], float(here["farthest"]) + 40.0)
	_raise_hills(made, here, wish["hills"], random)
	for index: int in range(wish["streams"].size()):
		_lead_stream(made, here, str(wish["streams"][index]), index, random)
	_settle(made, here, random, 0 if place == Own.PLANET else (2 if Exo.has(place) else int(wish.get("hamlets", 3))))      # 내 행성에는 이웃 마을이 없다
	made["cells"] = _cells(made)
	_reserve_stands(made, here, Terrain.buildable_mask(place, seed, version), ["wheel", "road", "yard"] if place == Own.PLANET else ["wheel", "road", "yard", "gate"])
	if place == "sol.earth" and here["landmark"] != Vector2.INF:
		_reserve_rack(made, here, Terrain.buildable_mask(place, seed, version))
	_close_feet(made)
	for pile: Vector2 in here["piles"]:      # 강가에 놓인 더미도 캘 수 있어야 한다. 막아 두면 눈앞에 두고도 채굴기를 짓지 못한다
		made["cells"].erase(_cell_at(pile))
	_radius = USUAL
	_cache[key] = made
	return made


## 시설을 지을 수 없는 칸(산, 강, 이웃 마을) {칸 번호: true}
static func cells(place: String, seed: int, version: int, count: int, deposits: Array) -> Dictionary:
	return of(place, seed, version, count, deposits)["cells"]


## 행성 돌림판, 별길 문, 놀이 보따리, 짝문의 자리라서 시설을 지을 수 없는 칸 {칸 번호: true}
static func stand_cells(place: String, seed: int, version: int, count: int, deposits: Array) -> Dictionary:
	return of(place, seed, version, count, deposits)["stands"]["cells"]


## 착륙장을 둘러싼 열두 칸 가운데 돌림판 한 칸, 별길 문과 그 뒤로 떠 있는 봉투 계단 두 칸, 놀이 보따리를 펴 둔 멍석 한 칸, 내 행성에서 짝문을 부치면 세울 한 칸을 맡아 둔다.
## 내려서면 돌림판은 왼쪽 앞, 문은 오른쪽 앞에 보이는 칸부터 본다. 마을로 가는 길을 막지 않는 칸을 먼저 고른다.
static func _reserve_stands(made: Dictionary, here: Dictionary, mask: PackedByteArray, wants: Array) -> void:
	const ASIDE := {"wheel": -64.0, "road": 64.0, "yard": -96.0, "gate": 118.0}
	var stands: Dictionary = made["stands"]
	var taken: Dictionary = made["cells"].duplicate()
	for pile: Vector2 in here["piles"]:
		taken[_cell_at(pile)] = true
	for what: String in wants:
		var toward: Vector2 = (here["front"] as Vector2).rotated(deg_to_rad(ASIDE[what]))
		var best: Array = []
		var least := INF
		for x: int in range(Terrain.PAD_MIN - 1, Terrain.PAD_MAX + 2):
			for y: int in range(Terrain.PAD_MIN - 1, Terrain.PAD_MAX + 2):
				if Terrain.is_pad(x, y):
					continue
				var step := Vector2i(signi(x - Terrain.PAD_MIN) if x < Terrain.PAD_MIN or x > Terrain.PAD_MAX else 0, signi(y - Terrain.PAD_MIN) if y < Terrain.PAD_MIN or y > Terrain.PAD_MAX else 0)
				var used: Array = [Vector2i(x, y), Vector2i(x, y) + step] if what == "road" else [Vector2i(x, y)]
				if used.any(func(cell: Vector2i) -> bool: return taken.has(cell.y * GRID + cell.x) or mask[cell.y * GRID + cell.x] != 1):
					continue
				var flat := _center(x, y)
				var cost := absf(flat.angle_to(toward)) + (10.0 if _off_trail(flat, here["ends"]) < (6.2 if what == "road" else 5.0) else 0.0)
				if cost < least - 0.0001:
					least = cost
					best = used
					stands[what] = flat
					if what == "road":
						stands["road_way"] = Vector2(step).normalized()
		for cell: Vector2i in best:
			taken[cell.y * GRID + cell.x] = true
			stands["cells"][cell.y * GRID + cell.x] = true


## 우체국 옆 칸 하나를 편지 분류대에 맡겨 둔다. 착륙장에서 걸어올 때 우체국에 가려지지 않고 길을 막지 않는 칸이다
static func _reserve_rack(made: Dictionary, here: Dictionary, mask: PackedByteArray) -> void:
	var stands: Dictionary = made["stands"]
	var office: Vector2 = here["landmark"]
	var least := INF
	for x: int in range(GRID):
		for y: int in range(GRID):
			var flat := _center(x, y)
			var off := flat - office
			if off.length() > 44.0 or maxf(absf(off.x), absf(off.y)) < CELL or Terrain.is_pad(x, y):
				continue
			var cell := y * GRID + x
			if made["cells"].has(cell) or stands["cells"].has(cell) or mask[cell] != 1 or here["piles"].any(func(pile: Vector2) -> bool: return _cell_at(pile) == cell):
				continue
			var turn := absf(off.angle_to(-office))
			var cost := off.length() + maxf(turn - PI * 0.5, 0.0) * 40.0 + maxf(PI * 0.2 - turn, 0.0) * 40.0 + (60.0 if _off_trail(flat, here["ends"]) < 6.0 else 0.0)
			if cost < least - 0.0001:
				least = cost
				stands["rack"] = flat
	if stands["rack"] != Vector2.INF:
		stands["cells"][_cell_at(stands["rack"])] = true


static func _cell_at(flat: Vector2) -> int:
	return int((flat.y + HALF) / CELL) * GRID + int((flat.x + HALF) / CELL)


static func normal(flat: Vector2) -> Vector3:
	var reach := flat.length()
	if reach < 0.0001:
		return Vector3.UP
	var sine := sin(reach / _radius)
	return Vector3(flat.x / reach * sine, cos(reach / _radius), flat.y / reach * sine)


## 둥근 땅 위의 거리(m)
static func gap(a: Vector2, b: Vector2) -> float:
	return _radius * normal(a).angle_to(normal(b))


# ───────────────────────── 마을이 쓰는 자리 ─────────────────────────

static func _village(place: String, seed: int, version: int, count: int, deposits: Array) -> Dictionary:
	var homes: Array = []
	var farthest := 0.0
	for spot: Vector2i in Terrain.native_spots(place, seed, version, count, deposits):
		var at := _center(spot.x, spot.y)
		homes.append(at)
		farthest = maxf(farthest, at.length())
	var corner: Vector2i = Terrain.landmark_spot(place, seed, version, count, deposits)
	var landmark := _center(corner.x, corner.y) + Vector2(CELL, CELL) * 0.5 if corner.x >= 0 else Vector2.INF
	var piles: Array = deposits.map(func(pile: Dictionary) -> Vector2: return _center(int(pile["grid_x"]), int(pile["grid_y"])))
	var sea := float(plan(place).get("sea", 0.0))
	var things: Array = []
	for spot: Vector2i in Terrain.treasure_spots(place, seed, version, 5, 60, int(sea) - 30 if sea > 0.0 else 460):
		things.append(Vector2.from_angle(deg_to_rad(spot.y * 0.1)) * float(spot.x))
	var ends: Array = homes.duplicate()
	if landmark != Vector2.INF:
		ends.append(landmark)
	return {"homes": homes, "landmark": landmark, "piles": piles, "things": things, "ends": ends, "farthest": farthest,
			"front": landmark.normalized() if landmark != Vector2.INF else Vector2(0, -1)}


static func _center(grid_x: int, grid_y: int) -> Vector2:
	return Vector2((grid_x + 0.5) * CELL - HALF, (grid_y + 0.5) * CELL - HALF)


## 착륙장에서 집과 상징물로 가는 길까지의 거리
static func _off_trail(flat: Vector2, ends: Array) -> float:
	var least := INF
	for end: Vector2 in ends:
		least = minf(least, flat.distance_to(Geometry2D.get_closest_point_to_segment(flat, Vector2.ZERO, end)))
	return least


# ───────────────────────── 산 ─────────────────────────

static func _raise_hills(made: Dictionary, here: Dictionary, wish: Array, random: RandomNumberGenerator) -> void:
	var front: Vector2 = here["front"]
	var sea: float = here["sea"]
	var tries := 0
	while made["hills"].size() < int(wish[1]) and tries < 4500:
		tries += 1
		var number: int = made["hills"].size()
		var near := number < 4
		var backdrop := number < 2 and tries < 1500
		var radius := random.randf_range(20.0, 29.0) if near else random.randf_range(25.0, 39.0)
		var flat: Vector2
		if backdrop:
			# 내리면 상징물의 왼쪽과 오른쪽 너머로 봉우리가 하나씩 보인다
			radius = random.randf_range(28.0, 34.0) - (6.0 if tries > 700 else 0.0)
			var side: float = 1.0 if number == 0 or front.cross(made["hills"][0]["flat"]) < 0.0 else -1.0
			flat = front.rotated(random.randf_range(0.08, 0.66 if tries < 800 else 1.05) * (side if number > 0 or random.randf() < 0.5 else -side)) * random.randf_range(76.0, 88.0 + tries * 0.04)
		elif near and tries < 2800:
			flat = Vector2.from_angle(random.randf() * TAU) * random.randf_range(74.0, 175.0)
		else:
			flat = Vector2.from_angle(random.randf() * TAU) * acos(clampf(1.0 - 2.0 * random.randf(), -0.985, 0.6)) * _radius
		var reach := flat.length()
		if reach < radius + 34.0 or reach > 470.0 * _radius / USUAL:
			continue
		# 바닷가에 반쯤 걸치면 물에 잠기므로, 뭍에 온전히 서거나 먼바다의 섬이 된다
		if sea > 0.0 and reach + radius > sea - 14.0 and reach - radius < sea + 62.0:
			continue
		var free: bool = _off_trail(flat, here["ends"]) > radius * 0.8 + 6.0
		for home: Vector2 in here["homes"]:
			free = free and gap(flat, home) > radius + 12.0
		if here["landmark"] != Vector2.INF:
			free = free and gap(flat, here["landmark"]) > radius + 18.0
		for pile: Vector2 in here["piles"]:
			free = free and gap(flat, pile) > radius + 8.0
		for other: Dictionary in made["hills"]:
			free = free and gap(flat, other["flat"]) > (radius + float(other["radius"])) * 0.86
		if not free:
			continue
		var island := sea > 0.0 and reach > sea
		made["hills"].append({"flat": flat, "radius": radius, "kind": str(wish[0]), "island": island,
				"high": radius * float(TALL[wish[0]]) * (random.randf_range(1.30, 1.48) if backdrop else random.randf_range(0.88, 1.12)) + (7.0 if island else 0.0), "phase": random.randf() * TAU})


# ───────────────────────── 강 ─────────────────────────

## 산에서 흘러나와 마을 곁을 지나 바다나 호수로 간다. 집과 광물 더미를 비켜 가는 길을 격자에서 찾아 부드럽게 다듬는다.
static func _lead_stream(made: Dictionary, here: Dictionary, kind: String, index: int, random: RandomNumberGenerator) -> void:
	var wide: float = WIDE.get(kind, 10.0)
	var land: Array = made["hills"].filter(func(hill: Dictionary) -> bool: return not hill["island"] and hill["flat"].length() < 205.0)
	if land.is_empty():
		return
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(-SPAN, -SPAN, SPAN * 2 + 1, SPAN * 2 + 1)
	grid.cell_size = Vector2(STEP, STEP)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ALWAYS
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	grid.update()
	var room := wide * 0.5 + LIP
	var fine := FastNoiseLite.new()
	fine.seed = random.randi()
	fine.frequency = 0.021
	for y: int in range(-SPAN, SPAN + 1):
		for x: int in range(-SPAN, SPAN + 1):
			var flat := Vector2(x, y) * STEP
			var closed := flat.length() < 33.0 + room or flat.length() > SPAN * STEP
			for home: Vector2 in here["homes"]:
				closed = closed or flat.distance_to(home) < 12.0 + room
			for pile: Vector2 in here["piles"]:
				closed = closed or flat.distance_to(pile) < 7.0 + room
			for thing: Vector2 in here["things"]:
				closed = closed or flat.distance_to(thing) < 4.0 + room
			if here["landmark"] != Vector2.INF:
				closed = closed or flat.distance_to(here["landmark"]) < 15.0 + room
			for hill: Dictionary in made["hills"]:
				closed = closed or gap(flat, hill["flat"]) < float(hill["radius"]) * 0.94 + room * 0.5
			for other: Dictionary in made["streams"]:
				for point: Vector2 in other["points"]:
					closed = closed or flat.distance_to(point) < room + float(other["wide"]) * 0.5 + LIP + 4.0
			var cell := Vector2i(x, y)
			if closed:
				grid.set_point_solid(cell)
			else:
				# 울퉁불퉁한 값이 강을 굽이치게 한다. 길을 나란히 덮지 않게 길 위는 비싸다.
				var toll := 1.0 + maxf(fine.get_noise_2dv(flat), -0.2) * 14.0
				grid.set_point_weight_scale(cell, maxf(toll, 1.0) * (3.4 if _off_trail(flat, here["ends"]) < room + 3.0 else 1.0))
	var best: Array = []
	var order := land.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["flat"].length() < b["flat"].length())
	if index > 0:
		order.reverse()
	for hill: Dictionary in order:
		for attempt: int in range(16):
			var via := (here["front"] as Vector2).rotated(random.randf_range(0.45, 1.5) * (1.0 if random.randf() < 0.5 else -1.0)) * random.randf_range(46.0, 68.0)
			if index > 0:
				via = Vector2.from_angle(random.randf() * TAU) * random.randf_range(100.0, 190.0)
			var away := hill["flat"].angle() as float + PI + random.randf_range(-1.1, 1.1)
			var last := Vector2.from_angle(away) * (minf(float(here["sea"]) + 12.0, 232.0) if here["sea"] > 0.0 else random.randf_range(150.0, 212.0))
			if kind == "ice":
				# 빙하는 산골짜기를 짧게 내려와 뭉툭하게 끝난다
				# 마을에서 보이는 쪽으로 흘러내린다
				via = hill["flat"] + (-(hill["flat"] as Vector2)).normalized().rotated(random.randf_range(-1.5, 1.5)) * (float(hill["radius"]) + 24.0)
				last = via + (via - hill["flat"]).normalized().rotated(random.randf_range(-0.7, 0.7)) * random.randf_range(34.0, 60.0)
			var foot: Vector2 = hill["flat"] + (via - hill["flat"]).normalized() * (float(hill["radius"]) + room + 3.0)
			var one := _route(grid, foot, via)
			var two := _route(grid, via, last)
			if one.is_empty() or two.is_empty():
				continue
			var whole: Array = [hill["flat"] + (foot - hill["flat"]).normalized() * float(hill["radius"]) * (0.13 if hill["kind"] == "volcano" else (0.34 if kind == "ice" else 0.5)),
					hill["flat"] + (foot - hill["flat"]).normalized() * float(hill["radius"]) * 0.8]
			whole.append_array(one)
			whole.append_array(two.slice(1))
			if _tangled(whole, room * 2.0 + 3.0) or (kind == "ice" and one.size() + two.size() > 18):
				continue
			# 호수가 들어갈 만큼 트인 곳에서 끝나는 길을 먼저 찾는다
			if here["sea"] <= 0.0 and kind not in ["ice", "dry"] and attempt < 12 and _open_room(whole[-1], made, here) < 17.0:
				continue
			best = whole
			break
		if not best.is_empty():
			break
	if best.is_empty():
		return
	var points := _soften(best)
	var stream := {"kind": kind, "points": points, "wide": wide, "lake": {}}
	if here["sea"] <= 0.0 and kind not in ["ice", "dry"]:
		var pool := minf(random.randf_range(15.0, 21.0), _open_room(points[-1], made, here) - 4.0)
		if pool > 9.0:
			stream["lake"] = {"flat": points[-1], "radius": pool, "phase": random.randf() * TAU}
	made["streams"].append(stream)
	if kind != "ice":
		_bridge(made, here, made["streams"].size() - 1)


static func _route(grid: AStarGrid2D, from: Vector2, to: Vector2) -> Array:
	var a := _open_cell(grid, from)
	var b := _open_cell(grid, to)
	if a == Vector2i.MAX or b == Vector2i.MAX or a == b:
		return []
	return Array(grid.get_point_path(a, b))


static func _open_cell(grid: AStarGrid2D, flat: Vector2) -> Vector2i:
	var middle := Vector2i((flat / STEP).round())
	for ring: int in range(3):
		for y: int in range(-ring, ring + 1):
			for x: int in range(-ring, ring + 1):
				var cell := middle + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == ring and grid.is_in_boundsv(cell) and not grid.is_point_solid(cell):
					return cell
	return Vector2i.MAX


## 강이 제 몸을 스치면 다시 찾는다
static func _tangled(points: Array, room: float) -> bool:
	for a: int in range(points.size()):
		for b: int in range(a + 6, points.size()):
			if (points[a] as Vector2).distance_to(points[b]) < room:
				return true
	return false


## 모서리를 깎아 부드러운 굽이로 만들고 고른 간격으로 다시 찍는다
static func _soften(rough: Array) -> PackedVector2Array:
	# 격자의 계단이 남지 않게 둘 걸러 하나만 남기고 깎는다
	var line := PackedVector2Array([rough[0], rough[1]])
	for index: int in range(2, rough.size() - 2, 3):
		line.append(rough[index])
	line.append(rough[-1])
	for _round: int in range(3):
		var next := PackedVector2Array([line[0]])
		for index: int in range(line.size() - 1):
			next.append(line[index].lerp(line[index + 1], 0.25))
			next.append(line[index].lerp(line[index + 1], 0.75))
		next.append(line[-1])
		line = next
	var out := PackedVector2Array([line[0]])
	var carry := 0.0
	for index: int in range(line.size() - 1):
		var long := line[index].distance_to(line[index + 1])
		while carry + long >= 4.0:
			var step := 4.0 - carry
			line[index] = line[index].move_toward(line[index + 1], step)
			out.append(line[index])
			long -= step
			carry = 0.0
		carry += long
	return out


## 그 자리에서 가장 가까운 것까지 비어 있는 거리
static func _open_room(flat: Vector2, made: Dictionary, here: Dictionary) -> float:
	var least := flat.length() - 24.0
	for home: Vector2 in here["homes"]:
		least = minf(least, gap(flat, home) - 12.0)
	for pile: Vector2 in here["piles"]:
		least = minf(least, gap(flat, pile) - 8.0)
	for thing: Vector2 in here["things"]:
		least = minf(least, gap(flat, thing) - 5.0)
	if here["landmark"] != Vector2.INF:
		least = minf(least, gap(flat, here["landmark"]) - 15.0)
	for hill: Dictionary in made["hills"]:
		least = minf(least, gap(flat, hill["flat"]) - float(hill["radius"]) * 0.9)
	for lane: Dictionary in made["streams"]:
		for point: Vector2 in lane["points"]:
			least = minf(least, gap(flat, point) - float(lane["wide"]) * 0.5 - LIP)
	return minf(least, _off_trail(flat, here["ends"]) - 4.0)


## 길이 강을 건너는 곳마다 다리를 놓는다
static func _bridge(made: Dictionary, here: Dictionary, index: int) -> void:
	var stream: Dictionary = made["streams"][index]
	var points: PackedVector2Array = stream["points"]
	for end: Vector2 in here["ends"]:
		for step: int in range(points.size() - 1):
			var hit: Variant = Geometry2D.segment_intersects_segment(Vector2.ZERO, end, points[step], points[step + 1])
			if hit == null:
				continue
			var way := end.normalized()
			var slant := maxf(absf(way.cross((points[step + 1] - points[step]).normalized())), 0.5)
			var near: bool = made["bridges"].any(func(other: Dictionary) -> bool: return other["flat"].distance_to(hit) < 9.0)
			if not near:
				made["bridges"].append({"flat": hit, "way": way, "long": (float(stream["wide"]) + LIP * 2.0) / slant + 3.0, "stream": index})


# ───────────────────────── 이웃 마을 ─────────────────────────

## 집마다 딸린 작은 집 하나씩, 그리고 멀리 떨어진 작은 마을 몇 곳
static func _settle(made: Dictionary, here: Dictionary, random: RandomNumberGenerator, hamlets: int) -> void:
	for home: Vector2 in here["homes"]:
		for _try: int in range(60):
			var flat: Vector2 = home + Vector2.from_angle(random.randf() * TAU) * random.randf_range(15.0, 21.0)
			if _room_for_house(flat, made, here, 6.0, home):
				made["cottages"].append({"flat": flat, "door": -flat.normalized(), "size": random.randf_range(1.8, 2.2)})
				break
	var sea: float = here["sea"]
	var tries := 0
	var made_hamlets := 0
	while made_hamlets < hamlets and tries < 900:
		tries += 1
		var middle := Vector2.from_angle(random.randf() * TAU) * (random.randf_range(120.0, sea - 40.0) if sea > 0.0 else random.randf_range(130.0, 430.0 * _radius / USUAL))
		if middle.length() > 480.0 * _radius / USUAL or not _room_for_house(middle, made, here, 22.0, Vector2.INF):
			continue
		made_hamlets += 1
		var turn := random.randf() * TAU
		var many := random.randi_range(3, 4)
		for index: int in range(many):
			var way := turn + TAU * (index + random.randf_range(-0.12, 0.12)) / many
			var at := _beside(middle, way, random.randf_range(11.5, 14.0))
			made["cottages"].append({"flat": at, "door": middle - at, "size": random.randf_range(2.1, 2.7)})


## 둥근 땅에서 middle 로부터 way 쪽으로 long m 떨어진 자리
static func _beside(middle: Vector2, way: float, long: float) -> Vector2:
	var up := normal(middle)
	var out := (Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT)
	out = (out - up * out.dot(up)).normalized().rotated(up, way)
	var at := (up * cos(long / _radius) + out * sin(long / _radius)).normalized()
	var side := Vector2(at.x, at.z)
	return side.normalized() * acos(clampf(at.y, -1.0, 1.0)) * _radius


static func _room_for_house(flat: Vector2, made: Dictionary, here: Dictionary, room: float, own: Vector2) -> bool:
	if flat.length() < 34.0 or _off_trail(flat, here["ends"]) < room + 3.0:
		return false
	if here["sea"] > 0.0 and flat.length() > float(here["sea"]) - 26.0:
		return false
	for home: Vector2 in here["homes"]:
		if home != own and gap(flat, home) < room + 12.0:
			return false
	for pile: Vector2 in here["piles"]:
		if gap(flat, pile) < room + 8.0:
			return false
	for thing: Vector2 in here["things"]:
		if gap(flat, thing) < room + 3.0:
			return false
	if here["landmark"] != Vector2.INF and gap(flat, here["landmark"]) < room + 14.0:
		return false
	for hill: Dictionary in made["hills"]:
		if gap(flat, hill["flat"]) < room + float(hill["radius"]) * 0.92:
			return false
	for stream: Dictionary in made["streams"]:
		if not stream["lake"].is_empty() and gap(flat, stream["lake"]["flat"]) < room + float(stream["lake"]["radius"]) + LIP + 2.0:
			return false
		for point: Vector2 in stream["points"]:
			if gap(flat, point) < room + float(stream["wide"]) * 0.5 + LIP + 1.0:
				return false
	for other: Dictionary in made["cottages"]:
		if gap(flat, other["flat"]) < room + 7.0:
			return false
	return true


## 산기슭에 바짝 붙은 칸도 막는다. 거기 지은 시설은 비탈에 반쯤 파묻힌다. 광물 더미는 늘 이보다 멀리 있다.
## 돌림판이나 문의 자리가 옮겨지지 않도록 그것들을 다 고른 다음에 부른다.
static func _close_feet(made: Dictionary) -> void:
	for number: int in range(GRID * GRID):
		if made["stands"]["cells"].has(number):
			continue
		var flat := _center(number % GRID, int(number / float(GRID)))
		for hill: Dictionary in made["hills"]:
			if gap(flat, hill["flat"]) < float(hill["radius"]) + FOOT_ROOM:
				made["cells"][number] = true
				break


static func _cells(made: Dictionary) -> Dictionary:
	var closed := {}
	for number: int in range(GRID * GRID):
		var flat := _center(number % GRID, int(number / float(GRID)))
		var taken := false
		for hill: Dictionary in made["hills"]:
			taken = taken or gap(flat, hill["flat"]) < float(hill["radius"]) * 0.86 + 6.0
		for house: Dictionary in made["cottages"]:
			taken = taken or gap(flat, house["flat"]) < 13.0
		for stream: Dictionary in made["streams"]:
			if taken:
				break
			if not stream["lake"].is_empty():
				taken = taken or gap(flat, stream["lake"]["flat"]) < float(stream["lake"]["radius"]) + 10.0
			for point: Vector2 in stream["points"]:
				if flat.distance_to(point) < float(stream["wide"]) * 0.5 + 9.0:
					taken = true
					break
		if taken:
			closed[number] = true
	return closed
