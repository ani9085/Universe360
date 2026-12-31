extends RefCounted
## 착륙 구역(512 m × 512 m) 절차 생성기.
## 같은 (천체 ID, seed, 생성기 버전)이면 항상 같은 지형·자원 배치를 만든다.
## 정수 해시와 사칙연산·sqrt 만 사용하고 결과를 정수(cm)로 양자화해 플랫폼과 무관하게 재현된다.
## 실측 지형이 아니라 생성 지형이다.

const Say := preload("res://src/core/say.gd")
const Own := preload("res://src/content/own_world.gd")


const GENERATOR_VERSION := 2
const GRID := 32
const CELL_M := 16.0
const SIZE_M := 512.0
const PAD_MIN := 15
const PAD_MAX := 16
const MAX_CELL_RELIEF_CM := 320
const MASK32 := 0xFFFFFFFF

const PROFILES := {
	"sol.earth.moon": {
		"label": "달의 바다 가장자리", "amplitude_cm": 420.0, "wavelength_m": 150.0, "octaves": 4,
		"craters": 16, "crater_min_m": 14.0, "crater_max_m": 64.0, "crater_depth": 0.16,
		"stretch": 1.0,
	},
	"sol.mars": {
		"label": "화성 평원", "amplitude_cm": 620.0, "wavelength_m": 210.0, "octaves": 4,
		"craters": 5, "crater_min_m": 18.0, "crater_max_m": 46.0, "crater_depth": 0.10,
		"stretch": 2.2,
	},
}
# 실제 특징에서 착안한 생성 지형: 유로파는 크레이터가 거의 없이 매끈하고, 타이탄은 길게 뻗은 모래 언덕,
# 명왕성은 넓은 얼음 들판, 이오는 화산이 계속 땅을 새로 덮어 충돌 구덩이가 없다.
const EXTRA_PROFILES := {
	"sol.mercury": {
		"label": "수성 크레이터 평원", "amplitude_cm": 380.0, "wavelength_m": 130.0, "octaves": 4,
		"craters": 22, "crater_min_m": 12.0, "crater_max_m": 54.0, "crater_depth": 0.17, "stretch": 1.0,
	},
	"sol.venus": {
		"label": "금성 화산 평원", "amplitude_cm": 520.0, "wavelength_m": 240.0, "octaves": 3,
		"craters": 3, "crater_min_m": 20.0, "crater_max_m": 40.0, "crater_depth": 0.08, "stretch": 1.4,
	},
	"sol.earth": {
		"label": "지구 풀밭 언덕", "amplitude_cm": 340.0, "wavelength_m": 190.0, "octaves": 3,
		"craters": 0, "crater_min_m": 14.0, "crater_max_m": 30.0, "crater_depth": 0.0, "stretch": 1.2,
	},
	"sol.jupiter.io": {
		"label": "이오 유황 들판", "amplitude_cm": 460.0, "wavelength_m": 170.0, "octaves": 4,
		"craters": 0, "crater_min_m": 14.0, "crater_max_m": 30.0, "crater_depth": 0.0, "stretch": 1.0,
	},
	"sol.jupiter.europa": {
		"label": "유로파 얼음판", "amplitude_cm": 150.0, "wavelength_m": 130.0, "octaves": 3,
		"craters": 1, "crater_min_m": 14.0, "crater_max_m": 26.0, "crater_depth": 0.05, "stretch": 3.0,
	},
	"sol.jupiter": {
		"label": "목성 구름 꼭대기", "amplitude_cm": 300.0, "wavelength_m": 120.0, "octaves": 2,
		"craters": 0, "crater_min_m": 14.0, "crater_max_m": 30.0, "crater_depth": 0.0, "stretch": 1.8,
	},
	"sol.saturn": {
		"label": "토성 고리의 얼음덩이", "amplitude_cm": 340.0, "wavelength_m": 110.0, "octaves": 4,
		"craters": 5, "crater_min_m": 12.0, "crater_max_m": 28.0, "crater_depth": 0.09, "stretch": 1.0,
	},
	"sol.uranus": {
		"label": "천왕성 구름 이불", "amplitude_cm": 260.0, "wavelength_m": 84.0, "octaves": 1,
		"craters": 0, "crater_min_m": 14.0, "crater_max_m": 30.0, "crater_depth": 0.0, "stretch": 1.0,
	},
	"sol.neptune": {
		"label": "해왕성 바람 언덕", "amplitude_cm": 440.0, "wavelength_m": 100.0, "octaves": 2,
		"craters": 0, "crater_min_m": 14.0, "crater_max_m": 30.0, "crater_depth": 0.0, "stretch": 2.6,
	},
	"sol.saturn.titan": {
		"label": "타이탄 모래 언덕", "amplitude_cm": 430.0, "wavelength_m": 90.0, "octaves": 3,
		"craters": 0, "crater_min_m": 14.0, "crater_max_m": 30.0, "crater_depth": 0.0, "stretch": 3.4,
	},
	"sol.pluto": {
		"label": "명왕성 얼음 들판", "amplitude_cm": 360.0, "wavelength_m": 230.0, "octaves": 4,
		"craters": 6, "crater_min_m": 14.0, "crater_max_m": 42.0, "crater_depth": 0.11, "stretch": 1.0,
	},
	"proxima.b": {
		"label": "프록시마 b 노을 띠", "amplitude_cm": 500.0, "wavelength_m": 200.0, "octaves": 4,
		"craters": 4, "crater_min_m": 16.0, "crater_max_m": 40.0, "crater_depth": 0.08, "stretch": 1.6,
	},
	"trappist1.e": {
		"label": "TRAPPIST-1e 붉은 풀밭", "amplitude_cm": 420.0, "wavelength_m": 220.0, "octaves": 4,
		"craters": 2, "crater_min_m": 16.0, "crater_max_m": 36.0, "crater_depth": 0.07, "stretch": 1.0,
	},
	"kepler16.moon": {
		"label": "두그림자 무대 언덕", "amplitude_cm": 300.0, "wavelength_m": 160.0, "octaves": 3,
		"craters": 3, "crater_min_m": 14.0, "crater_max_m": 38.0, "crater_depth": 0.09, "stretch": 1.0,
	},
	"sirius.isle": {
		"label": "시리우스 운동회 마당", "amplitude_cm": 220.0, "wavelength_m": 210.0, "octaves": 2,
		"craters": 0, "crater_min_m": 14.0, "crater_max_m": 30.0, "crater_depth": 0.0, "stretch": 1.2,
	},
	"tauceti.isle": {
		"label": "고래자리 타우 모래 등성이", "amplitude_cm": 420.0, "wavelength_m": 170.0, "octaves": 2,
		"craters": 0, "crater_min_m": 14.0, "crater_max_m": 30.0, "crater_depth": 0.0, "stretch": 1.0,
	},
	"altair.isle": {
		"label": "견우성 다랑논 언덕", "amplitude_cm": 480.0, "wavelength_m": 180.0, "octaves": 3,
		"craters": 0, "crater_min_m": 14.0, "crater_max_m": 30.0, "crater_depth": 0.0, "stretch": 1.3,
	},
	"vega.isle": {
		"label": "직녀성 베 벌판", "amplitude_cm": 320.0, "wavelength_m": 120.0, "octaves": 1,
		"craters": 0, "crater_min_m": 14.0, "crater_max_m": 30.0, "crater_depth": 0.0, "stretch": 2.0,
	},
	"pleiades.isle": {
		"label": "좀생이별 안개 덤불", "amplitude_cm": 400.0, "wavelength_m": 130.0, "octaves": 3,
		"craters": 0, "crater_min_m": 14.0, "crater_max_m": 30.0, "crater_depth": 0.0, "stretch": 1.5,
	},
	"polaris.isle": {
		"label": "북극성 눈 언덕", "amplitude_cm": 430.0, "wavelength_m": 200.0, "octaves": 3,
		"craters": 0, "crater_min_m": 14.0, "crater_max_m": 30.0, "crater_depth": 0.0, "stretch": 1.0,
	},
	"betelgeuse.isle": {
		"label": "베텔게우스 부푼 언덕", "amplitude_cm": 460.0, "wavelength_m": 105.0, "octaves": 1,
		"craters": 0, "crater_min_m": 14.0, "crater_max_m": 30.0, "crater_depth": 0.0, "stretch": 1.0,
	},
	"psr1257.c": {
		"label": "PSR c 검은 돌밭", "amplitude_cm": 540.0, "wavelength_m": 150.0, "octaves": 4,
		"craters": 10, "crater_min_m": 14.0, "crater_max_m": 48.0, "crater_depth": 0.13, "stretch": 1.0,
	},
	"maker.desk": {
		"label": "책상 위 재단판", "amplitude_cm": 260.0, "wavelength_m": 260.0, "octaves": 2,
		"craters": 0, "crater_min_m": 14.0, "crater_max_m": 30.0, "crater_depth": 0.0, "stretch": 1.0,
	},
	"andromeda.library": {
		"label": "맨뒷장 도서관 마당", "amplitude_cm": 180.0, "wavelength_m": 240.0, "octaves": 2,
		"craters": 0, "crater_min_m": 14.0, "crater_max_m": 30.0, "crater_depth": 0.0, "stretch": 1.0,
	},
}
## 날씨 → [높낮이 cm, 물결 m, 겹, 구덩이, 늘임]
const FAR_PROFILES := {
	"ash": [520.0, 150.0, 4, 8, 1.0], "pebble": [420.0, 120.0, 4, 18, 1.0], "lava": [480.0, 140.0, 3, 5, 1.0], "scorched": [460.0, 140.0, 4, 14, 1.0],
	"desert": [560.0, 120.0, 1, 0, 2.2], "dry": [460.0, 170.0, 3, 0, 1.4], "meadow": [440.0, 180.0, 3, 0, 1.0], "eyeball": [400.0, 170.0, 3, 0, 1.0],
	"frost": [460.0, 190.0, 3, 0, 1.0], "ice": [320.0, 200.0, 3, 4, 1.0], "sea_ice": [340.0, 180.0, 3, 0, 1.0], "sea_steam": [400.0, 150.0, 2, 0, 1.0],
	"sea_mist": [420.0, 160.0, 3, 0, 1.0], "cloud_fire": [460.0, 120.0, 1, 0, 1.8], "cloud_ember": [460.0, 125.0, 1, 0, 1.8], "cloud_dusk": [440.0, 130.0, 1, 0, 1.8],
	"cloud_white": [480.0, 105.0, 1, 0, 1.0], "cloud_cream": [460.0, 120.0, 1, 0, 1.6], "cloud_blue": [460.0, 135.0, 1, 0, 1.8],
}
const DEFAULT_PROFILE := {
	"label": "미탐사 지형", "amplitude_cm": 400.0, "wavelength_m": 160.0, "octaves": 4,
	"craters": 8, "crater_min_m": 14.0, "crater_max_m": 50.0, "crater_depth": 0.12, "stretch": 1.0,
}

static var _cache: Dictionary = {}


static func hash32(value: int) -> int:
	var x := value & MASK32
	x = (((x >> 16) ^ x) * 0x45D9F3B) & MASK32
	x = (((x >> 16) ^ x) * 0x45D9F3B) & MASK32
	x = (x >> 16) ^ x
	return x & MASK32


static func hash_string(text: String) -> int:
	var hashed := 2166136261
	for byte: int in text.to_utf8_buffer():
		hashed = ((hashed ^ byte) * 16777619) & MASK32
	return hashed


## 세계 seed 와 천체 ID 에서 기지(착륙 구역) seed 를 만든다.
static func colony_seed(world_seed: int, body_id: String) -> int:
	return hash32((world_seed & MASK32) ^ hash_string(body_id)) & 0x7FFFFFFF


static func profile(body_id: String) -> Dictionary:
	if PROFILES.has(body_id):
		return PROFILES[body_id]
	if EXTRA_PROFILES.has(body_id):
		return EXTRA_PROFILES[body_id]
	if Own.is_own(body_id):
		return _far_profile(Own.traits()["climate"])
	var exo: GDScript = load("res://src/catalog/exo_catalog.gd")      # 서로 부르는 사이라 여기서 연다
	return _far_profile(exo.traits(body_id)["climate"]) if exo.has(body_id) else DEFAULT_PROFILE


## 진짜 외계행성의 땅결은 아무도 모른다. 날씨에 어울리게 상상한다.
static func _far_profile(climate: String) -> Dictionary:
	var plan: Array = FAR_PROFILES[climate]
	return {"label": Say.t("상상한 땅"), "amplitude_cm": plan[0], "wavelength_m": plan[1], "octaves": plan[2], "craters": plan[3], "crater_min_m": 14.0,
			"crater_max_m": 46.0, "crater_depth": 0.14 if plan[3] > 0 else 0.0, "stretch": plan[4]}


## 행성 곳곳에 숨은 물건의 자리(착륙장 기준 평면 좌표, 미터). 착륙장에서 near_m 이상, far_m 이하.
## 화면에서는 이 좌표를 둥근 행성에 입히므로 뒷면까지 흩어진다.
static func treasure_spots(body_id: String, seed: int, version: int, count: int, near_m: int, far_m: int) -> Array:
	var spots: Array = []
	var attempt := 0
	while spots.size() < count and attempt < 4000:
		attempt += 1
		var base := hash32(seed ^ 0x7EA5 ^ hash_string(body_id) ^ ((attempt * 0x9E3779B1) & MASK32) ^ (version * 977))
		var reach := near_m + int(hash32(base ^ 0x51) % maxi(far_m - near_m, 1))
		var turn := int(hash32(base ^ 0xA7) % 3600)
		# 각도를 0.1도 단위 정수로 두고 화면에서 삼각함수로 푼다(게임 규칙에는 쓰이지 않는다).
		var crowded := false
		for other: Vector2i in spots:
			if absi(other.x - reach) < 40 and mini(absi(other.y - turn), 3600 - absi(other.y - turn)) < 300:
				crowded = true
				break
		if not crowded:
			spots.append(Vector2i(reach, turn))
	return spots


## 이웃의 집이 있는 칸 {칸 번호: true}. 이 칸에는 시설을 지을 수 없다.
static func native_cells(body_id: String, seed: int, version: int, count: int, deposits: Array) -> Dictionary:
	var key := "homes|%s|%d|%d|%d" % [Own.key(body_id), seed, version, count]
	if _cache.has(key):
		return _cache[key]
	var cells := {}
	for spot: Vector2i in native_spots(body_id, seed, version, count, deposits):
		cells[spot.y * GRID + spot.x] = true
	_cache[key] = cells
	return cells


## 이웃이 사는 자리(격자 칸). 건설 가능한 칸 중 착륙장과 자원 노드를 피해 고른다. 화면 표현 전용.
## 넷은 착륙장 둘레(48~104 m)에 모여 마을을 이루고, 마지막 하나는 떨어져 산다(걸어가 만나는 재미).
static func native_spots(body_id: String, seed: int, version: int, count: int, deposits: Array) -> Array:
	var mask := buildable_mask(body_id, seed, version)
	var taken := {}
	for deposit: Dictionary in deposits:
		taken[int(deposit["grid_y"]) * GRID + int(deposit["grid_x"])] = true
	var spots: Array = []
	var center := (PAD_MIN + PAD_MAX) / 2.0
	var attempt := 0
	while spots.size() < count and attempt < 20000:
		attempt += 1
		var alone := spots.size() == count - 1
		var near := 7.5 if alone else 3.0
		var far := 11.5 if alone else 6.5
		if attempt > 12000:
			near = 3.0
			far = 13.5
		var cell := hash32(seed ^ 0x5EED1E ^ ((attempt * 0x9E3779B1) & MASK32)) % (GRID * GRID)
		var grid_x := cell % GRID
		var grid_y := int(cell / GRID)
		var distance := maxf(absf(grid_x - center), absf(grid_y - center))
		if mask[cell] != 1 or taken.has(cell) or is_pad(grid_x, grid_y) or distance < near or distance > far:
			continue
		var crowded := false
		for other: Vector2i in spots:
			if maxi(absi(other.x - grid_x), absi(other.y - grid_y)) < (4 if attempt < 6000 else 3):
				crowded = true
				break
		if crowded:
			continue
		taken[cell] = true
		spots.append(Vector2i(grid_x, grid_y))
	return spots


## 마을 한가운데 상징물(2×2칸)의 왼쪽 위 칸. 자원 노드와 이웃 집을 피해 착륙장 둘레에서 고른다.
const LANDMARK_SPOTS: Array = [Vector2i(13, 11), Vector2i(17, 11), Vector2i(10, 13), Vector2i(20, 13), Vector2i(10, 17),
		Vector2i(20, 17), Vector2i(13, 19), Vector2i(17, 19), Vector2i(15, 10), Vector2i(15, 20)]


static func landmark_spot(body_id: String, seed: int, version: int, count: int, deposits: Array) -> Vector2i:
	var taken: Dictionary = native_cells(body_id, seed, version, count, deposits).duplicate()
	for deposit: Dictionary in deposits:
		taken[int(deposit["grid_y"]) * GRID + int(deposit["grid_x"])] = true
	var fallback := Vector2i(-1, -1)
	for spot: Vector2i in LANDMARK_SPOTS:
		var free := true
		for step: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			if taken.has((spot.y + step.y) * GRID + spot.x + step.x):
				free = false
				break
		if free:
			return spot
	return fallback


static func is_landmark(body_id: String, seed: int, version: int, count: int, deposits: Array, grid_x: int, grid_y: int) -> bool:
	var spot := landmark_spot(body_id, seed, version, count, deposits)
	return spot.x >= 0 and grid_x >= spot.x and grid_x <= spot.x + 1 and grid_y >= spot.y and grid_y <= spot.y + 1


static func is_pad(grid_x: int, grid_y: int) -> bool:
	return grid_x >= PAD_MIN and grid_x <= PAD_MAX and grid_y >= PAD_MIN and grid_y <= PAD_MAX


static func in_grid(grid_x: int, grid_y: int) -> bool:
	return grid_x >= 0 and grid_x < GRID and grid_y >= 0 and grid_y < GRID


## (x, y) 미터 지점의 높이(cm). 착륙장 주변은 평탄하게 다듬는다.
static func height_cm(body_id: String, seed: int, version: int, x_m: float, y_m: float) -> int:
	var data := _terrain(body_id, seed, version)
	return _sample(data, x_m, y_m)


## 격자 꼭짓점 높이(cm). 크기 (GRID+1)².
static func corner_heights(body_id: String, seed: int, version: int) -> PackedInt32Array:
	return _terrain(body_id, seed, version)["corners"]


## 격자 칸 중앙 높이(cm).
static func cell_height_cm(body_id: String, seed: int, version: int, grid_x: int, grid_y: int) -> int:
	var corners: PackedInt32Array = corner_heights(body_id, seed, version)
	var stride := GRID + 1
	var sum := corners[grid_y * stride + grid_x] + corners[grid_y * stride + grid_x + 1] \
			+ corners[(grid_y + 1) * stride + grid_x] + corners[(grid_y + 1) * stride + grid_x + 1]
	return int(sum / 4)


## 건설 가능 여부 마스크(GRID², 1 = 가능). 경사가 급한 칸은 0. 착륙장·자원 노드는 따로 판정한다.
static func buildable_mask(body_id: String, seed: int, version: int) -> PackedByteArray:
	return _terrain(body_id, seed, version)["mask"]


static func is_buildable(body_id: String, seed: int, version: int, grid_x: int, grid_y: int) -> bool:
	if not in_grid(grid_x, grid_y):
		return false
	return buildable_mask(body_id, seed, version)[grid_y * GRID + grid_x] == 1


## 화면용 높이 격자. resolution × resolution 칸으로 나눈 (resolution+1)² 개의 높이(cm).
static func height_grid(body_id: String, seed: int, version: int, resolution: int) -> PackedInt32Array:
	var data := _terrain(body_id, seed, version)
	var heights := PackedInt32Array()
	heights.resize((resolution + 1) * (resolution + 1))
	var step := SIZE_M / resolution
	for row: int in range(resolution + 1):
		for column: int in range(resolution + 1):
			heights[row * (resolution + 1) + column] = _sample(data, column * step, row * step)
	return heights


## 자원 노드 배치. counts = {자원: 개수}, amount = 노드당 매장량.
static func generate_deposits(body_id: String, seed: int, version: int, counts: Dictionary, amount: int) -> Array:
	var mask := buildable_mask(body_id, seed, version)
	var deposits: Array = []
	var taken: Array = []
	var center := (PAD_MIN + PAD_MAX) / 2.0
	var attempt := 0
	var order: Array = ["ore", "ice", "silicon"]
	for resource: String in order:
		var wanted := int(counts.get(resource, 0))
		for index: int in range(wanted):
			var near_pad := resource == "ore" and index == 0
			var found := false
			for relax: int in range(3):
				var spacing := 3 - relax
				for _try: int in range(4000):
					attempt += 1
					var cell := hash32(seed ^ ((attempt * 0x9E3779B1) & MASK32) ^ (version * 7919)) % (GRID * GRID)
					var grid_x := cell % GRID
					var grid_y := int(cell / GRID)
					if mask[cell] != 1 or is_pad(grid_x, grid_y):
						continue
					var distance := maxf(absf(grid_x - center), absf(grid_y - center))
					if distance < 2.5 or distance > 13.5:
						continue
					if near_pad and relax == 0 and distance > 6.5:
						continue
					var crowded := false
					for other: Vector2i in taken:
						if maxi(absi(other.x - grid_x), absi(other.y - grid_y)) < spacing:
							crowded = true
							break
					if crowded:
						continue
					taken.append(Vector2i(grid_x, grid_y))
					deposits.append({
						"id": "d%d" % (deposits.size() + 1), "resource": resource, "remaining": amount,
						"grid_x": grid_x, "grid_y": grid_y,
					})
					found = true
					break
				if found:
					break
	return deposits


## 지형과 자원 배치를 요약한 지문. 재현성 검사(T05)에 쓴다.
static func fingerprint(body_id: String, seed: int, version: int, counts: Dictionary, amount: int) -> int:
	var hashed := hash32(seed ^ hash_string(body_id) ^ version)
	for height: int in corner_heights(body_id, seed, version):
		hashed = hash32(hashed ^ (height & MASK32))
	for flag: int in buildable_mask(body_id, seed, version):
		hashed = hash32(hashed * 31 + flag)
	for deposit: Dictionary in generate_deposits(body_id, seed, version, counts, amount):
		hashed = hash32(hashed ^ hash_string("%s:%s:%d:%d" % [
				deposit["id"], deposit["resource"], deposit["grid_x"], deposit["grid_y"]]))
	return hashed


static func _terrain(body_id: String, seed: int, version: int) -> Dictionary:
	var key := "%s|%d|%d" % [Own.key(body_id), seed, version]      # 내 행성은 날씨를 바꾸면 땅도 달라진다
	if _cache.has(key):
		return _cache[key]
	var shape: Dictionary = profile(body_id)
	var craters: Array = []
	var crater_seed := hash32(seed ^ 0xC2A7E3 ^ (version * 131))
	for index: int in range(int(shape["craters"])):
		var base := hash32(crater_seed + index * 2654435761)
		var radius: float = float(shape["crater_min_m"]) + (float(shape["crater_max_m"]) - float(shape["crater_min_m"])) \
				* _unit(hash32(base ^ 0x51ED27)) * _unit(hash32(base ^ 0x51ED27))
		craters.append({
			"x": _unit(hash32(base ^ 0x1B873593)) * SIZE_M, "y": _unit(hash32(base ^ 0x85EBCA6B)) * SIZE_M,
			"radius": radius, "depth_cm": radius * 100.0 * float(shape["crater_depth"]),
		})
	var data := {"shape": shape, "seed": seed ^ (version * 0x632BE5AB), "craters": craters}
	var stride := GRID + 1
	var corners := PackedInt32Array()
	corners.resize(stride * stride)
	for row: int in range(stride):
		for column: int in range(stride):
			corners[row * stride + column] = _sample(data, column * CELL_M, row * CELL_M)
	var mask := PackedByteArray()
	mask.resize(GRID * GRID)
	for grid_y: int in range(GRID):
		for grid_x: int in range(GRID):
			var a := corners[grid_y * stride + grid_x]
			var b := corners[grid_y * stride + grid_x + 1]
			var c := corners[(grid_y + 1) * stride + grid_x]
			var d := corners[(grid_y + 1) * stride + grid_x + 1]
			var relief := maxi(maxi(a, b), maxi(c, d)) - mini(mini(a, b), mini(c, d))
			mask[grid_y * GRID + grid_x] = 1 if relief <= MAX_CELL_RELIEF_CM else 0
	data["corners"] = corners
	data["mask"] = mask
	_cache[key] = data
	return data


static func _sample(data: Dictionary, x_m: float, y_m: float) -> int:
	var shape: Dictionary = data["shape"]
	var seed: int = data["seed"]
	var height := 0.0
	var amplitude: float = shape["amplitude_cm"]
	var frequency: float = 1.0 / float(shape["wavelength_m"])
	var stretch: float = shape["stretch"]
	for octave: int in range(int(shape["octaves"])):
		var noise := _value_noise(seed + octave * 1013, x_m * frequency / stretch, y_m * frequency)
		height += amplitude * (noise * 2.0 - 1.0)
		amplitude *= 0.5
		frequency *= 2.0
	for crater: Dictionary in data["craters"]:
		var dx: float = x_m - crater["x"]
		var dy: float = y_m - crater["y"]
		var ratio: float = sqrt(dx * dx + dy * dy) / crater["radius"]
		if ratio >= 1.4:
			continue
		var depth: float = crater["depth_cm"]
		if ratio < 1.0:
			var bowl := 1.0 - ratio * ratio
			height -= depth * bowl * bowl
		var rim := 0.0
		if ratio >= 0.7 and ratio < 1.0:
			rim = (ratio - 0.7) / 0.3
		elif ratio >= 1.0:
			rim = 1.0 - (ratio - 1.0) / 0.4
		height += depth * 0.3 * rim * rim
	# 착륙장 주변 40 m 는 평탄, 90 m 까지 서서히 자연 지형으로.
	var cx := x_m - SIZE_M * 0.5
	var cy := y_m - SIZE_M * 0.5
	var blend := clampf((sqrt(cx * cx + cy * cy) - 40.0) / 50.0, 0.0, 1.0)
	blend = blend * blend * (3.0 - 2.0 * blend)
	return int(round(height * blend))


static func _value_noise(seed: int, x: float, y: float) -> float:
	var ix := int(floor(x))
	var iy := int(floor(y))
	var fx := x - ix
	var fy := y - iy
	var ux := fx * fx * (3.0 - 2.0 * fx)
	var uy := fy * fy * (3.0 - 2.0 * fy)
	var v00 := _lattice(seed, ix, iy)
	var v10 := _lattice(seed, ix + 1, iy)
	var v01 := _lattice(seed, ix, iy + 1)
	var v11 := _lattice(seed, ix + 1, iy + 1)
	var top := v00 + (v10 - v00) * ux
	var bottom := v01 + (v11 - v01) * ux
	return top + (bottom - top) * uy


static func _lattice(seed: int, ix: int, iy: int) -> float:
	return _unit(hash32((seed & MASK32) ^ hash32(((ix & 0xFFFF) * 73856093) ^ ((iy & 0xFFFF) * 19349663))))


static func _unit(hashed: int) -> float:
	return float(hashed & MASK32) / 4294967295.0
