extends Node3D
## 꼬마 행성 하나의 무대: 땅, 물, 하늘, 해, 집, 상징물, 풀과 돌. 놀이 규칙은 모른다.
## 첫 화면(title_view)과 행성 표면(surface_view)이 함께 쓴다.
## 해는 우주에 고정되어 있어서, 걸어서 행성을 돌면 저녁이 오고 밤이 된다.

const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Terrain := preload("res://src/colony/terrain_generator.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const Laid := preload("res://scenes/surface/laid.gd")
const Looks := preload("res://scenes/surface/world_looks.gd")
const Exo := preload("res://src/catalog/exo_catalog.gd")
const Own := preload("res://src/content/own_world.gd")
const Clay := preload("res://scenes/common/clay.gd")
const Footprint := preload("res://scenes/common/footprint.gd")
const StarField := preload("res://scenes/common/star_field.gd")
const Cosmos := preload("res://src/catalog/cosmos.gd")
const BodyStyle := preload("res://scenes/space/body_style.gd")
const SeeThrough := preload("res://scenes/surface/see_through.gd")
const LandingPad := preload("res://scenes/surface/landing_pad.gd")
const LostRack := preload("res://scenes/surface/lost_rack.gd")
const Stargate := preload("res://scenes/surface/stargate.gd")
const Cover := preload("res://scenes/surface/ground_cover.gd")
const Scenery := preload("res://src/colony/scenery.gd")
const SceneryView := preload("res://scenes/surface/scenery_view.gd")
const NoiseTable := preload("res://scenes/common/noise_table.gd")
const GroundInk := preload("res://scenes/surface/shaders/ground.gdshaderinc")
const WaterShader := preload("res://scenes/surface/shaders/water.gdshader")
const DomeShader := preload("res://scenes/common/shaders/dome.gdshader")
const GalaxyShader := preload("res://scenes/common/shaders/galaxy.gdshader")
const RingPlainShader := preload("res://scenes/surface/shaders/ringplain.gdshader")
const Settings := preload("res://src/ui/settings.gd")
const Finish := preload("res://src/ui/finish.gd")

const RESOLUTION := 128
const SIZE := 512.0
const HALF := 256.0
const CELL := 16.0
const GRID := 32
const MESH := [126, 252]         ## 땅 그물의 고리와 칸. 숨은 행성은 두 배 넓어서 더 잘게 나눈다
const MESH_WIDE := [186, 372]
## 땅은 고리 스물한 줄씩 여섯 띠로, 띠마다 이만큼씩 나눠 그린다. 화면에 안 드는 조각은 그리지 않는다
const PATCHES: Array = [4, 6, 12, 12, 6, 4]
const HOUSE_SCALE := 3.0
const LANDMARK_SCALE := 3.15
const WHEEL_SCALE := 2.5
const MAT_SCALE := 2.7
const FIRM := 0.85              ## 다진 자리에서 아주 평평한 몫
const BANK_EDGE := 2.5          ## 물가에서 이만큼 떨어지면 다진 자리가 온전히 평평하다(m)
const PILE_FLOOR := 7.6         ## 광물 더미 밑을 다지는 반지름(m). 그 위에 서는 채굴기까지 받친다
const STEEP_BESIDE := 0.6       ## 물건 곁의 땅이 밑동보다 이만큼 높으면 비탈로 본다(m)
const FACE_HIGH := 5.0          ## 걷는 이의 얼굴 높이(m)
const DOORSTEP := 0.5           ## 집은 이보다 깊이 내려앉히지 않는다(문이 묻히지 않게, m)
const LIP_REACH := 1.4          ## 강 가장자리에서 이만큼까지는 얕은 여울이다
const STEP_OUT := 13.0          ## 로켓에서 내려서는 자리(착륙장 한가운데에서 옆으로, m)
const LANDING_CLEAR := 17.0     ## 네 사람이 내리도록 바위와 나무를 비우는 반지름(m)
const SKY_REACH := 6000.0
const STAR_REACH := 7000.0
const HOST_REACH := 4200.0
const NEIGHBOURS := 5
const CLEAR_NIGHT: Array = [Color("#070c18"), Color("#1a2236")]

var id := ""
var look: Dictionary = {}
var sun_way := Vector3.UP
var homes: Array = []          ## [{flat, door(단위 벡터), node}] 이웃 순서대로
var landmark := Vector2.INF    ## 상징물의 평면 좌표
var landmark_radius := 0.0
var symbol: Node3D             ## 상징물 모형
var pad: Node3D                ## 착륙장. 도장에 이 세계의 이름이 쓰여 있다
var wheel := Vector2.INF       ## 행성 돌림판을 세울 자리
var wheel_at := Transform3D.IDENTITY
var gate := Vector2.INF        ## 별문의 짝문이 선 자리. 부치지 않았으면 INF
var gate_at := Transform3D.IDENTITY
var mat := Vector2.INF         ## 놀이 보따리를 펴 둔 자리
var mat_at := Transform3D.IDENTITY
var road_door := Vector2.INF   ## 별길 문을 세울 자리
var rack := Vector2.INF        ## 주소가 지워진 편지를 모으는 분류대의 자리. 지구 우체국 옆에만 있다
var rack_at := Transform3D.IDENTITY
const RACK_FRONT := -6.0        ## 분류대 앞에 다가가 서는 자리(m)
var road_way := Vector2(0, -1) ## 문을 지나 봉투 계단이 뻗는 쪽
var scenery: Node3D               ## 산과 강(scenery_view)
var cottages: Array = []         ## 딸린 집과 먼 마을 [{flat, door, size}]
var clear_spots: Array = []    ## [{flat, radius, small}] 걸어 들어갈 수 없는 곳. small 은 치워도 되는 작은 것
var sky_notes: Array = []      ## 하늘 천체 설명 [{name, degrees, grow}]
var level := -1000.0
var _cover: Dictionary = {}     ## 내 행성의 풀포기. 칸 → [[묶음, 번호, 자리, 길에 가려 숨겼는가]]
var laid: Node3D                ## 내 행성에 그은 선들(laid.gd). 길은 물 위로 발을 받치고 시내는 발을 적신다. 다른 행성에서는 null
var _shore := 0.0               ## 바다가 시작되는 거리. 0이면 look 에 적힌 대로
var _farthest := 0.0
var _ponds: Array = []          ## 마을 가까운 못 [{flat, radius, phase}]
var sky_turn := Basis.IDENTITY   ## 은하 좌표 → 이 하늘의 방향(별자리를 세우느라 돌리기 전)
var here_ly := Vector3.ZERO      ## 이 세계의 별이 있는 자리(광년, 은하 좌표). 태양계는 원점
var clear_sky := 0.0             ## 1 이면 구름과 안개를 걷어 낸 하늘(별 보기)
var bodies: Array = []           ## 하늘에 뜬 천체 [{node, way, degrees}]
var _soil: ShaderMaterial        ## 땅의 재질
var _lap_by: Object
var _huts: Array = []            ## 딸린 집 [{way, radius, item: _props 의 그 집, away}]. 길을 빌린 놀이가 잠깐 치운다(away)
var ring_up := Vector3.ZERO      ## 고리에 선 마을에서 고리 판의 위쪽. 다른 곳은 0

var _rings: int = MESH[0]
var _sectors: int = MESH[1]
var _raised := false             ## 산을 얹었는가
var _carved := false             ## 강을 팠는가
var _heights := PackedFloat32Array()
var _mask := PackedByteArray()
var _flats: Array = []         ## 평평하게 다진 자리 [{flat, way, radius, high}]
var _drawn := PackedFloat32Array()      ## 그려진 땅 그물의 높이(m). 고리마다 _sectors + 1 개
var _sky: Node3D
var _dome: ShaderMaterial
var _stars: ShaderMaterial
var _star_node: MeshInstance3D
var _discs: Array = []           ## 해의 동그라미와 번진 빛
var _environment: Environment
var _sun: DirectionalLight3D
var _sun2: DirectionalLight3D
var _fill: DirectionalLight3D
var _clouds: Node3D
var _motes: CPUParticles3D
var _batches: Array = []       ## [{node, way}] 지평선 너머면 감춘다
var _cell_items: Dictionary = {}     ## 칸 번호 → 그 칸에 심은 것들
var _props: Array = []               ## 심은 나무와 돌 {transform, flat, size, refs, foot, top, wide, clear, hides, gone}. refs: [[묶음, 번호, 제자리, 묶음을 그리는 노드], …]
var _fading: Array = []              ## 지금 비쳐 보이거나 비침이 걷히는 것들
var _part_wait := 0.0
var _spinners: Array = []            ## 상징물에서 도는 조각 [조각, 1초에 도는 각]
var _swayers: Array = []             ## 바람에 흔들리는 조각(방패연)
var _breathers: Array = []           ## 부풀었다 줄었다 하는 별 [공, 본디 모양, 폭]
var _time := 0.0
var _catalog: RefCounted
var _ephemeris: RefCounted


## setup: {catalog, ephemeris, jd}. land: {seed, version, deposits}
func build(world_id: String, setup: Dictionary, land: Dictionary) -> void:
	id = world_id
	PlanetMap.radius = Scenery.radius_of(world_id)
	var mesh: Array = MESH if PlanetMap.radius <= PlanetMap.USUAL else MESH_WIDE
	_rings = mesh[0]
	_sectors = mesh[1]
	look = Looks.of(world_id)
	_catalog = setup["catalog"]
	_ephemeris = setup["ephemeris"]
	var seed: int = int(land.get("seed", 1))
	var version: int = int(land.get("version", Terrain.GENERATOR_VERSION))
	var deposits: Array = land.get("deposits", [])
	sun_way = Looks.direction(look["sun"]["way"])
	_mask = Terrain.buildable_mask(id, seed, version)
	_read_heights(seed, version)
	_choose_places(seed, version, deposits)
	var plan_: Dictionary = Scenery.of(id, seed, version, _village(), deposits)
	_lay_scenery(plan_, deposits)
	if look.has("water") and int(look["water"].get("ponds", 0)) > 0:
		_dig_ponds(int(look["water"]["ponds"]), seed, version)
	_build_ground()
	scenery.build(height_at)
	_build_sky(float(setup.get("jd", 2461406.5)))
	_build_village()
	_find_wheel(plan_["stands"], deposits, land.get("buildings", []))
	if land.get("gate", false):
		_find_gate(plan_["stands"], deposits, land.get("buildings", []))
	_scatter(seed, deposits)
	if gate != Vector2.INF:
		make_room([{"flat": gate, "radius": 6.4}])
	_build_ambience()


# ───────────────────────── 땅 ─────────────────────────

func _read_heights(seed: int, version: int) -> void:
	var raw: PackedInt32Array = Terrain.height_grid(id, seed, version, RESOLUTION)
	var stride := RESOLUTION + 1
	var step := SIZE / RESOLUTION
	_heights.resize(stride * stride)
	for row: int in range(stride):
		for column: int in range(stride):
			var edge := minf(minf(column, RESOLUTION - column), minf(row, RESOLUTION - row)) * step
			var blend := smoothstep(0.0, 28.0, edge)
			_heights[row * stride + column] = raw[row * stride + column] * 0.01 * blend


## 집의 수. 외계행성 마을은 작다.
func _village() -> int:
	return 0 if id == Own.PLANET else (3 if Exo.has(id) else NEIGHBOURS)


func _choose_places(seed: int, version: int, deposits: Array) -> void:
	_flats = []
	_flatten(Vector2.ZERO, 13.0, 0.0)
	var spot: Vector2i = Terrain.landmark_spot(id, seed, version, _village(), deposits)
	if spot.x >= 0:
		landmark = PlanetMap.cell_center(spot.x, spot.y) + Vector2(CELL, CELL) * 0.5
		_flatten(landmark, _firm(str(look["landmark"]), LANDMARK_SCALE, 14.0), maxf(_ground_height(landmark.x, landmark.y), -1.0))
	for home: Vector2i in Terrain.native_spots(id, seed, version, _village(), deposits):
		var at := PlanetMap.cell_center(home.x, home.y)
		homes.append({"flat": at, "door": -at.normalized(), "node": null})
		_farthest = maxf(_farthest, at.length())
		_flatten(at, _firm(str(look["house"]), HOUSE_SCALE, 8.0), maxf(_ground_height(at.x, at.y), -1.6))
	if look.has("water") and int(look["water"].get("ponds", 0)) > 0:
		# 바다가 집으로 가는 길을 끊지 않게, 가장 먼 집 너머에서 시작한다.
		_shore = maxf(float(look["water"]["start"]), _farthest + 40.0)


## 산을 솟게 하고 강길을 판다. 강물의 높이는 산까지 얹은 땅에서 정한다.
func _lay_scenery(plan: Dictionary, deposits: Array) -> void:
	scenery = SceneryView.new()
	scenery.setup(id, plan, look)
	add_child(scenery)
	for hill: Dictionary in scenery.hills:
		hill["foot"] = _ground_height(hill["flat"].x, hill["flat"].y)
	_raised = true
	cottages = plan["cottages"]
	for house: Dictionary in cottages:
		var at: Vector2 = house["flat"]
		_flatten(at, _firm(str(look["house"]), float(house["size"]), float(house["size"]) * 2.4), _ground_height(at.x, at.y))
	if id == Own.PLANET:                  # 오르골과 햇빛 모으개는 밑이 넓어서, 비탈이면 한쪽이 뜬다
		for name_: String in ["wheel", "road"]:
			var at: Vector2 = plan["stands"].get(name_, Vector2.INF)
			if at != Vector2.INF:
				_flatten(at, 7.0, _ground_height(at.x, at.y))
	scenery.settle(func(x: float, z: float) -> float: return height_at(x, z), float(look["water"]["level"]) if look.has("water") else -1000.0)
	for deposit: Dictionary in deposits:  # 광물 더미가 비탈에 파묻히지 않게 밑을 조금 다진다. 물가에 바짝 붙은 것은 다지면 턱이 져서 그대로 둔다
		var at := PlanetMap.cell_center(int(deposit["grid_x"]), int(deposit["grid_y"]))
		var stream: Dictionary = scenery.nearest(PlanetMap.normal_at(at.x, at.y))
		var floor_ := PILE_FLOOR if stream.is_empty() else minf(PILE_FLOOR, float(stream["off"]) - float(stream["half"]) - Scenery.LIP)
		if floor_ > PILE_FLOOR * 0.6:
			_flatten(at, floor_, _ground_height(at.x, at.y))
	_carved = true
	scenery.rest_bridges(func(x: float, z: float) -> float: return height_at(x, z))


## 마을 가까이에 파 두는 못. 길과 집, 숨은 물건이 있는 자리는 비켜 간다.
func _dig_ponds(count: int, seed: int, version: int) -> void:
	level = float(look["water"]["level"])
	var random := RandomNumberGenerator.new()
	random.seed = Terrain.hash_string(id) ^ seed
	var keep: Array = []
	for spot: Vector2i in Terrain.treasure_spots(id, seed, version, 5, 60, int(float(look["water"]["start"])) - 30):
		keep.append(Vector2.from_angle(deg_to_rad(spot.y * 0.1)) * float(spot.x))
	var ends: Array = homes.map(func(home: Dictionary) -> Vector2: return home["flat"])
	if landmark != Vector2.INF:
		ends.append(landmark)
	var front := landmark.angle() if landmark != Vector2.INF else 0.0
	var tries := 0
	while _ponds.size() < count and tries < 900:
		tries += 1
		var wide := random.randf_range(13.0, 25.0)
		# 처음 둘은 내리자마자 보이게 앞쪽 양옆에 둔다.
		var seen := _ponds.size() < 2 and tries < 400
		var turn := front + (random.randf_range(0.3, 1.5) * (1.0 if _ponds.is_empty() else -1.0) if seen else random.randf() * TAU)
		var flat := Vector2.from_angle(turn) * (random.randf_range(36.0, 66.0) if seen else random.randf_range(44.0, 128.0))
		var free := flat.length() > wide + 17.0
		for end: Vector2 in ends:
			free = free and flat.distance_to(end) > wide + 15.0 \
					and flat.distance_to(Geometry2D.get_closest_point_to_segment(flat, Vector2.ZERO, end)) > wide + 6.0
		for spot: Vector2 in keep:
			free = free and flat.distance_to(spot) > wide + 5.0
		for other: Dictionary in _ponds:
			free = free and flat.distance_to(other["flat"]) > wide + float(other["radius"]) + 6.0
		free = free and open_at(flat, wide + 9.0) and cottages.all(func(house: Dictionary) -> bool: return flat.distance_to(house["flat"]) > wide + 9.0)
		if free:
			_ponds.append({"flat": flat, "radius": wide, "phase": random.randf() * TAU})


## 화면용 높이(m).
## 땅을 그린 다음에는 그려진 그물의 높이를 준다. 그래야 발과 밑동이 눈에 보이는 땅에 꼭 닿는다.
func height_at(x: float, z: float) -> float:
	if not _drawn.is_empty():
		return _drawn_height(x, z)
	var high := _ground_height(x, z)
	var way := PlanetMap.normal_at(x, z)
	# 다진 자리가 가까이 붙어 있으면 가까운 쪽을 더 많이 따른다. 한쪽의 비탈이 옆 집터를 허물지 않는다
	var most := 0.0
	var sum := 0.0
	var heights := 0.0
	for spot: Dictionary in _flats:
		var radius: float = spot["radius"]
		var away := PlanetMap.radius * way.distance_to(spot["way"])
		if away < radius * 1.7:
			var hold := 1.0 - smoothstep(radius * FIRM, radius * 1.7, away)
			var weight := hold / (1.0001 - hold)
			most = maxf(most, hold)
			sum += weight
			heights += weight * float(spot["high"])
	# 강을 먼저 파고 그 위에 다진다. 산에서 내려온 강의 높은 둑이 집터를 덮지 않게. 물과 물가는 그대로 둔다
	if _carved:
		var stream: Dictionary = scenery.nearest(way)
		if not stream.is_empty():
			high = scenery.carve(way, high, stream)
			most *= smoothstep(Scenery.LIP, Scenery.LIP + BANK_EDGE, float(stream["off"]) - float(stream["half"]))
	return lerpf(high, heights / sum, most) if sum > 0.0 else high


## 그려진 땅의 높이. 그물의 칸을 가르는 두 세모를 그대로 따른다.
func _drawn_height(x: float, z: float) -> float:
	var ring := minf(sqrt(x * x + z * z) / (PI * PlanetMap.radius) * _rings, _rings - 0.0001)
	var sector := fposmod(atan2(z, x) / TAU, 1.0) * _sectors
	var row := int(ring)
	var column := int(sector) % _sectors
	var down := ring - row
	var side := sector - int(sector)
	var a := row * (_sectors + 1) + column
	var c := a + _sectors + 2
	if down >= side:
		var b := a + _sectors + 1
		return _drawn[a] + down * (_drawn[b] - _drawn[a]) + side * (_drawn[c] - _drawn[b])
	return _drawn[a] + side * (_drawn[a + 1] - _drawn[a]) + down * (_drawn[c] - _drawn[a + 1])


## 땅에 다진 자리 하나. 거리는 구면에서 잰다(착륙장에서 먼 곳은 평면으로 펴면 옆으로 늘어난다).
func _flatten(flat: Vector2, radius: float, high: float) -> void:
	_flats.append({"flat": flat, "way": PlanetMap.normal_at(flat.x, flat.y), "radius": radius, "high": high})


## 모형의 밑동이 비탈에 걸리지 않게 다질 반지름. 다진 자리의 바깥쪽부터는 둘레의 땅으로 이어지므로 밑동보다 넉넉히 잡는다.
static func _firm(model: String, size: float, least: float) -> float:
	return maxf(least, Footprint.foot(model) * size / FIRM + 0.6)


## 발이 닿는 높이. 다리와 빙하 위, 강물에 잠긴 만큼까지 셈한다. over 가 거짓이면 울타리를 넘느라 뜬 몫은 뺀다
func foot_at(x: float, z: float, over: bool = true) -> float:
	var way := PlanetMap.normal_at(x, z)
	var flat := Vector2(x, z)
	var high: float = scenery.footing(way, flat, height_at(x, z))
	return high if laid == null else laid.foot(way, flat, high, over)


## 서 있는 이의 발밑 [위쪽(단위 벡터), 높이]. 비탈에서는 몸을 조금 눕히고, 산 쪽 발이 땅에 묻히지 않게 조금 든다.
func foothold(flat: Vector2) -> Array:
	const SPREAD := 1.4        # 두 발이 벌어진 만큼(m)
	const LEAN := 0.6
	const STEEPEST := 1.7
	var way := PlanetMap.normal_at(flat.x, flat.y)
	var high := foot_at(flat.x, flat.y)
	var low := high if laid == null else foot_at(flat.x, flat.y, false)
	if scenery.on_bridge(flat) > -500.0:
		return [way, high]
	var east := way.cross(Vector3.RIGHT if absf(way.x) < 0.9 else Vector3.UP).normalized()
	var sides: Array = [east, way.cross(east), -east, east.cross(way)]
	var rises: Array = []
	var slope := Vector3.ZERO
	for side: Vector3 in sides:
		var spot := PlanetMap.from_sphere((way + side * SPREAD / PlanetMap.radius).normalized())
		var rise := clampf(foot_at(spot.x, spot.y, false) - low, -STEEPEST, STEEPEST)
		rises.append(rise)
		slope += side * rise * LEAN / (2.0 * SPREAD)
	var most := 0.0
	for index: int in range(4):
		most = maxf(most, float(rises[index]) - slope.dot(sides[index]) * SPREAD)
	return [(way - slope).normalized(), high + most * 0.7]


## 산과 강에서 room m 넘게 떨어진 자리인가
func open_at(flat: Vector2, room: float) -> bool:
	return scenery.clear_of(PlanetMap.normal_at(flat.x, flat.y), room)


func _ground_height(x: float, z: float) -> float:
	var outside := maxf(maxf(absf(x) - HALF, absf(z) - HALF), 0.0)
	var high := 0.0
	# 먼 곳의 굴곡과 섬은 구면에서 잰다. 평면 좌표로 재면 행성 뒤쪽에서 가늘게 눌려 뾰족한 날이 솟는다.
	var round_ := PlanetMap.normal_at(x, z) * PlanetMap.radius if outside > 0.0 or look.has("water") else Vector3.ZERO
	if outside > 0.0 or _heights.is_empty():
		high = 2.4 * sin(round_.x * 0.040 + round_.y * 0.021) * cos(round_.z * 0.036) * clampf(outside / 40.0, 0.0, 1.0)
	else:
		var step := SIZE / RESOLUTION
		var column := (x + HALF) / step
		var row := (z + HALF) / step
		var c0 := clampi(int(column), 0, RESOLUTION - 1)
		var r0 := clampi(int(row), 0, RESOLUTION - 1)
		var stride := RESOLUTION + 1
		var top := lerpf(_heights[r0 * stride + c0], _heights[r0 * stride + c0 + 1], column - c0)
		var bottom := lerpf(_heights[(r0 + 1) * stride + c0], _heights[(r0 + 1) * stride + c0 + 1], column - c0)
		high = lerpf(top, bottom, row - r0)
	if look.has("water"):
		# 먼 쪽은 바다나 호수로 내려앉는다. 가장자리는 들쭉날쭉하게, 가운데에는 작은 섬들.
		var reach := sqrt(x * x + z * z)
		var turn := atan2(z, x)
		var start: float = (_shore if _shore > 0.0 else float(look["water"]["start"])) + sin(turn * 3.0 + 1.0) * 16.0 + sin(turn * 7.0) * 7.0
		var sink := smoothstep(start, start + 34.0, reach)
		var island := maxf(sin(round_.x * 0.052 + 2.0) * cos(round_.z * 0.047 + round_.y * 0.024 - 1.0) - 0.55, 0.0) * 26.0
		high = lerpf(high, -float(look["water"]["drop"]) + island, sink)
		for pond: Dictionary in _ponds:
			var off: Vector2 = Vector2(x, z) - pond["flat"]
			var edge := off.length() / float(pond["radius"])
			if edge < 1.6:
				edge /= 1.0 + 0.13 * sin(off.angle() * 3.0 + float(pond["phase"])) + 0.06 * sin(off.angle() * 5.0)
				high = lerpf(level - 3.4, maxf(high, level + 1.5), smoothstep(0.6, 1.25, edge)) if edge < 1.25 else high
	return high + scenery.lift(PlanetMap.normal_at(x, z)) if _raised else high


func point(x: float, z: float, lift: float = 0.0) -> Vector3:
	return PlanetMap.to_sphere(x, z, height_at(x, z) + lift)


## 마을 둘레에 판 못 [{flat, radius, …}]
func ponds() -> Array:
	return _ponds


## 바다가 시작되는 거리(m). 바다가 없으면 0
func shore() -> float:
	return (_shore if _shore > 0.0 else float(look["water"]["start"])) if look.has("water") else 0.0


## 물건을 두거나 자리를 펴면 안 되는 물(바다, 못, 강)
func is_wet(flat: Vector2) -> bool:
	return is_deep(flat) or not stream_at(flat).is_empty()


## 걸어 들어갈 수 없는 바다와 못. 강은 건널 수 있다.
func is_deep(flat: Vector2) -> bool:
	return is_sea(flat) and (laid == null or not laid.carries(PlanetMap.normal_at(flat.x, flat.y)))


## 길을 놓기 전의 바다와 못
func is_sea(flat: Vector2) -> bool:
	return look.has("water") and scenery.footing(PlanetMap.normal_at(flat.x, flat.y), flat, height_at(flat.x, flat.y)) < level + 0.35 and not (flat.length() < shore() and scenery.by_stream(PlanetMap.normal_at(flat.x, flat.y), LIP_REACH))


## 그 자리가 물속이거나 집·바위에 묻혀 있으면, 걸어가 닿을 수 있는 가장 가까운 자리로 옮긴다.
func dry_near(flat: Vector2) -> Vector2:
	for ring: int in range(0, 30):
		for turn: int in range(maxi(ring * 5, 1)):
			var spot := flat + Vector2.from_angle(TAU * turn / maxf(ring * 5.0, 1.0) + ring) * ring * 3.0
			if not is_wet(spot) and clear_spots.all(func(wall: Dictionary) -> bool: return gap(spot, wall["flat"]) > float(wall["radius"]) + 2.5):
				return spot
	return flat


## 발밑의 강 이름("water", "lava" …). 강이 아니면 ""
func stream_at(flat: Vector2) -> String:
	var way := PlanetMap.normal_at(flat.x, flat.y)
	var kind: String = scenery.liquid(way, flat)
	if laid == null:
		return kind
	if not kind.is_empty():
		return "" if laid.carries(way) else kind
	return laid.brook_at(way)


## 물체를 평면 좌표에 세운다. toward: 바라볼 방향(평면), 없으면 spin 만큼 돌린다.
func place(node: Node3D, flat: Vector2, lift: float = 0.0, toward: Vector2 = Vector2.ZERO, spin: float = 0.0, size: float = 1.0) -> void:
	node.transform = stand(flat, lift, toward, spin, size)


func stand(flat: Vector2, lift: float = 0.0, toward: Vector2 = Vector2.ZERO, spin: float = 0.0, size: float = 1.0) -> Transform3D:
	var normal := PlanetMap.normal_at(flat.x, flat.y)
	var ahead := Vector3.FORWARD
	if toward != Vector2.ZERO:
		ahead = PlanetMap.to_sphere(flat.x + toward.x, flat.y + toward.y) - PlanetMap.to_sphere(flat.x, flat.y)
	var basis := PlanetMap.basis_for(normal, ahead).rotated(normal, spin).scaled(Vector3.ONE * size)
	return Transform3D(basis, normal * (PlanetMap.radius + height_at(flat.x, flat.y) + lift))


## 모형을 땅에 앉힌다. 밑동 둘레의 땅을 여덟 곳 재서, 비탈이면 lean 만큼 기울이고 가장 낮은 쪽에 맞춰 내린다.
## 그래서 한쪽이 들뜨지 않는다. [놓을 자리, 높은 쪽이 땅에 묻히는 깊이(m)]
func seat(model: String, flat: Vector2, lean: float, toward: Vector2 = Vector2.ZERO, spin: float = 0.0, size: float = 1.0) -> Array:
	const AROUND := 8
	var way := PlanetMap.normal_at(flat.x, flat.y)
	var reach := Footprint.foot(model) * size
	var high := height_at(flat.x, flat.y)
	var east := way.cross(Vector3.RIGHT if absf(way.x) < 0.9 else Vector3.UP).normalized()
	var north := way.cross(east)
	var slope := Vector3.ZERO
	var sides: Array = []
	for index: int in range(AROUND):
		var side := east.rotated(way, TAU * index / AROUND)
		var spot := PlanetMap.from_sphere((way + side * reach / PlanetMap.radius).normalized())
		# 둥근 땅이라 옆으로 갈수록 처지는 만큼도 넣는다
		var rise := height_at(spot.x, spot.y) - high - reach * reach / (2.0 * PlanetMap.radius)
		sides.append([side, rise])
		slope += side * rise * 2.0 / (AROUND * maxf(reach, 0.01))
	slope *= lean
	var lowest := 0.0
	var highest := 0.0
	for one: Array in sides:
		var off: float = float(one[1]) - slope.dot(one[0]) * reach
		lowest = minf(lowest, off)
		highest = maxf(highest, off)
	if lean <= 0.0:
		lowest = maxf(lowest, -DOORSTEP)
	var stood := stand(flat, lowest, toward, spin, size)
	var up := (way - slope).normalized()
	if up.angle_to(way) > 0.001:
		stood.basis = Basis(Quaternion(way, up)) * stood.basis
	return [stood, highest - lowest]


## 풀포기나 조약돌처럼 작은 것을 비탈에 붙여 깐다.
func _lay(flat: Vector2, spin: float, size: float) -> Transform3D:
	const NEAR := 0.8
	var way := PlanetMap.normal_at(flat.x, flat.y)
	var high := height_at(flat.x, flat.y)
	var up := way
	for side: Vector3 in [way.cross(Vector3.RIGHT if absf(way.x) < 0.9 else Vector3.UP).normalized(), way.cross(way.cross(Vector3.RIGHT if absf(way.x) < 0.9 else Vector3.UP)).normalized()]:
		var spot := PlanetMap.from_sphere((way + side * NEAR / PlanetMap.radius).normalized())
		up -= side * (height_at(spot.x, spot.y) - high) / NEAR
	up = up.normalized()
	return Transform3D(PlanetMap.basis_for(up).rotated(up, spin).scaled(Vector3.ONE * size), way * (PlanetMap.radius + high - 0.05))


## 두 자리 사이의 거리(m). 구면에서 잰다.
static func gap(one: Vector2, other: Vector2) -> float:
	return PlanetMap.radius * PlanetMap.normal_at(one.x, one.y).angle_to(PlanetMap.normal_at(other.x, other.y))


## 집, 상징물, 큰 나무와 바위만. 놀이 무대가 자리를 고를 때 본다.
func big_spots() -> Array:
	return walls().filter(func(spot: Dictionary) -> bool: return not spot.get("small", false))


## 지금 지나갈 수 없는 자리. 시설이나 놀이 자리를 만드느라 치운 나무와 바위는 막지 않는다.
func walls() -> Array:
	return clear_spots.filter(func(spot: Dictionary) -> bool: return not (spot.get("item", {}) as Dictionary).get("gone", false))


## 세워 둔 모형을 지나갈 수 없게 막는다. small 은 놀이 무대가 자리를 고를 때 따지지 않아도 되는 것
## 비탈에 선 물건은 위쪽에서 다가온 얼굴이 더 높은 데서 만난다. 그만큼 높은 몸통까지 막고, 비탈 쪽으로 조금 더 비운다.
func _block(model: String, at: Transform3D, size: float, small: bool = false, item: Dictionary = {}) -> void:
	var bare := Transform3D(at.basis.orthonormalized(), at.origin)
	var circles := Footprint.circles(model, size)
	var middle := PlanetMap.from_sphere(at.origin)
	var reach := 0.0
	for circle: Array in circles:
		reach = maxf(reach, (circle[0] as Vector2).length() + float(circle[1]) + Footprint.FEET)
	var uphill := Vector2.ZERO
	var rise := 0.0
	for step: int in range(8):
		var way := Vector2.from_angle(TAU * step / 8.0)
		var high := height_at(middle.x + way.x * reach, middle.y + way.y * reach) + PlanetMap.radius - at.origin.length()
		if high > rise:
			rise = high
			uphill = way
	var more := 0.0
	if rise > STEEP_BESIDE:
		circles = Footprint.circles(model, size, Footprint.MOST, minf(rise, 4.0))
		more = minf(rise * 0.3, 1.0)               # 비탈에 선 이는 아래쪽으로 몸이 기운다
	var over := PlanetMap.from_sphere(at.origin + at.basis.y.normalized().slide(at.origin.normalized()) * FACE_HIGH) - middle      # 기울어 서면 얼굴 높이에서는 그만큼 옆으로 나와 있다
	if over.length() < 0.3:
		over = Vector2.ZERO
	for circle: Array in circles:
		var flat := PlanetMap.from_sphere(bare * Vector3(circle[0].x, 0.0, circle[0].y)) + uphill * more + over * 0.5
		clear_spots.append({"flat": flat, "way": PlanetMap.normal_at(flat.x, flat.y), "radius": float(circle[1]) + more + over.length() * 0.5, "small": small, "item": item})


func _build_ground() -> void:
	var stride := _sectors + 1
	var positions := PackedVector3Array()
	positions.resize((_rings + 1) * stride)
	var highs := PackedFloat32Array()
	highs.resize(positions.size())
	var high := height_at(0.0, 0.0)
	for ring: int in range(_rings + 1):
		var reach := PI * PlanetMap.radius * ring / _rings
		for sector: int in range(stride):
			var turn := TAU * (sector % _sectors) / _sectors
			var flat := Vector2(cos(turn), sin(turn)) * reach
			highs[ring * stride + sector] = height_at(flat.x, flat.y) if ring > 0 else high
			positions[ring * stride + sector] = PlanetMap.to_sphere(flat.x, flat.y, highs[ring * stride + sector])
	var normals := PackedVector3Array()
	normals.resize(positions.size())
	for ring: int in range(_rings + 1):
		for sector: int in range(stride):
			var index := ring * stride + sector
			var radial := positions[index].normalized()
			var normal := radial
			if ring > 0 and ring < _rings:
				var east := positions[ring * stride + (sector + 1) % _sectors] - positions[ring * stride + (sector + _sectors - 1) % _sectors]
				var south := positions[(ring + 1) * stride + sector] - positions[(ring - 1) * stride + sector]
				var crossed := east.cross(south)
				if crossed.length() > 0.0001:
					normal = crossed.normalized()
					if normal.dot(radial) < 0.0:
						normal = -normal
			normals[index] = normal
	var paint := ShaderMaterial.new()
	_soil = paint
	NoiseTable.fill(paint)
	var colors: Array = look["ground"]
	var kind := -1
	if not scenery.hills.is_empty():
		kind = {"volcano": 1, "shield": 1, "dome": 2, "mesa": 3, "fold": 4}.get(scenery.hills[0]["kind"], 0)
	paint.shader = ground_shader(int(colors[0]), int(look["trail"][0]), kind)
	for index: int in range(4):
		paint.set_shader_parameter("color_" + "abcd"[index], Color(str(colors[index + 1])))
	paint.set_shader_parameter("trail_color", Color(str(look["trail"][1])))
	paint.set_shader_parameter("radius", PlanetMap.radius)
	paint.set_shader_parameter("sun_way", sun_way)
	var trails: Array = []
	if landmark != Vector2.INF:
		paint.set_shader_parameter("symbol", PlanetMap.normal_at(landmark.x, landmark.y))
		trails.append(Vector4(landmark.normalized().x, landmark.normalized().y, landmark.length() - 10.0, 2.4))
	for home: Dictionary in homes:
		var flat: Vector2 = home["flat"]
		trails.append(Vector4(flat.normalized().x, flat.normalized().y, flat.length() - 5.0, 1.9))
	while trails.size() < 6:
		trails.append(Vector4.ZERO)
	paint.set_shader_parameter("trails", trails)
	if not scenery.hills.is_empty():
		var inks: Array = scenery.look["hill"]
		paint.set_shader_parameter("hill_count", scenery.hills.size())
		paint.set_shader_parameter("hills", scenery.hills.map(func(hill: Dictionary) -> Vector4: return Vector4(hill["way"].x, hill["way"].y, hill["way"].z, float(hill["radius"]) / PlanetMap.radius)))
		paint.set_shader_parameter("hill_turns", scenery.hills.map(func(hill: Dictionary) -> Vector4: return Vector4(hill["u"].x, hill["u"].y, hill["u"].z, hill["phase"])))
		paint.set_shader_parameter("hill_rock", Color(str(inks[0])))
		paint.set_shader_parameter("hill_cap", Color(str(inks[1])))
		paint.set_shader_parameter("cap_from", float(inks[2]))
	if look.has("water"):
		level = float(look["water"]["level"])
		paint.set_shader_parameter("level", level)
		var sea := MeshInstance3D.new()
		sea.name = "Water"
		var ball := SphereMesh.new()
		ball.radius = PlanetMap.radius + level
		ball.height = ball.radius * 2.0
		ball.radial_segments = 160
		ball.rings = 80
		sea.mesh = ball
		var wave := ShaderMaterial.new()
		wave.shader = WaterShader
		wave.set_shader_parameter("kind", int(look["water"]["kind"]))
		wave.set_shader_parameter("deep", Color(str(look["water"]["deep"])))
		wave.set_shader_parameter("light", Color(str(look["water"]["light"])))
		sea.material_override = wave
		sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sea)
	var ground := Node3D.new()
	ground.name = "Ground"
	add_child(ground)
	var tall := int(_rings / PATCHES.size())
	for band: int in range(PATCHES.size()):
		var wide := int(_sectors / PATCHES[band])
		for turn: int in range(PATCHES[band]):
			var patch := MeshInstance3D.new()
			patch.mesh = _patch(positions, normals, band * tall, tall, turn * wide, wide)
			patch.material_override = paint
			ground.add_child(patch)
	_drawn = highs


## 땅의 한 조각. 이웃한 조각과 맞닿는 줄의 자리와 방향이 똑같아서 이음매가 보이지 않는다.
func _patch(positions: PackedVector3Array, normals: PackedVector3Array, ring: int, tall: int, sector: int, wide: int) -> ArrayMesh:
	var spots := PackedVector3Array()
	var ways := PackedVector3Array()
	for row: int in range(tall + 1):
		var from := (ring + row) * (_sectors + 1) + sector
		spots.append_array(positions.slice(from, from + wide + 1))
		ways.append_array(normals.slice(from, from + wide + 1))
	var indices := PackedInt32Array()
	indices.resize(tall * wide * 6)
	var write := 0
	for row: int in range(tall):
		for column: int in range(wide):
			var a := row * (wide + 1) + column
			for step: int in [a, a + wide + 1, a + wide + 2, a, a + wide + 2, a + 1]:
				indices[write] = step
				write += 1
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = spots
	arrays[Mesh.ARRAY_NORMAL] = ways
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## 그려진 땅의 삼각형을 모두 이어 붙인 것(겹침을 잴 때 쓴다).
func ground_faces() -> PackedVector3Array:
	var out := PackedVector3Array()
	for patch: MeshInstance3D in get_node("Ground").get_children():
		out.append_array(patch.mesh.get_faces())
	return out


# ───────────────────────── 하늘 ─────────────────────────

func _build_sky(jd: float) -> void:
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_COLOR
	_environment.background_color = Color.BLACK
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	Finish.glow(_environment)
	_environment.glow_intensity = 0.5
	_environment.glow_bloom = 0.0
	_environment.glow_hdr_threshold = 1.15
	var world := WorldEnvironment.new()
	world.environment = _environment
	add_child(world)

	_sun = DirectionalLight3D.new()
	_sun.light_color = Color(str(look["sun"]["color"]))
	_sun.light_energy = float(look["sun"]["energy"])
	_sun.shadow_enabled = true
	Finish.shade(_sun, 420.0)
	_sun.directional_shadow_split_1 = 0.22
	_sun.shadow_blur = 1.4
	# 해가 낮은 곳에서는 비스듬한 빛 때문에 땅에 줄무늬가 생기므로 그림자를 더 띄운다.
	_sun.shadow_normal_bias = lerpf(5.0, 1.6, clampf(sun_way.y * 1.8, 0.0, 1.0))
	_sun.shadow_bias = lerpf(0.22, 0.08, clampf(sun_way.y * 1.8, 0.0, 1.0))
	add_child(_sun)
	_sun.basis = _facing(-sun_way)
	if look.has("sun2"):
		_sun2 = DirectionalLight3D.new()
		_sun2.light_color = Color(str(look["sun2"]["color"]))
		_sun2.light_energy = float(look["sun2"]["energy"])
		_sun2.shadow_enabled = true
		Finish.shade(_sun2, 300.0)
		_sun2.shadow_blur = 1.4
		add_child(_sun2)
		_sun2.basis = _facing(-Looks.direction(look["sun2"]["way"]))
	_fill = DirectionalLight3D.new()
	_fill.light_energy = 0.16
	_fill.light_color = Color(str(look["ambient"][0]))
	add_child(_fill)

	_sky = Node3D.new()
	_sky.name = "Sky"
	add_child(_sky)
	var dome := MeshInstance3D.new()
	var shell := SphereMesh.new()
	shell.radius = 7600.0
	shell.height = 15200.0
	shell.radial_segments = 48
	shell.rings = 24
	dome.mesh = shell
	_dome = ShaderMaterial.new()
	_dome.shader = DomeShader
	_dome.render_priority = -120
	dome.material_override = _dome
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sky.add_child(dome)
	# 은하 좌표를 화면에 눕히는 방향: 은하 중심이 앞쪽 하늘에 비스듬히 걸리게 한다.
	sky_turn = Basis.from_euler(Vector3(0.62, -0.5, 0.95)) * Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))
	_dome.set_shader_parameter("sun", sun_way)
	_dome.set_shader_parameter("height", float(look.get("air_height", 1.0)))
	_dome.set_shader_parameter("curtain", float(look.get("curtain", 0.0)))
	_dome.set_shader_parameter("dusk", Color(str(look.get("dusk", "#000000"))))
	var root_id: String = _catalog.system_of(id)
	if root_id == "andromeda":
		_dome.set_shader_parameter("band", 0.35)
		_dome.set_shader_parameter("dust", 2.6)
	else:
		if root_id != "sol":
			here_ly = Cosmos.from_ecliptic(_ephemeris.star_position_ly(root_id))
		_star_node = StarField.create(here_ly, sky_turn, STAR_REACH, {"faint": 6.2})
		_stars = _star_node.material_override
		_sky.add_child(_star_node)
	turn_stars(Basis.IDENTITY)
	_add_disc("sun", sun_way)
	if look.has("sun2"):
		_add_disc("sun2", Looks.direction(look["sun2"]["way"]))
	for mate: Dictionary in look.get("mates", []):
		_add_mate(mate)
	if look.has("host"):
		_add_host(look["host"])
	for entry: Array in look.get("sky", []):
		_add_body(str(entry[0]), Looks.direction(entry[1]), float(entry[2]), jd)


## 별과 은하수를 통째로 돌린다. 별자리를 보기 좋게 세울 때 쓴다.
func turn_stars(basis_: Basis) -> void:
	if _star_node != null:
		_star_node.basis = basis_
	_dome.set_shader_parameter("band_axis", basis_ * sky_turn * Vector3(0, 0, 1))
	_dome.set_shader_parameter("band_center", basis_ * sky_turn * Vector3(1, 0, 0))


## 하늘에 매다는 것(별자리 선)의 부모. 카메라를 따라다닌다.
func sky_root() -> Node3D:
	return _sky


func show_suns(shown: bool) -> void:
	for node: Node3D in _discs:
		node.visible = shown


## 공기에 떠다니는 티끌. 별을 볼 때는 별과 헷갈리지 않게 끈다.
func show_motes(shown: bool) -> void:
	_motes.visible = shown


func show_clouds(shown: bool) -> void:
	if _clouds != null:
		_clouds.visible = shown


## 빛이 way 쪽으로 나아가는 방향 기저.
static func _facing(way: Vector3) -> Basis:
	return Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT)


## 별빛의 주인: 태양계면 해, 다른 계면 그 별. 실제 각크기 × grow.
func _add_disc(key: String, way: Vector3) -> void:
	var setting: Dictionary = look[key]
	var root_id: String = _catalog.system_of(id)
	var star_id := root_id if key == "sun" else str(setting.get("body", "kepler16.star-b"))
	var degrees := 0.0
	var radius: Variant = _catalog.get_body(star_id).get("radius_km") if _catalog.has_body(star_id) else null
	var distance := _star_distance()
	if radius != null and distance > 0.0:
		degrees = rad_to_deg(2.0 * asin(clampf(float(radius) / distance, 0.0, 1.0)))
	var grow: float = setting["grow"]
	var shown := maxf(degrees * grow, 0.35)
	if degrees > 0.0:
		sky_notes.append({"name": _catalog.short_name(star_id), "degrees": degrees, "grow": grow})
	else:
		shown = float(setting.get("size", shown))
	if float(look["air"]) >= 1.35:
		# 두꺼운 구름 너머의 해는 동그라미가 아니라 번진 빛으로만 보인다.
		var haze := BodyStyle.glow_quad(SKY_REACH * 1.5, Color(str(setting["color"])), 0.32, 1.7)
		haze.position = way * SKY_REACH
		_sky.add_child(haze)
		_discs.append(haze)
		return
	var ball := MeshInstance3D.new()
	var shape := SphereMesh.new()
	shape.radius = SKY_REACH * sin(deg_to_rad(shown * 0.5))
	shape.height = shape.radius * 2.0
	ball.mesh = shape
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color(str(setting.get("disc", setting["color"]))) * 1.9
	ball.material_override = paint
	ball.position = way * SKY_REACH
	if setting.has("face"):
		_paint_face(ball, setting, way)
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sky.add_child(ball)
	var huge := shown > 12.0
	var halo := BodyStyle.glow_quad(shape.radius * 4.4 if huge else maxf(shape.radius * 9.0, SKY_REACH * 0.16), Color(str(setting["color"])), 2.2 if huge else 0.85, 3.0)
	# 하늘을 채우는 큰 별은 빛을 뒤에 두어 얼굴이 씻기지 않게 한다.
	halo.position = way * (SKY_REACH + shape.radius * (1.0 if huge else -1.3))
	_sky.add_child(halo)
	_discs.append_array([ball, halo])
	if setting.get("face", {}).has("breath"):
		_breathers.append([ball, ball.basis, float(setting["face"]["breath"])])


## 별의 얼굴: face {flat 옆으로 납작한 정도, tilt 기울기(도), waist 어두운 허리, boil 거품, spots 얼룩, cool 차가운 데의 색, energy, breath 숨 쉬는 폭}
func _paint_face(ball: MeshInstance3D, setting: Dictionary, way: Vector3) -> void:
	var face: Dictionary = setting["face"]
	ball.material_override = BodyStyle.face_material(setting)
	var top := (Vector3.UP - way * way.y).normalized().rotated(way, deg_to_rad(float(face.get("tilt", 0.0))))
	ball.basis = Basis(top.cross(-way).normalized(), top, -way) * Basis.from_scale(Vector3(1.0, float(face.get("flat", 1.0)), 1.0))


## 함께 있는 다른 별. 너무 멀어 동그라미로 보이지 않으므로 밝은 점과 번진 빛으로만 그린다.
func _add_mate(mate: Dictionary) -> void:
	var way := Looks.direction(mate["way"])
	var tint := Color(str(mate["color"]))
	var ball := MeshInstance3D.new()
	var shape := SphereMesh.new()
	shape.radius = SKY_REACH * sin(deg_to_rad(float(mate["size"]) * 0.5))
	shape.height = shape.radius * 2.0
	ball.mesh = shape
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = tint * 2.2
	ball.material_override = paint
	ball.position = way * SKY_REACH
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sky.add_child(ball)
	var halo := BodyStyle.glow_quad(shape.radius * 26.0, tint, 0.8, 3.4)
	halo.position = way * (SKY_REACH - shape.radius * 2.0)
	_sky.add_child(halo)
	_discs.append_array([ball, halo])


## 이 세계에서 별(해)까지의 거리(km). 위성은 모행성의 궤도 반지름을 쓴다.
func _star_distance() -> float:
	var body: Dictionary = _catalog.get_body(id)
	while body.get("parent_id") != null:
		var parent: Dictionary = _catalog.get_body(body["parent_id"])
		if parent.get("parent_id") == null:
			return float(body["orbit_radius_km"]) if body.get("orbit_radius_km") != null else 0.0
		body = parent
	return 0.0


func _add_body(body_id: String, way: Vector3, grow: float, _jd: float) -> void:
	if body_id == "milkyway":
		_add_galaxy(way, grow)
		return
	var body: Dictionary = _catalog.get_body(body_id)
	var own: Dictionary = _catalog.get_body(id)
	var distance := 0.0
	if body_id == own.get("parent_id"):
		distance = float(own["orbit_radius_km"])
	elif body.get("parent_id") == id:
		distance = float(body["orbit_radius_km"])
	else:
		# 같은 별(행성)을 도는 형제는 가장 가까워졌을 때를 쓴다.
		distance = absf(float(body["orbit_radius_km"]) - float(own["orbit_radius_km"]))
	if distance <= 0.0 or body.get("radius_km") == null:
		return
	var degrees := rad_to_deg(2.0 * asin(clampf(float(body["radius_km"]) / distance, 0.0, 1.0)))
	sky_notes.append({"name": _catalog.short_name(body_id), "degrees": degrees, "grow": grow})
	var ball := MeshInstance3D.new()
	var shape := SphereMesh.new()
	shape.radius = SKY_REACH * 0.9 * sin(deg_to_rad(minf(degrees * grow, 60.0) * 0.5))
	shape.height = shape.radius * 2.0
	shape.radial_segments = 96
	shape.rings = 48
	ball.mesh = shape
	var paint: ShaderMaterial = BodyStyle.planet_material(body_id)
	ball.position = way * SKY_REACH * 0.9
	paint.set_shader_parameter("sun_position", sun_way * SKY_REACH * 40.0)
	paint.set_shader_parameter("ambient", 0.10)
	ball.material_override = paint
	ball.rotation_degrees = Vector3(14.0, 0.0, float(BodyStyle.style(body_id).get("tilt", 0.0)))
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sky.add_child(ball)
	bodies.append({"node": ball, "way": way, "degrees": minf(degrees * grow, 60.0)})
	var ring_color: Variant = BodyStyle.style(body_id).get("ring")
	if ring_color != null:
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE * shape.radius * 4.7
		var ring := MeshInstance3D.new()
		ring.mesh = plane
		ring.material_override = BodyStyle.ring_material(Color(str(ring_color)))
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ball.add_child(ring)
	if float(look["air"]) >= 1.35:
		# 짙은 안개 뒤에 희미하게만 비친다.
		ball.transparency = 0.0
		paint.set_shader_parameter("haze", 0.72)
		paint.set_shader_parameter("haze_color", Color(str(look["day"][0])).lerp(Color(str(look["day"][1])), 0.4))


## 고리에 선 마을에서 본 토성. 고리면이 이 꼬마 행성의 한가운데를 지나고, 크기도 실제 각크기 그대로다.
func _add_host(host: Dictionary) -> void:
	var body_id := str(host["id"])
	var equator := 60268.0         # 토성 적도 반지름(km). 고리 자리를 재는 자
	var at_km := float(host["at_km"])
	var degrees := rad_to_deg(2.0 * asin(float(_catalog.get_body(body_id)["radius_km"]) / at_km))
	var way := Looks.direction([host["azimuth"], 0.0])
	sky_notes.append({"name": _catalog.short_name(body_id), "degrees": degrees, "grow": 1.0})
	var center := way * HOST_REACH
	var planet := HOST_REACH * equator / at_km
	var ball := MeshInstance3D.new()
	var shape := SphereMesh.new()
	shape.radius = HOST_REACH * sin(deg_to_rad(degrees * 0.5))
	shape.height = shape.radius * 2.0
	shape.radial_segments = 128
	shape.rings = 64
	ball.mesh = shape
	var paint: ShaderMaterial = BodyStyle.planet_material(body_id)
	paint.set_shader_parameter("sun_position", center + sun_way * HOST_REACH * 60.0)
	paint.set_shader_parameter("ambient", 0.10)
	ball.material_override = paint
	ball.position = center
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ball)
	bodies.append({"node": ball, "way": way, "degrees": degrees})
	var plain := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * planet * 2.3 * 2.0
	plain.mesh = plane
	var ring := ShaderMaterial.new()
	ring.shader = RingPlainShader
	ring.set_shader_parameter("planet", planet)
	ring.set_shader_parameter("sun_way", sun_way)
	plain.material_override = ring
	plain.position = center
	plain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plain)
	ring_up = Vector3.UP
	# 고리를 이루는 얼음덩이들
	var random := RandomNumberGenerator.new()
	random.seed = 41
	var chunk: Dictionary = Clay.bundle("icechunk")
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = chunk["parts"]["main"]
	many.instance_count = 460
	for index: int in range(many.instance_count):
		var turn := random.randf() * TAU
		var away := 236.0 + 1500.0 * pow(random.randf(), 1.5)
		var size := random.randf_range(3.0, 9.0) * (1.0 + away / 700.0) * (2.0 if random.randf() < 0.08 else 1.0)
		var turned := Basis.from_euler(Vector3(random.randf(), random.randf(), random.randf()) * TAU).scaled(Vector3.ONE * size)
		many.set_instance_transform(index, Transform3D(turned, Vector3(cos(turn) * away, random.randfn(0.0, 9.0), sin(turn) * away)))
	var chunks := MultiMeshInstance3D.new()
	chunks.multimesh = many
	chunks.material_override = Clay.material("ice")
	chunks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(chunks)


func _add_galaxy(way: Vector3, grow: float) -> void:
	# 우리 은하의 폭 87,400광년, 안드로메다까지 250만 광년 → 약 2도
	var degrees := rad_to_deg(2.0 * atan(43700.0 / 2.5e6))
	sky_notes.append({"name": Say.t("우리 은하"), "degrees": degrees, "grow": grow})
	var sheet := QuadMesh.new()
	sheet.size = Vector2.ONE * 2.0 * SKY_REACH * 0.92 * tan(deg_to_rad(degrees * grow * 0.5)) * 1.25
	var node := MeshInstance3D.new()
	node.mesh = sheet
	var paint := ShaderMaterial.new()
	paint.shader = GalaxyShader
	node.material_override = paint
	node.position = way * SKY_REACH * 0.92
	node.basis = Basis.looking_at(way, Vector3(0.35, 1.0, 0.1)).rotated(way, 0.5) * Basis.from_scale(Vector3(1.0, 0.62, 1.0))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sky.add_child(node)
	bodies.append({"node": node, "way": way, "degrees": degrees * grow})


# ───────────────────────── 마을 ─────────────────────────

func _build_village() -> void:
	pad = LandingPad.new()
	add_child(pad)
	pad.setup(_catalog.short_name(id))
	place(pad, Vector2.ZERO)
	if landmark != Vector2.INF:
		symbol = Clay.prop(str(look["landmark"]))
		symbol.transform = seat(str(look["landmark"]), landmark, 0.0, -landmark, 0.0, LANDMARK_SCALE)[0]
		add_child(symbol)
		landmark_radius = 9.5
		_block(str(look["landmark"]), symbol.transform, LANDMARK_SCALE)
		var moves: Dictionary = Clay.bundle(str(look["landmark"]))["rig"]
		for part: String in moves.get("turn", []):
			_spinners.append([symbol.get_node(part), float(moves["turn_speed"])])
		for part: String in moves.get("sway", []):
			_swayers.append(symbol.get_node(part))
	for index: int in range(homes.size()):
		var home: Dictionary = homes[index]
		var house := Clay.prop(str(look["house"]))
		house.transform = seat(str(look["house"]), home["flat"], 0.0, home["door"], (index % 3 - 1) * 0.3, HOUSE_SCALE)[0]
		add_child(house)
		if look.has("house_tint"):
			_tint(house, Color(str(look["house_tint"])).lerp(Color.WHITE, [0.0, 0.35, 0.15][index % 3]))
		home["node"] = house
		_block(str(look["house"]), house.transform, HOUSE_SCALE)
		if look.get("lamps", false):
			var lamp := OmniLight3D.new()
			lamp.light_color = Color("#ffcf8a")
			lamp.light_energy = 2.4
			lamp.omni_range = 26.0
			lamp.omni_attenuation = 1.3
			lamp.position = point(home["flat"].x + home["door"].x * 7.5, home["flat"].y + home["door"].y * 7.5, 6.5)
			add_child(lamp)


## 흙빛 모형에만 빛깔을 입힌다. 유리와 불빛은 그대로 둔다.
static func _tint(node: Node, color: Color) -> void:
	for child: Node in node.find_children("main", "MeshInstance3D", true, false):
		(child as MeshInstance3D).set_instance_shader_parameter("tint", color)


## 상징물을 다른 모형으로 바꾼다(새 우체통을 세울 때).
func change_symbol(model: String) -> void:
	if symbol == null:
		return
	var at := symbol.transform
	symbol.queue_free()
	symbol = Clay.prop(model)
	symbol.transform = at
	add_child(symbol)


# ───────────────────────── 풀·돌·나무 ─────────────────────────

const FACETS: Array = [Vector3(0, 1, 0), Vector3(0.894, 0.447, 0), Vector3(0.276, 0.447, 0.851), Vector3(-0.724, 0.447, 0.526),
		Vector3(-0.724, 0.447, -0.526), Vector3(0.276, 0.447, -0.851), Vector3(0.724, -0.447, 0.526), Vector3(-0.276, -0.447, 0.851),
		Vector3(-0.894, -0.447, 0), Vector3(-0.276, -0.447, -0.851), Vector3(0.724, -0.447, -0.526), Vector3(0, -1, 0)]


const WHEEL_MINE := "orrery"          ## 내 행성에서 돌림판 자리에 서는 오르골
const MAT_MINE := "solar"             ## 놀이 보따리 자리에 서는 햇빛 모으개
const WHEEL_MINE_SCALE := 1.5
const MAT_MINE_SCALE := 1.9


## 내 행성에는 돌림판과 별길 문 대신 오르골과 햇빛 모으개가 선다.
func _stand_mine(toward: Vector2) -> void:
	mat = road_door
	road_door = Vector2.INF
	wheel_at = seat(WHEEL_MINE, wheel, 0.0, -wheel, 0.0, WHEEL_MINE_SCALE)[0]
	_block(WHEEL_MINE, wheel_at, WHEEL_MINE_SCALE)
	mat_at = seat(MAT_MINE, mat, 0.0, toward.orthogonal() * STEP_OUT - toward * 14.0 - mat, 0.0, MAT_MINE_SCALE)[0]
	_block(MAT_MINE, mat_at, MAT_MINE_SCALE)


## 행성 돌림판과 별길 문을 세우고 놀이 보따리를 편다. 자리는 건설 규칙과 함께 쓰는 Scenery 의 stands 를 따른다.
## 그 자리에 이미 시설이 있거나(전에 저장한 기지) 비어 있는 칸이 없던 곳에서는 길, 집, 광물 더미, 시설, 물을 피해 옆에서 찾는다.
func _find_wheel(stands: Dictionary, deposits: Array, buildings: Array) -> void:
	var toward := landmark.normalized() if landmark != Vector2.INF else Vector2(0, -1)
	var busy: Array = homes.map(func(home: Dictionary) -> Dictionary: return {"flat": home["flat"], "radius": 13.0})
	if landmark != Vector2.INF:
		busy.append({"flat": landmark, "radius": landmark_radius + 7.0})
	for deposit: Dictionary in deposits:
		busy.append({"flat": PlanetMap.cell_center(int(deposit["grid_x"]), int(deposit["grid_y"])), "radius": 9.0})
	var plants: Array = buildings.map(func(flat: Vector2) -> Dictionary: return {"flat": flat, "radius": 7.0})
	wheel = stands.get("wheel", Vector2.INF)
	if wheel == Vector2.INF or _near(wheel, plants, 4.0):
		wheel = _free_way(toward, [-64.0, -56.0, -72.0, -48.0, -80.0, 64.0, 56.0, 72.0, 48.0, 80.0, 100.0, 120.0, -120.0, 150.0], [25.0, 34.0, 44.0],
				func(flat: Vector2) -> bool: return not is_wet(flat) and open_at(flat, 5.0) and not _near(flat, busy, 0.0) and not _near(flat, plants, 4.0) and not _on_trail(flat, 2.4))
	busy.append({"flat": wheel, "radius": 12.0})
	road_door = stands.get("road", Vector2.INF)
	road_way = stands.get("road_way", Vector2.ZERO)
	var blocked := func(flat: Vector2, way: Vector2) -> bool:
		return _near(flat, plants, 5.4) or _near(flat + way * 6.0, plants, 3.0) or _near(flat + way * 12.0, plants, 3.0)
	if road_door == Vector2.INF or blocked.call(road_door, road_way):
		road_door = _free_way(toward, [64.0, 72.0, 56.0, 80.0, 48.0, 100.0, 120.0, 140.0, -100.0, -120.0, -140.0, 180.0, 160.0, -160.0], [31.0, 41.0, 51.0],
				func(flat: Vector2) -> bool: return not is_wet(flat) and open_at(flat, 6.0) and not _near(flat, busy, 0.0) and not blocked.call(flat, flat.normalized()) and not _on_trail(flat, 5.0))
		road_way = road_door.normalized()
	# 막 내려선 이의 어깨너머(카메라)에서 앞면이 보이게 세운다. 주인공 쪽만 보게 하면 지구에서는 옆날만 보였다.
	wheel_at = seat("planetwheel", wheel, 0.0, toward.orthogonal() * STEP_OUT - toward * 14.0 - wheel, 0.0, WHEEL_SCALE)[0]
	if id == Own.PLANET:
		_stand_mine(toward)
		return
	_block("planetwheel", wheel_at, WHEEL_SCALE)
	clear_spots.append({"flat": road_door, "radius": 4.6})
	busy.append({"flat": road_door, "radius": 12.0})
	mat = stands.get("yard", Vector2.INF)
	if mat == Vector2.INF or _near(mat, plants, 4.0):
		mat = _free_way(toward, [-96.0, -110.0, 96.0, 110.0, -125.0, 125.0, 180.0, 150.0, -150.0, -40.0, 40.0], [26.0, 35.0, 45.0],
				func(flat: Vector2) -> bool: return not is_wet(flat) and open_at(flat, 5.0) and not _near(flat, busy, 0.0) and not _near(flat, plants, 4.0) and not _on_trail(flat, 2.4))
	mat_at = seat("yardmat", mat, 1.0, toward.orthogonal() * STEP_OUT - toward * 14.0 - mat, 0.0, MAT_SCALE)[0]
	_block("yardmat", mat_at, MAT_SCALE)
	if id == Schema.EARTH and landmark != Vector2.INF:
		busy.append({"flat": mat, "radius": 12.0})
		_find_rack(busy.filter(func(spot: Dictionary) -> bool: return spot["flat"] != landmark), plants, stands.get("rack", Vector2.INF))


## 내 행성에서 부친 짝문. 맡아 둔 칸에 시설이 먼저 들어선 기지(전에 저장한 것)에서는 옆에서 빈 자리를 찾는다. 앞면은 착륙장을 본다
func _find_gate(stands: Dictionary, deposits: Array, buildings: Array) -> void:
	var toward := landmark.normalized() if landmark != Vector2.INF else Vector2(0, -1)
	var busy: Array = homes.map(func(home: Dictionary) -> Dictionary: return {"flat": home["flat"], "radius": 13.0})
	for spot: Array in [[landmark, landmark_radius + 7.0], [wheel, 12.0], [road_door, 13.0], [road_door + road_way * 14.0, 9.0], [mat, 12.0], [rack, 11.0]]:
		if spot[0] != Vector2.INF:
			busy.append({"flat": spot[0], "radius": spot[1]})
	for deposit: Dictionary in deposits:
		busy.append({"flat": PlanetMap.cell_center(int(deposit["grid_x"]), int(deposit["grid_y"])), "radius": 10.0})
	var plants: Array = buildings.map(func(flat: Vector2) -> Dictionary: return {"flat": flat, "radius": 7.0})
	gate = stands.get("gate", Vector2.INF)
	if gate == Vector2.INF or _near(gate, plants, 5.4):
		gate = _free_way(toward, [118.0, 130.0, 105.0, 145.0, -130.0, -145.0, 160.0, 180.0, -160.0, 90.0, -115.0, 45.0, -45.0, 30.0, -30.0], [28.0, 37.0, 47.0, 58.0, 70.0],
				func(flat: Vector2) -> bool: return not is_wet(flat) and open_at(flat, 6.0) and not _near(flat, busy, 0.0) and not _near(flat, plants, 5.4) and not _on_trail(flat, 4.0))
	gate_at = seat(Stargate.MODEL, gate, 0.0, -gate, 0.0, Stargate.SIZE)[0]
	_block(Stargate.MODEL, gate_at, Stargate.SIZE)


## 우체국 가까이, 착륙장에서 걸어올 때 우체국에 가려지지 않는 쪽. 그런 자리가 없을 때만 우체국 뒤쪽도 본다
func _find_rack(busy: Array, plants: Array, kept: Vector2) -> void:
	var home := -landmark.normalized()
	var spots: Array[Vector2] = []
	if kept != Vector2.INF:
		for off: Vector2 in [Vector2.ZERO, Vector2(2.5, 0), Vector2(-2.5, 0), Vector2(0, 2.5), Vector2(0, -2.5)]:
			spots.append(kept + off)          # 시설을 지을 수 없게 맡아 둔 칸(scenery.gd)
	for turns: Array in [[72.0, 58.0, 88.0, 44.0], [104.0, 122.0, 145.0]]:
		for far: float in [5.0, 6.5, 8.0, 10.0, 12.5, 15.0, 18.0, 22.0, 26.0, 31.0]:
			for degrees: float in turns:
				for side: float in [1.0, -1.0]:
					spots.append(landmark + home.rotated(deg_to_rad(degrees) * side) * (landmark_radius + far))
	for flat: Vector2 in spots:
		if not is_wet(flat) and open_at(flat, 5.0) and not _near(flat, busy, 0.0) and not _near(flat, plants, 5.0) and not _on_trail(flat, 6.0) and not _near(flat, clear_spots, 5.2):
			rack = flat
			rack_at = stand(flat, 0.0, -flat.normalized())
			for block: Array in LostRack.BLOCKS:
				var spot := PlanetMap.from_sphere(rack_at * Vector3(block[0].x, 0.0, block[0].y))
				clear_spots.append({"flat": spot, "way": PlanetMap.normal_at(spot.x, spot.y), "radius": float(block[1]) + Footprint.FEET, "small": false, "item": {}})
			return


## 땅의 셰이더. 그 세계의 무늬와 길과 산만 담는다(까닭은 ground.gdshaderinc). hill 이 -1 이면 산이 없다.
## 최근에 간 몇 곳의 것만 쥔다. 휴대 기기에서는 칩에 맞게 옮긴 코드가 한 곳에 10MB쯤이라, 다 쥐면 세계를 돌수록 앱이 무거워진다.
const INKS := 3
static var _ground_inks := {}

static func ground_shader(style: int, trail: int, hill: int) -> Shader:
	var key := Vector3i(style, trail, hill)
	var ink: Shader = _ground_inks.get(key)
	if ink == null:
		ink = Shader.new()
		ink.code = "shader_type spatial;\n#define STYLE %d\n#define TRAIL %d\n#define HILLS %d\n#define HILL_KIND %d\n" % [style, trail, int(hill >= 0), maxi(hill, 0)] + GroundInk.code
	_ground_inks.erase(key)          # 방금 쓴 것이 맨 뒤로 간다
	_ground_inks[key] = ink
	while _ground_inks.size() > INKS:
		_ground_inks.erase(_ground_inks.keys()[0])
	return ink


## 가까운 고리부터, 그 고리에서는 앞에 적은 쪽부터 빈 자리를 찾는다. 없으면 첫 자리
static func _free_way(toward: Vector2, turns: Array, rings: Array, free: Callable) -> Vector2:
	for far: float in rings:
		for degrees: float in turns:
			var flat := toward.rotated(deg_to_rad(degrees)) * far
			if free.call(flat):
				return flat
	return toward.rotated(deg_to_rad(turns[0])) * float(rings[0])


func _scatter(seed: int, deposits: Array) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = seed + 99
	var keep_out: Array = [{"flat": Vector2.ZERO, "radius": LANDING_CLEAR}, {"flat": wheel, "radius": 7.0}, {"flat": road_door, "radius": 9.0}, {"flat": mat, "radius": 7.5}]
	if landmark != Vector2.INF:
		keep_out.append({"flat": landmark, "radius": 17.0})
	if rack != Vector2.INF:
		for ahead: float in [0.0, RACK_FRONT]:          # 분류대와 그 앞, 다가가 서는 자리
			keep_out.append({"flat": PlanetMap.from_sphere(rack_at * Vector3(0.0, 0.0, ahead)), "radius": 6.5})
	for home: Dictionary in homes:
		keep_out.append({"flat": home["flat"], "radius": 10.0})
		keep_out.append({"flat": home["flat"] + home["door"] * 9.0, "radius": 6.0})
	for deposit: Dictionary in deposits:
		keep_out.append({"flat": PlanetMap.cell_center(int(deposit["grid_x"]), int(deposit["grid_y"])), "radius": 8.5})
	for house: Dictionary in cottages:
		keep_out.append({"flat": house["flat"], "radius": float(house["size"]) * maxf(2.3, Footprint.foot(str(look["house"])) + 0.2)})
	var taken: Array = []
	var groups: Dictionary = {}
	var tints: Dictionary = {}
	var groves := _groves(random)
	for kind: Array in look["scatter"]:
		var model := str(kind[0])
		if kind.size() > 4:
			tints[model] = Color(str(kind[4]))
		var wanted := int(int(kind[1]) * (2.1 if int(kind[1]) > 10 else 1.0))
		var tries := 0
		var made := 0
		while made < wanted and tries < wanted * 30:
			tries += 1
			var turn := random.randf() * TAU
			var reach := acos(1.0 - 2.0 * random.randf() * 0.995) * PlanetMap.radius
			# 마을 가까이에 더 모은다.
			if random.randf() < 0.42:
				reach = random.randf_range(19.0, 135.0)
			var flat := Vector2(cos(turn), sin(turn)) * reach
			var size := random.randf_range(float(kind[2]), float(kind[3]))
			# 셋에 하나는 숲과 강가에 모여 난다
			if not groves.is_empty() and random.randf() < 0.34:
				var grove: Array = groves[random.randi() % groves.size()]
				flat = (grove[0] as Vector2) + Vector2(random.randfn(), random.randfn()) * float(grove[1])
				if flat.length() > 480.0 * PlanetMap.radius / PlanetMap.USUAL:
					continue
			var room := size * 0.9
			var solid: bool = model not in SOFT
			if solid:
				# 둘 사이로 지나갈 수 있을 만큼 띄운다
				for circle: Array in Footprint.circles(model, size):
					room = maxf(room, (circle[0] as Vector2).length() + float(circle[1]) + 1.4)
			if is_wet(flat) or _near(flat, keep_out, maxf(size * 0.6, room - 1.4)) or _near(flat, taken, room) or _on_trail(flat, size):
				continue
			if size > 1.4 and landmark != Vector2.INF and flat.distance_to(Geometry2D.get_closest_point_to_segment(flat, -landmark.normalized() * 24.0, landmark)) < 11.0 + size:
				continue        # 내린 자리에서 상징물을 가리지 않는다
			var way := PlanetMap.normal_at(flat.x, flat.y)
			if not scenery.clear_of(way, size * 0.45 + 0.6, 0.0) or scenery.climb(way) > 0.50 or scenery.on_bridge(flat) > -500.0:
				continue
			var lean := random.randf() * TAU
			# 나무와 기둥은 조금만 기울고, 바위와 꽃은 비탈에 붙는다. 깊이 묻혀야 하는 가파른 자리는 버린다.
			var tall := Footprint.tall(model) * size
			var seated := seat(model, flat, 1.0 if tall < size * 1.15 else 0.3, Vector2.ZERO, lean, size)
			if seated[1] > minf(tall * 0.16, 0.75):
				continue
			made += 1
			taken.append({"flat": flat, "way": way, "radius": room})
			var facet := _facet_of(way)
			var key := "%s|%d" % [model, facet]
			if not groups.has(key):
				groups[key] = []
			if size > 1.4 and _before_camera(flat):
				continue
			groups[key].append({"transform": seated[0], "flat": flat, "size": size, "refs": [], "clear": 0.0, "hides": false, "gone": false})
	_add_cottages(groups)
	_cover_ground(random, keep_out)
	for key: String in groups:
		var model := key.get_slice("|", 0)
		var facet := int(key.get_slice("|", 1))
		var items: Array = groups[key]
		var bundle: Dictionary = Clay.bundle(model)
		if bundle.is_empty():
			continue
		var shape := AABB()
		for part: String in bundle["parts"]:
			shape = shape.merge((bundle["parts"][part] as Mesh).get_aabb())
		for item: Dictionary in items:
			_note_prop(item, shape)
		for part: String in bundle["parts"]:
			var many := MultiMesh.new()
			many.transform_format = MultiMesh.TRANSFORM_3D
			many.mesh = bundle["parts"][part]
			many.instance_count = items.size()
			var hut: bool = model == str(look["house"])
			var pivots: Dictionary = bundle["rig"].get("pivots", {})
			var shift := Clay.to_vector(pivots[part]) if pivots.has(part) else Vector3.ZERO
			var node := MultiMeshInstance3D.new()
			for index: int in range(items.size()):
				var full: Transform3D = items[index]["transform"]
				if hut:
					full = full.translated_local(shift)
				many.set_instance_transform(index, full)
				items[index]["refs"].append([many, index, full, node])
			node.multimesh = many
			var kind: String = bundle["materials"][part]
			node.material_override = Clay.material("soft" if model in SOFT and kind == "clay" else kind)
			if tints.has(model) and bundle["materials"][part] == "clay":
				node.set_instance_shader_parameter("tint", tints[model])
			if hut and look.has("house_tint") and part == "main":
				node.set_instance_shader_parameter("tint", Color(str(look["house_tint"])).lerp(Color.WHITE, 0.3))
			node.name = model
			add_child(node)
			SeeThrough.ready_twin(self, many.mesh, node.material_override)
			_batches.append({"node": node, "way": FACETS[facet]})
		if model in SOFT or model == str(look["house"]):
			continue
		for item: Dictionary in items:
			_block(model, item["transform"], item["size"], float(item["size"]) <= 2.6 or model not in BIG, item)


const ASIDE := 0.3            ## 시선에서 이만큼(m) 안에 들면 비쳐 보인다. 넓히면 가리지도 않는 나무가 미리 비친다
const FAR_ASIDE := 0.9        ## 비친 것은 이만큼 벗어나야 돌아온다
const SOFT: Array = ["flowers", "glowgrass", "reed"]        ## 막지 않는다. 지나가면 옆으로 눕는다
const BIG: Array = ["swirltree", "pencilstub", "tree", "redrock", "moonrock", "crackrock", "searock", "tholin", "iceshard", "uptree", "papertree", "pagetree", "icechunk",
		"stonearch", "giantcap", "bigcoral", "icespire", "cloudtower", "lavaspout", "silvertree", "snowfir", "stonecairn", "balloontree", "mulberry", "haystack", "persimmon", "trumpetflower"]


## 숲이 되는 자리 [가운데, 퍼진 정도]: 산자락과 강가, 그리고 빈 들 몇 곳
func _groves(random: RandomNumberGenerator) -> Array:
	var out: Array = []
	for hill: Dictionary in scenery.hills:
		for _copse: int in range(2):
			out.append([(hill["flat"] as Vector2) + Vector2.from_angle(random.randf() * TAU) * (float(hill["radius"]) + random.randf_range(1.0, 7.0)), 6.0])
	for stream: Dictionary in scenery.streams:
		var flats: PackedVector2Array = stream["flats"]
		for index: int in range(5, flats.size() - 1, 9):
			var side := (flats[index + 1] - flats[index]).normalized().orthogonal() * (1.0 if random.randf() < 0.5 else -1.0)
			out.append([flats[index] + side * (float(stream["wide"]) * 0.5 + random.randf_range(8.0, 13.0)), 4.0])
	for house: Dictionary in cottages:
		out.append([(house["flat"] as Vector2) - (house["door"] as Vector2).normalized() * 10.0, 4.5])
	return out


## 딸린 집과 먼 마을. 지평선 너머면 함께 감추도록 나무처럼 묶어 그린다.
func _add_cottages(groups: Dictionary) -> void:
	for house: Dictionary in cottages:
		var flat: Vector2 = house["flat"]
		var key := "%s|%d" % [look["house"], _facet_of(PlanetMap.normal_at(flat.x, flat.y))]
		if not groups.has(key):
			groups[key] = []
		var at: Transform3D = seat(str(look["house"]), flat, 0.0, house["door"], 0.0, house["size"])[0]
		var item := {"transform": at, "flat": flat, "size": house["size"], "refs": [], "clear": 0.0, "hides": false, "gone": false}
		groups[key].append(item)
		var from := clear_spots.size()
		_block(str(look["house"]), at, float(house["size"]))
		var wide := 0.0
		for spot: Dictionary in clear_spots.slice(from):
			spot["hut"] = true
			wide = maxf(wide, float(spot["radius"]))
		_huts.append({"way": PlanetMap.normal_at(flat.x, flat.y), "radius": wide, "item": item, "away": false})


## 발치의 풀포기·조약돌·얼음 조각. 몇 개씩 모여 난다.
func _cover_ground(random: RandomNumberGenerator, keep_out: Array) -> void:
	for setting: Array in look.get("cover", []):
		var kind := str(setting[0])
		var groups: Dictionary = {}
		var wanted := int(int(setting[1]) * 1.7)
		var made := 0
		var tries := 0
		while made < wanted and tries < wanted * 4:
			tries += 1
			var turn := random.randf() * TAU
			var reach := random.randf_range(13.0, 150.0) if random.randf() < 0.42 else acos(1.0 - 2.0 * random.randf() * 0.99) * PlanetMap.radius
			var middle := Vector2(cos(turn), sin(turn)) * reach
			for _index: int in range(random.randi_range(2, 6)):
				var flat := middle + Vector2(random.randfn(), random.randfn()) * 3.2
				if flat.length() < 12.0 or _near(flat, keep_out, -5.0) or _on_trail(flat, 0.2) or is_wet(flat):
					continue
				var way := PlanetMap.normal_at(flat.x, flat.y)
				if not scenery.clear_of(way, 1.9, 0.0) or scenery.climb(way) > 0.45 or scenery.on_bridge(flat) > -500.0:
					continue
				made += 1
				var facet := _facet_of(way)
				if not groups.has(facet):
					groups[facet] = []
				groups[facet].append(_lay(flat, random.randf() * TAU, random.randf_range(float(setting[2]), float(setting[3]))))
		var mesh: ArrayMesh = Cover.mesh(kind, Color(str(setting[4])), Color(str(setting[5])))
		for facet: int in groups:
			var many := MultiMesh.new()
			many.transform_format = MultiMesh.TRANSFORM_3D
			many.mesh = mesh
			many.instance_count = groups[facet].size()
			for index: int in range(groups[facet].size()):
				many.set_instance_transform(index, groups[facet][index])
				if id == Own.PLANET:
					var cell: Vector3i = Laid.room_of((groups[facet][index] as Transform3D).origin.normalized())
					if not _cover.has(cell):
						_cover[cell] = []
					_cover[cell].append([many, index, groups[facet][index], false])
			var node := MultiMeshInstance3D.new()
			node.multimesh = many
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if kind in ["peg", "shard"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.name = "cover_" + kind
			add_child(node)
			_batches.append({"node": node, "way": FACETS[facet]})


## 내릴 때 카메라가 서는 길목. 착륙장이 나무에 가리지 않게 큰 것은 세우지 않는다.
func _before_camera(flat: Vector2) -> bool:
	var toward := landmark.normalized() if landmark != Vector2.INF else Vector2(0, -1)
	var side := toward.orthogonal() * STEP_OUT
	return flat.distance_to(Geometry2D.get_closest_point_to_segment(flat, side - toward * 8.0, side - toward * 54.0)) < 14.0


## 거리는 구면에서 잰다. 착륙장 반대편은 평면으로 펴면 옆으로 몇 배나 늘어나, 겹친 것도 떨어져 보인다.
static func _near(flat: Vector2, spots: Array, extra: float) -> bool:
	var way := PlanetMap.normal_at(flat.x, flat.y)
	for spot: Dictionary in spots:
		if not spot.has("way"):
			spot["way"] = PlanetMap.normal_at(spot["flat"].x, spot["flat"].y)
		if PlanetMap.radius * way.distance_to(spot["way"]) < float(spot["radius"]) + extra:
			return true
	return false


func _on_trail(flat: Vector2, size: float) -> bool:
	var ends: Array = homes.map(func(home: Dictionary) -> Vector2: return home["flat"])
	if landmark != Vector2.INF:
		ends.append(landmark)
	for end: Vector2 in ends:
		var along := flat.dot(end.normalized())
		if along > 0.0 and along < end.length() and absf(flat.cross(end.normalized())) < 3.6 + size * 0.5:
			return true
	return false


static func _facet_of(way: Vector3) -> int:
	var best := 0
	for index: int in range(FACETS.size()):
		if way.dot(FACETS[index]) > way.dot(FACETS[best]):
			best = index
	return best


## 심은 것 하나의 키와 폭을 적어 둔다. 카메라를 가리는지 볼 때 쓴다.
func _note_prop(item: Dictionary, shape: AABB) -> void:
	var full: Transform3D = item["transform"]
	var wide := maxf(shape.size.x, shape.size.z) * 0.5 * float(item["size"])
	item["foot"] = full.origin
	item["top"] = full * Vector3(0, shape.end.y, 0)
	item["wide"] = wide * 0.9
	_props.append(item)
	var cell := PlanetMap.cell_of(item["flat"])
	if cell.x >= 0:
		var number := cell.y * GRID + cell.x
		if not _cell_items.has(number):
			_cell_items[number] = []
		_cell_items[number].append(item)


## 묶어 그린 것 하나를 제자리에 세우거나(stands) 묶음에서 뺀다. 천천히 줄이면 땅속으로 들어가는 것처럼 보이므로 늘 한 번에 한다.
static func _stand(refs: Array, stands: bool) -> void:
	for spot: Array in refs:
		var full: Transform3D = spot[2]
		(spot[0] as MultiMesh).set_instance_transform(spot[1], full if stands else Transform3D(full.basis * 0.0001, full.origin))


## 심은 것 하나를 얼마나 비쳐 보이게 할지. 묶음은 한 그루만 비치게 할 수 없어, 비치는 동안만 같은 자리에 같은 모형을 따로 세운다.
func _see_past(item: Dictionary, clear: float) -> void:
	item["clear"] = clear
	var ghost: Node3D = item.get("ghost")
	if clear <= 0.0:
		if ghost != null:
			ghost.queue_free()
			item.erase("ghost")
			_stand(item["refs"], not item["gone"])
		return
	if ghost == null:
		ghost = Node3D.new()
		for spot: Array in item["refs"]:
			var crowd: MultiMeshInstance3D = spot[3]
			var skin := MeshInstance3D.new()
			skin.mesh = (spot[0] as MultiMesh).mesh
			skin.material_override = crowd.material_override
			skin.cast_shadow = crowd.cast_shadow
			var tint: Variant = crowd.get_instance_shader_parameter("tint")
			if tint != null:
				skin.set_instance_shader_parameter("tint", tint)
			skin.transform = spot[2]
			ghost.add_child(skin)
		add_child(ghost)
		item["ghost"] = ghost
		_stand(item["refs"], false)
	SeeThrough.paint(ghost, clear)


## 시설을 지은 칸의 나무와 돌을 치운다.
func clear_cell(number: int) -> void:
	for item: Dictionary in _cell_items.get(number, []):
		_clear(item)
	_cell_items.erase(number)


## from 에서 to 까지 폭 radius 안의 나무와 돌을 치운다(첫 화면에서 카메라 앞을 비울 때).
## 거리는 구면에서 잰다. 평면으로 재면 행성 뒤쪽에서는 길 위의 바위도 멀리 있는 것으로 보여 치우지 못했다.
func clear_band(from: Vector2, to: Vector2, radius: float) -> void:
	var a := PlanetMap.normal_at(from.x, from.y)
	var b := PlanetMap.normal_at(to.x, to.y)
	var axis := a.cross(b).normalized()
	for item: Dictionary in _props:
		var way := PlanetMap.normal_at(item["flat"].x, item["flat"].y)
		var off := minf(way.angle_to(a), way.angle_to(b))
		if a.cross(way).dot(axis) > 0.0 and way.cross(b).dot(axis) > 0.0:
			off = absf(asin(clampf(way.dot(axis), -1.0, 1.0)))
		if off * PlanetMap.radius < radius:
			_clear(item)


func _clear(item: Dictionary) -> void:
	if not item["gone"]:
		item["gone"] = true
		_see_past(item, 0.0)
		_stand(item["refs"], false)


func _put_back(item: Dictionary) -> void:
	item["gone"] = false
	_stand(item["refs"], true)


## 내 행성에서 놓아 둔 물건 자리의 나무와 돌을 치우고, 물건을 거둔 자리에는 되돌려 놓는다. spots: [{flat, radius}]
func make_room(spots: Array) -> void:
	if laid != null:
		for cell: Vector3i in laid.map_room():
			for tuft: Array in _cover.get(cell, []):
				var full: Transform3D = tuft[2]
				var under: bool = laid.covers(full.origin.normalized(), 0.0, true)
				if under != tuft[3]:
					tuft[3] = under
					(tuft[0] as MultiMesh).set_instance_transform(tuft[1], Transform3D(full.basis * 0.0001, full.origin) if under else full)
	for item: Dictionary in _props:
		var away: bool = spots.any(func(spot: Dictionary) -> bool: return gap(item["flat"], spot["flat"]) < float(spot["radius"]) + minf(float(item["wide"]), 5.5)) \
				or laid != null and laid.covers(PlanetMap.normal_at(item["flat"].x, item["flat"].y), minf(float(item["wide"]), 5.5))
		if away and not item["gone"]:
			item["lent"] = true
			_clear(item)
		elif not away and item.get("lent", false):
			item["lent"] = false
			_put_back(item)


## 행성을 한 바퀴 도는 길을 땅에 그리고 그 위의 것들을 치운다. axis 는 길이 도는 축, by 는 길을 빌린 놀이.
## 길에 걸리는 딸린 집은 놀이하는 동안만 비켜 두었다가 hide_lap 에서 제자리에 돌려놓는다. 치우지 않으면 주인공이 집 속으로 달린다.
func show_lap(axis: Vector3, by: Object) -> void:
	_lap_by = by
	_soil.set_shader_parameter("lap", axis)
	for hut: Dictionary in _huts:
		if not hut["item"]["gone"] and absf(asin(clampf((hut["way"] as Vector3).dot(axis), -1.0, 1.0))) * PlanetMap.radius < 11.0 + float(hut["radius"]):
			hut["away"] = true
			_clear(hut["item"])
	for item: Dictionary in _props:
		var way := PlanetMap.normal_at(item["flat"].x, item["flat"].y)
		if absf(asin(clampf(way.dot(axis), -1.0, 1.0))) * PlanetMap.radius < 11.0 + minf(float(item["wide"]), 5.0):
			_clear(item)


## 빌린 놀이가 끝나면 길을 지운다. 그사이 다른 놀이가 빌렸으면 그대로 둔다.
func hide_lap(by: Object) -> void:
	if _lap_by == by:
		_lap_by = null
		_soil.set_shader_parameter("lap", Vector3.ZERO)
		for hut: Dictionary in _huts:
			if hut["away"]:
				hut["away"] = false
				_put_back(hut["item"])


## 카메라와 인형들(ends) 사이를 가리는 나무와 바위와 딸린 집을 잠깐 비쳐 보이게 한다. 크기와 자리는 바꾸지 않는다.
## 한 번 비친 것은 조금 더 비켜나야 돌아온다. 경계에 걸린 것이 깜빡거리지 않게 하려는 것이다.
func part_view(eye: Vector3, ends: Array, delta: float) -> void:
	_part_wait -= delta
	if _part_wait <= 0.0:
		_part_wait = 0.1
		for item: Dictionary in _props:
			var hides := false
			var spare := FAR_ASIDE if item["hides"] else ASIDE
			var foot: Vector3 = item["foot"]
			if not item["gone"] and foot.distance_squared_to(eye) < 8100.0:
				for end: Vector3 in ends:
					if SeeThrough.between(foot, item["top"], eye, end, float(item["wide"]) + spare):
						hides = true
						break
			if hides != bool(item["hides"]):
				item["hides"] = hides
				if item not in _fading:
					_fading.append(item)
	for index: int in range(_fading.size() - 1, -1, -1):
		var item: Dictionary = _fading[index]
		var goal := SeeThrough.CLEAR if item["hides"] and not item["gone"] else 0.0
		_see_past(item, move_toward(float(item["clear"]), goal, delta * SeeThrough.PACE))
		if is_equal_approx(float(item["clear"]), goal):
			_fading.remove_at(index)


# ───────────────────────── 분위기 ─────────────────────────

func _build_ambience() -> void:
	if look.has("clouds"):
		_clouds = Node3D.new()
		add_child(_clouds)
		var random := RandomNumberGenerator.new()
		random.seed = 7
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		var puff: Dictionary = Clay.bundle("cloudpuff" if id == "sol.venus" else "cloud")
		many.mesh = puff["parts"]["main"]
		many.instance_count = int(look["clouds"][1])
		for index: int in range(many.instance_count):
			var way := Vector3(random.randfn(), random.randfn(), random.randfn()).normalized()
			var size := random.randf_range(9.0, 20.0)
			many.set_instance_transform(index, Transform3D(PlanetMap.basis_for(way).rotated(way, random.randf() * TAU).scaled(Vector3(size, size * 0.7, size)),
					way * (PlanetMap.radius + random.randf_range(66.0, 104.0))))
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.material_override = Clay.material("clay")
		node.set_instance_shader_parameter("tint", Color(str(look["clouds"][0])))
		node.set_instance_shader_parameter("warm_glow", 0.18)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_clouds.add_child(node)
	var setting: Dictionary = look["motes"]
	_motes = CPUParticles3D.new()
	_motes.amount = int(setting["count"])
	_motes.lifetime = 7.0
	_motes.preprocess = 7.0
	_motes.local_coords = false
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_motes.emission_box_extents = Vector3(70, 22, 70)
	_motes.direction = Vector3(1, 0, 0.4)
	_motes.spread = 60.0
	_motes.initial_velocity_min = float(setting["drift"]) * 0.4
	_motes.initial_velocity_max = float(setting["drift"])
	_motes.scale_amount_min = 0.5
	_motes.scale_amount_max = 1.4
	_motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var kind := str(setting["kind"])
	var card := QuadMesh.new()
	card.size = Vector2.ONE * float(setting["size"])
	if kind == "page":
		card.size = Vector2(0.75, 1.0) * float(setting["size"]) * 1.6
	elif kind == "petal":
		card.size = Vector2(0.6, 1.0) * float(setting["size"])
	elif kind == "drop":
		card.size = Vector2(0.55, 0.9) * float(setting["size"])
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(str(setting["color"]))
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# 카메라 바로 앞을 지나는 것은 옅어진다. 종잇장 하나가 하늘을 하얗게 가린 적이 있다(2026-12-30, 태블릿)
	paint.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	paint.distance_fade_min_distance = 5.0
	paint.distance_fade_max_distance = 12.0
	if kind in ["page", "petal"]:
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		_motes.particle_flag_rotate_y = false
		_motes.angle_min = -180.0
		_motes.angle_max = 180.0
		_motes.angular_velocity_min = -60.0
		_motes.angular_velocity_max = 60.0
		paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		if kind == "petal":
			paint.albedo_texture = _soft_dot()
			paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	else:
		paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		paint.albedo_texture = _soft_dot()
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if kind in ["glint", "ember"]:
			paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	card.material = paint
	_motes.mesh = card
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.2, Color.WHITE)
	fade.add_point(0.75, Color.WHITE)
	if not kind in ["page", "petal"]:
		_motes.color_ramp = fade
		paint.vertex_color_use_as_albedo = true
	add_child(_motes)


static var _dot: Texture2D


static func _soft_dot() -> Texture2D:
	if _dot == null:
		var fade := Gradient.new()
		fade.set_color(0, Color.WHITE)
		fade.set_color(1, Color(1, 1, 1, 0))
		fade.add_point(0.45, Color(1, 1, 1, 0.9))
		var made := GradientTexture2D.new()
		made.gradient = fade
		made.fill = GradientTexture2D.FILL_RADIAL
		made.fill_from = Vector2(0.5, 0.5)
		made.fill_to = Vector2(0.98, 0.5)
		made.width = 48
		made.height = 48
		_dot = made
	return _dot


## 보는 곳에 맞춰 하늘과 빛을 고친다. eye: 카메라, up: 서 있는 곳의 위쪽, focus: 주인공 자리
func follow(eye: Transform3D, up: Vector3, focus: Vector3, delta: float) -> void:
	_time += delta
	_sky.position = eye.origin
	var high := sun_way.dot(up)
	var head := eye.origin.normalized()
	_dome.set_shader_parameter("dip", sin(acos(clampf(PlanetMap.radius / maxf(eye.origin.length(), PlanetMap.radius + 0.5), 0.0, 1.0))))
	var air: float = look["air"]
	var day := smoothstep(-0.12, 0.28, high)
	if look.has("sun2"):
		day = maxf(day, smoothstep(-0.12, 0.28, Looks.direction(look["sun2"]["way"]).dot(up)) * 0.8)
	var night: Array = look["night"]
	var bright: Array = look.get("day", night)
	_dome.set_shader_parameter("up", head)
	_dome.set_shader_parameter("zenith", Color(str(night[0])).lerp(Color(str(bright[0])), day))
	_dome.set_shader_parameter("horizon", Color(str(night[1])).lerp(Color(str(bright[1])), day))
	_dome.set_shader_parameter("below", Color(str(night[1])).lerp(Color(str(bright[1])).lerp(Color(str(bright[0])), 0.35), day))
	var dusk := 0.0 if air <= 0.01 else clampf(1.0 - absf(high - 0.06) / 0.34, 0.0, 1.0) * minf(air + 0.35, 1.0)
	_dome.set_shader_parameter("dusk_amount", dusk)
	# 공기가 두꺼울수록, 해가 높을수록 별이 묻힌다.
	var veil := clampf(1.0 - air * day * 1.25, 0.0, 1.0) * (0.0 if air >= 1.35 else 1.0)
	if clear_sky > 0.0:
		veil = lerpf(veil, 1.0, clear_sky)
		_dome.set_shader_parameter("zenith", Color(str(night[0])).lerp(CLEAR_NIGHT[0], clear_sky))
		_dome.set_shader_parameter("horizon", Color(str(night[1])).lerp(CLEAR_NIGHT[1], clear_sky))
		_dome.set_shader_parameter("below", Color(str(night[1])).lerp(CLEAR_NIGHT[1], clear_sky))
		_dome.set_shader_parameter("dusk_amount", dusk * (1.0 - clear_sky))
	_dome.set_shader_parameter("band", veil * (0.35 if id == "andromeda.library" else 1.0))
	_dome.set_shader_parameter("dust", veil * (2.6 if id == "andromeda.library" else 1.0))
	if _stars != null:
		_stars.set_shader_parameter("brightness", veil)
		_stars.set_shader_parameter("twinkle", 0.05 if air <= 0.05 else 0.4)
	var bright_side: Array = look["ambient"]
	var dark_side: Array = look["ambient_night"]
	_environment.ambient_light_color = Color(str(dark_side[0])).lerp(Color(str(bright_side[0])), day)
	_environment.ambient_light_energy = lerpf(float(dark_side[1]), float(bright_side[1]), day)
	var warm := clampf(1.0 - high * 2.4, 0.0, 1.0) * minf(air, 1.0)
	_sun.light_color = Color(str(look["sun"]["color"])).lerp(Color(str(look.get("dusk", look["sun"]["color"]))), warm * 0.55)
	_fill.basis = _facing((-eye.basis.z * 0.8 - up * 0.6).normalized())
	if not Settings.value("calm"):
		for spinner: Array in _spinners:
			(spinner[0] as Node3D).rotate_object_local(Vector3.UP, float(spinner[1]) * delta)
		for node: Node3D in _swayers:
			node.rotation = Vector3(sin(_time * 1.7) * 0.05, sin(_time * 0.9) * 0.10, sin(_time * 1.3) * 0.07 + sin(_time * 3.1) * 0.02)
		for one: Array in _breathers:
			(one[0] as Node3D).basis = (one[1] as Basis) * Basis.from_scale(Vector3.ONE * (1.0 + sin(_time * 0.62) * float(one[2])))
	if _clouds != null:
		_clouds.rotate(Vector3(0.2, 1.0, 0.1).normalized(), delta * 0.008)
	_motes.global_transform = Transform3D(PlanetMap.basis_for(up), focus + up * 14.0)
	_motes.gravity = up * float(look["motes"]["rise"]) * 0.35
	var limit := cos(acos(clampf(PlanetMap.radius / maxf(eye.origin.length(), PlanetMap.radius + 1.0), 0.0, 1.0)) + 0.95)
	var seen := eye.origin.normalized()
	for batch: Dictionary in _batches:
		(batch["node"] as MultiMeshInstance3D).visible = seen.dot(batch["way"]) > limit


## 하늘의 천체를 실제보다 얼마나 크게 그렸는지 한 문장으로.
func sky_sentence() -> String:
	var parts: Array = []
	for note: Dictionary in sky_notes:
		if float(note["grow"]) > 1.05:
			var grow := float(note["grow"])
			parts.append(Say.fit(Say.t("%s %s배") % [note["name"], str(int(round(grow))) if grow >= 10.0 else ("%.1f" % grow).trim_suffix(".0")]))
	return "" if parts.is_empty() else Say.t("하늘에 뜬 천체는 잘 보이게 키워 그렸어요: %s.") % Say.listed(parts)
